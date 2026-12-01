import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import "airpods"
import "../s0mb.common"

// AirPods popup: the center island grows into a card (iOS style) with the 3D
// case opening, the buds rising and battery rings, when the case lid opens
// (BLE advert) or the AirPods connect.
//
// Data: patched LibrePods writes $XDG_RUNTIME_DIR/librepods/state.json
// (see ~/.cache/aur-build/librepods/librepods-local.py).
// Debug: `omarchy-shell airpods show` / `hide` / `state`.
Item {
  id: svc

  property var shell: null

  property var pods: ({})
  property bool open: false
  property string reason: ""
  property real shownAt: 0
  property bool primed: false
  property string prevLid: "unknown"
  property int prevCounter: -1
  // nearby notice: the closed case shows up after being away for a while
  property bool prevNearby: false
  property real prevBleMs: 0
  property real disconnectedAt: 0
  property bool prevConnected: false
  property string prevBuds: ""
  // buds in the case as last confirmed (stable for budsTimer.interval)
  property string caseBuds: ""
  property string prevCaseBuds: ""
  Timer {
    id: budsTimer
    property string candidate: ""
    interval: 1200
    onTriggered: {
      if (!svc.pods || !svc.pods.connected || svc.budsKey(svc.pods) !== candidate) return
      svc.prevCaseBuds = svc.caseBuds
      svc.caseBuds = candidate
      if (svc.open) { dismiss.interval = 6000; dismiss.restart() }
      else svc.show("bud")
    }
  }
  property string prevEars: ""
  // In-ear changes are reliable; "charging" flickers at 100 %, so case
  // membership alone never pops the card (it still updates an open one).
  function earsKey(st) { return (st.leftInEar ? "L" : "") + (st.rightInEar ? "R" : "") }

  // which bud sits in the case (charging, not in an ear): "LR", "L", "R", ""
  function budsKey(st) {
    function inCase(c, ear) { return !!(c && c.available && c.charging === true && !ear) }
    return (inCase(st.left, st.leftInEar) ? "L" : "") + (inCase(st.right, st.rightInEar) ? "R" : "")
  }
  property bool hovered: false

  readonly property int cardW: 540
  readonly property int cardH: 204

  // ── controls panel (Super+Alt+A, or a click on the AirPods card) ──────
  property bool ctlOpen: false
  onCtlOpenChanged: IslandBus.setOpen("airpods-ctl", ctlOpen, 35)
  function toggleControls() {
    if (!ctlOpen && open) { dismiss.stop(); open = false }
    ctlOpen = !ctlOpen
  }

  // "intro": case arrives, opens, buds rise. "exit": buds go back in and the
  // lid closes (used when the AirPods disconnect).
  property string mode: "intro"
  // first ~2.5 s after the shell starts: render the 3D card invisibly once
  property bool warmed: false
  Timer { interval: 2500; running: true; onTriggered: svc.warmed = true }

  function show(why) {
    reason = why
    shownAt = Date.now()
    mode = "intro"
    if (open && win.growing) {
      if (why === "bud") cardItem.playFrom(cardItem.outKey(prevCaseBuds)); else cardItem.playIntro()
    }
    open = true
    dismiss.interval = 7000
    dismiss.restart()
  }

  function showExit() {
    reason = "disconnect"
    mode = "exit"
    dismiss.stop()
    if (open && win.growing) cardItem.playExit()
    open = true
  }

  // Always leave through the outro so the island never snaps shut mid-pose.
  function close() {
    dismiss.stop()
    if (!open) return
    if (win.growing && win.progress > 0.5) cardItem.playOutro()
    else open = false
  }

  // ── audio handoff (AirPods audio moved PC ⇄ iPhone) ───────────────────
  // LibrePods reports the audio source owner (AAP 0x0E): our own address,
  // another device's, or none. self → other = audio went to the phone;
  // other → self = it came back. Every owner change is logged so a live test
  // shows what the AirPods actually send.
  property string handoffDir: "phone"
  property bool handoffOpen: false
  property real handoffAt: 0
  property string prevOwner: ""
  property bool prevOwnerSelf: false
  onHandoffOpenChanged: IslandBus.setOpen("airpods-handoff", handoffOpen, 25)
  function showHandoff(dir) {
    var now = Date.now()
    console.log("airpods handoff: show", dir, "blocked", now - handoffAt < 5000 || ctlOpen)
    if (now - handoffAt < 5000 || ctlOpen) return
    handoffAt = now
    handoffDir = dir
    if (handoffOpen && handoffWin.growing) handoffCard.play()
    handoffOpen = true
    handoffDismiss.interval = dir === "pc" ? 3100 : 2500
    handoffDismiss.restart()
  }
  Timer { id: handoffDismiss; interval: 2500; onTriggered: svc.handoffOpen = false }
  Timer {
    id: handoffPending
    property string dir: ""
    interval: 600
    onTriggered: svc.showHandoff(dir)
  }
  // The AirPods report the owner as none between owners (idle gaps, and the
  // instant of a handover), so compare against the last REAL owner: self ↔
  // another device is the handoff, whatever "none" sits in between.
  property string lastRealOwner: ""
  property bool lastRealSelf: false
  function checkOwner(st, wasConnected) {
    var owner = String(st.audioOwner || "")
    var self = st.audioOwnerIsSelf === true
    if (owner !== prevOwner || self !== prevOwnerSelf)
      console.log("airpods handoff: owner", owner === "" ? "none" : owner, "self", self,
                  "connected", st.connected === true)
    if (owner !== "") {
      if (primed && st.connected && wasConnected && lastRealOwner !== "" && self !== lastRealSelf) {
        handoffPending.dir = self ? "pc" : "phone"
        handoffPending.restart()
        console.log("airpods handoff: ->", handoffPending.dir)
      } else if (handoffPending.running && (handoffPending.dir === "pc") !== self) {
        // flipped back within the debounce: ignore. (Only a real flip-back:
        // LibrePods rewrites state.json for every battery/ear update, and
        // those repeat the new owner, which must not cancel the animation.)
        handoffPending.stop()
      }
      lastRealOwner = owner
      lastRealSelf = self
    }
    prevOwner = owner
    prevOwnerSelf = self
  }

  function ingest(text) {
    var st
    try { st = JSON.parse(text) } catch (e) { return }
    if (!st) return
    var now = Date.now()
    var wasConnected = prevConnected
    var nearbyNow = !st.connected && st.bleSeenMs > 0 && now - st.bleSeenMs < 30000
    var lidFresh = st.bleSeenMs > 0 && now - st.bleSeenMs < 5000
    if (primed) {
      if (lidFresh && st.lid === "open" && (prevLid !== "open" || st.lidCounter !== prevCounter))
        show("lid")
      else if (st.connected && !prevConnected && now - shownAt > 20000)
        show("connect")
      else if (!st.connected && prevConnected) {
        disconnectedAt = now
        showExit()
      }
      else if (!st.connected && !open && nearbyNow && !prevNearby
               && prevBleMs > 0 && st.bleSeenMs - prevBleMs > 300000 && now - disconnectedAt > 300000) {
        reason = "nearby"; mode = "intro"; shownAt = now
        open = true
        dismiss.interval = 4500; dismiss.restart()
      }
      // putting a bud in / taking it out of an EAR never pops the card;
      // only the case matters (bud taken out of / put back into the case),
      // confirmed by budsTimer so the 100 % charging flicker is ignored
      else if (st.connected && budsKey(st) !== caseBuds) {
        if (!budsTimer.running || budsTimer.candidate !== budsKey(st)) {
          budsTimer.candidate = budsKey(st); budsTimer.restart()
        }
      }
      else if (budsTimer.running && budsKey(st) === caseBuds) budsTimer.stop()
      else if (open && reason === "lid" && lidFresh && st.lid === "closed")
        showExit()      // lid shut: buds go in, lid closes, then the island folds
    }
    checkOwner(st, wasConnected)
    pods = st
    prevLid = st.lid
    prevCounter = st.lidCounter
    prevConnected = st.connected === true
    prevBuds = budsKey(st)
    prevNearby = nearbyNow
    if (st.bleSeenMs > 0) prevBleMs = st.bleSeenMs
    // (re)connect: take the case state as it is, no "bud" animation for it
    if (!primed || !st.connected || !wasConnected) { caseBuds = budsKey(st); budsTimer.stop() }
    prevEars = earsKey(st)
    primed = true
  }

  Timer {
    id: dismiss
    interval: 7000
    onTriggered: {
      if (svc.hovered) { interval = 2500; restart(); return }
      svc.close()
    }
  }

  FileView {
    id: stateFile
    path: Quickshell.env("XDG_RUNTIME_DIR") + "/librepods/state.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: svc.ingest(text())
  }
  // inotify can miss a file LibrePods recreates; a cheap re-read covers it
  Timer { interval: 2000; repeat: true; running: true; onTriggered: stateFile.reload() }

  IpcHandler {
    target: "airpods"
    function show(): string { svc.show("manual"); return "ok" }
    function exit(): string { svc.showExit(); return "ok" }
    function hide(): string { svc.close(); return "ok" }
    function controls(): string { svc.toggleControls(); return String(svc.ctlOpen) }
    function handoff(dir: string): string { svc.handoffAt = 0; svc.showHandoff(dir === "pc" ? "pc" : "phone"); return svc.handoffDir }
    function state(): string { return JSON.stringify({ open: svc.open, reason: svc.reason, pods: svc.pods }) }
  }

  // Grows out of the center island (../s0mb.common/IslandMorph.qml).
  onOpenChanged: IslandBus.setOpen("airpods", open, 20)

  IslandMorph {
    id: win
    layerName: "s0mb-airpods"
    shown: svc.open && IslandBus.owner === "airpods"
    interactive: true
    contentFrom: 0.15
    // The card plays pre-rendered clips now (no View3D), so the layer can come
    // and go freely: nothing to keep warm.
    // bud put in / taken out of the case: only the animation, small island
    targetW: svc.reason === "bud" ? Math.round(svc.cardH * 1.1) : svc.cardW
    targetH: svc.cardH

    HoverHandler { onHoveredChanged: svc.hovered = hovered }
    // a click on the card opens the controls (iOS: tap the card → settings)
    TapHandler { onTapped: svc.toggleControls() }

    // start the 3D story the moment the island starts growing for us
    onGrowingChanged: if (growing) {
      if (svc.mode === "exit") cardItem.playExit()
      else if (svc.reason === "bud") cardItem.playFrom(cardItem.outKey(svc.prevCaseBuds))
      else if (svc.reason === "nearby") cardItem.playNearby()
      else cardItem.playIntro()
    }

    AirPodsCard {
      id: cardItem
      anchors.fill: parent
      anchors.margins: 10
      active: win.shown
      onOutroDone: svc.open = false
      compact: svc.reason === "bud"
      // compact card: fold away shortly after the bud has landed
      onSettled: if (svc.reason === "bud") { dismiss.interval = 1100; dismiss.restart() }
      reason: svc.reason
      pods: svc.pods
      caseBuds: svc.caseBuds
      fg: Color.bar.text
      fontFamily: Style.font.family
    }
  }

  IslandMorph {
    id: handoffWin
    layerName: "s0mb-airpods-handoff"
    busName: "airpods-handoff"
    shown: svc.handoffOpen && IslandBus.owner === "airpods-handoff"
    targetW: svc.handoffDir === "pc" ? 410 : 370
    targetH: 84
    growMs: 420
    shrinkMs: 300
    contentFrom: 0.2
    cardRadius: Style.space(26)
    onGrowingChanged: if (growing) handoffCard.play()

    HandoffCard {
      id: handoffCard
      anchors.fill: parent
      anchors.margins: 10
      anchors.topMargin: 8
      dir: svc.handoffDir
      podsName: svc.pods && svc.pods.name ? String(svc.pods.name) : ""
      fg: Color.bar.text
      fontFamily: Style.font.family
    }
  }

  IslandMorph {
    id: ctlWin
    layerName: "s0mb-airpods-controls"
    busName: "airpods-ctl"
    shown: svc.ctlOpen && IslandBus.owner === "airpods-ctl"
    interactive: true
    focusMode: growing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    targetW: 588
    targetH: 262
    contentFrom: 0.3

    HyprlandFocusGrab {
      windows: [ctlWin]
      active: ctlWin.growing
      onCleared: svc.ctlOpen = false
    }

    ControlPanel {
      anchors.fill: parent
      focus: ctlWin.growing
      Keys.onEscapePressed: svc.ctlOpen = false
      pods: svc.pods
      fg: Color.bar.text
      fontFamily: Style.font.family
    }
  }
}

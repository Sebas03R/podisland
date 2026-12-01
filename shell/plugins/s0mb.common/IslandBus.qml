pragma Singleton
import QtQuick

// Shared channel between s0mb.* shell plugins. 4.5 scopes plugin services to
// their own plugin, but a QML singleton imported from this directory is one
// instance per shell engine, so the islands can still talk to each other.
QtObject {
  id: bus

  // Global rect of the center island pill (published by s0mb.islands).
  property real centerX: 0
  property real centerY: 0
  property real centerW: 0
  property real centerH: 0
  readonly property bool hasCenter: centerW > 0

  function setCenter(x, y, w, h) {
    if (x !== centerX) centerX = x
    if (y !== centerY) centerY = y
    if (w !== centerW) centerW = w
    if (h !== centerH) centerH = h
  }

  // Who may grow the center island right now. Each overlay (osd, airpods,
  // notifications, media) reports open/closed with a priority; the highest
  // open one owns the island and the rest wait their turn.
  property var requests: ({})
  readonly property string owner: {
    var best = "", bestPrio = -1
    for (var k in requests) if (requests[k] > bestPrio) { best = k; bestPrio = requests[k] }
    return best
  }

  // Which morphs are currently drawn (progress > 0). A new owner waits for
  // the previous card to fold back into the notch before it grows, so two
  // cards never overlap mid-handoff.
  property var drawn: ({})
  function setDrawn(name, on) {
    if (!name || (drawn[name] === true) === on) return
    var next = ({})
    for (var k in drawn) if (k !== name) next[k] = drawn[k]
    if (on) next[name] = true
    drawn = next
  }
  function othersDrawn(name) {
    for (var k in drawn) if (k !== name && drawn[k]) return true
    return false
  }

  // Notification history published by s0mb.notifications for the dashboard
  // (newest first; Store.js rows: app, appIcon, glyph, summary, body, closed_ts).
  property var notifHistory: []
  property bool dnd: false
  signal clearHistoryRequested()

  // Dashboard (notch click / `omarchy-shell island dashboard`): s0mb.dashboard
  // watches this and claims the island with the top priority.
  property bool dashboardOpen: false
  function toggleDashboard() { dashboardOpen = !dashboardOpen }

  // Best MPRIS player from Mpris.players.values. Spotify registers twice
  // (its own "spotify" player plus a bare Chromium one with no art and a
  // mangled title), so prefer playing > has art > has title > not Chromium.
  // onlyPlaying: return null unless the winner is playing.
  function pickPlayer(list, onlyPlaying) {
    var best = null, bestScore = -1
    for (var i = 0; list && i < list.length; i++) {
      var p = list[i]
      if (!p) continue
      var s = (p.isPlaying ? 8 : 0) + (p.trackArtUrl ? 4 : 0) + (p.trackTitle ? 2 : 0)
            + (String(p.identity || "") !== "Chromium" ? 1 : 0)
      if (s > bestScore) { best = p; bestScore = s }
    }
    if (onlyPlaying && best && !best.isPlaying) return null
    return best
  }

  // Whether a player is playing music (vs a browser video). Anything that is
  // not a browser counts. Firefox exposes the page URL as xesam:url, so a
  // browser counts when that URL is a music site; when no URL is exposed
  // (Chromium family) it needs both an artist and art. A plain YouTube video
  // in Firefox has a title, an empty artist, no art and a youtube.com URL.
  function isMusic(p) {
    if (!p) return false
    var id = (String(p.identity || "") + " " + String(p.desktopEntry || "")).toLowerCase()
    if (!/firefox|chromium|chrome|brave|vivaldi|edge|librewolf|zen/.test(id)) return true
    var md = p.metadata || ({})
    var url = String(md["xesam:url"] || "")
    if (url !== "")
      return /^https?:\/\/(music\.youtube\.com|open\.spotify\.com|music\.apple\.com|soundcloud\.com|[^\/]*\.bandcamp\.com|(www\.)?deezer\.com|listen\.tidal\.com)\//.test(url)
    return String(p.trackArtist || "") !== "" && String(p.trackArtUrl || "") !== ""
  }

  function setOpen(name, open, priority) {
    var has = requests[name] !== undefined
    if (open === has && (!open || requests[name] === priority)) return
    var next = ({})
    for (var k in requests) if (k !== name) next[k] = requests[k]
    if (open) next[name] = priority
    requests = next
  }
}

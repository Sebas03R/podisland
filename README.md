<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/podisland-lockup-dark.svg">
    <img src="docs/podisland-lockup.svg" alt="Podisland" width="420">
  </picture>
</p>

<p align="center">
  <b>An iOS-style dynamic island for AirPods on Linux.</b><br>
  3D pop-up cards, notch "ears", a music island and audio hand-off between the iPhone and the PC,<br>
  built on the <a href="https://omarchy.org">Omarchy</a> shell (Hyprland + Quickshell) and LibrePods.
</p>

<p align="center">
  <img src="docs/gifs/island-card.gif" alt="The island growing into the AirPods card" width="640">
</p>

---

## What it does

### The island card
When you open the case near the PC or the AirPods connect, the bar's center notch grows into an iOS-style card:
the case turns in, the lid opens, and the buds rise. Battery rings for each bud and the case, the connection state
and the noise mode sit next to it. Close the lid or disconnect, and the buds go back in, the lid shuts and the card
folds into the notch.

<p align="center">
  <img src="docs/gifs/case-open.gif" alt="Case opening" width="300">
  <img src="docs/gifs/case-close.gif" alt="Buds going back and lid closing" width="300">
</p>

- **Pre-rendered 3D, not live 3D.** Every animation is a 60 fps transparent WebP rendered offline from a 3D model
  (supersampled 2304×1792, Lanczos down-scaled), so the card costs no GPU and never stutters.
- **Seamless chaining.** Each clip starts and ends on a shared still pose, swaps only once the next clip is decoded,
  and a continuous float replaces looping idles, so there is never a visible restart.
- **It starts from the real state.** If one bud is already out, the card starts from that pose instead of replaying
  the whole intro.

### Buds in and out of the case
Taking a bud out of the case or putting it back opens a **compact island** with only that animation, with no battery
panel and no full card. Ear changes (in or out of the ear) never pop the island.

<p align="center"><img src="docs/gifs/bud-out-in.gif" alt="Buds leaving and returning to the case" width="300"></p>

### Notch "ears"
The bar's notch carries small ears on each side of the clock:

- the bud that is actually in each ear, at the outer edge (left bud on the left, right on the right);
- the battery % on hover, and a thin red ring at 20 % or less;
- a **mini case** when the AirPods are nearby in their closed case, even while disconnected;
- album art on the left and an equalizer on the right while music plays, a recording dot, a dictation mic, and low
  laptop battery.

### Nearby detection, case closed
The closed case keeps advertising over BLE. Podisland resolves its rotating address with the AirPods' IRK, so it
knows the AirPods are around without connecting. It shows the mini case in the notch, and an island notice
("Cerca · en el estuche") when they come back after five minutes away. The PC only listens, so this costs the
AirPods no battery.

### Controls panel (Super + Alt + A)
An iOS Control Center-style panel grows from the island:

<p align="center"><img src="docs/gifs/island-controls.gif" alt="AirPods controls panel" width="720"></p>


- noise modes (Off, Transparency, Adaptive, Noise Cancellation);
- adaptive level slider;
- Conversation Awareness and one-bud ANC switches;
- ear-detection behaviour;
- a vertical volume pill.

### Music island
<p align="center"><img src="docs/gifs/island-music.gif" alt="Music island: compact strip, then the full player" width="600"></p>

- A track change, pause or resume grows a **compact strip** with the art, title, artist and equalizer, then folds
  back.
- Hover or click it to expand into the full player, with progress and controls.
- It picks the right player: Spotify registers twice over MPRIS, and Podisland ranks players by playing, art and
  title.
- Video in a browser (YouTube in Firefox) doesn't pop it; music sites in a browser still do.

### Audio hand-off between the iPhone and the PC
<p align="center">
  <img src="docs/gifs/island-handoff.gif" alt="Hand-off island" width="600"><br>
  <img src="docs/gifs/handoff-devices.gif" alt="iPhone in, iPhone out, laptop in" width="340">
</p>

When the audio moves to the iPhone, an iPhone spins in with its screen waking up. When it comes back, the iPhone
spins away and the laptop's closed lid swings in with its light bar lit red. The island reads the hand-off from the
AirPods' own audio-source reports.

The hand-off itself runs on a patched build of
[mhijazi1/librepods `linux-parity`](https://github.com/mhijazi1/librepods/tree/linux-parity). That fork talks to the
AirPods the way a Mac does, based on captures from a real Mac:

- **Apple identity.** BlueZ advertises an Apple Device ID, so the AirPods multipoint with the PC.
- **Mac-style messages.** The PC announces itself to the other Apple hosts and relays its audio category
  (100 idle, 301 playing) as OPACK smart-routing messages.
- **Idle ownership.** When the PC stops playing, it keeps the AirPods idle, like macOS does.

On top of the fork, Podisland adds:

- **Blip take-back.** When the iPhone grabs the AirPods for a one-second notification while the PC is playing, the
  PC no longer pauses and hands over. It takes the AirPods back as soon as the iPhone's sound ends, and only treats
  it as a real switch if the iPhone keeps playing for more than 6 s.
- **Volume keeper.** AVRCP would push the iPhone's volume onto the PC when the audio returns. Podisland remembers
  the PC's own level and puts it back.
- **State export.** It writes the AirPods state to `$XDG_RUNTIME_DIR/librepods/state.json` and serves
  `librepods-ctl` commands for the shell.

### Audio routing
- While the AirPods are connected, they are always the PC's output (`audio-autoswitch`).
- A Bluetooth card that connects with no audio output (its profile is left `off`) is switched to A2DP (AAC) within
  the first seconds.
- The laptop's broken-right-speaker filter chain stays on the speakers and is never dragged onto the AirPods.

## Known limits

- **PC → iPhone isn't automatic.** iOS switches the AirPods automatically only between devices signed in to the
  same Apple Account, and a Linux PC can't join it. Playing on the PC takes the AirPods from the iPhone
  automatically; to go back, tap the AirPods in the iPhone's Control Center (AirPlay). The PC yields cleanly, with
  no reconnect.
- The LE features (lid, nearby, case battery) need `Experimental = true` in `/etc/bluetooth/main.conf`.
- Apple's own artwork isn't included; see [Apple assets](#apple-assets).

## Repository layout

| Path | What it is |
|---|---|
| `shell/plugins/s0mb.airpods` | AirPods island: card, compact bud island, nearby notice, hand-off card, controls panel, 3D clips and render pipeline |
| `shell/plugins/s0mb.ears` | The notch ears (pods, case, music, recording, dictation, battery) |
| `shell/plugins/s0mb.island` | Music island |
| `shell/plugins/s0mb.islands` | Bar chips and the center notch the islands grow from |
| `shell/plugins/s0mb.common` | `IslandBus` (who owns the island, player ranking) and `IslandMorph` (the grow and shrink card) |
| `librepods/podisland-linux-parity.patch` | Podisland's changes to the LibrePods fork (state export, ctl socket, blip take-back) |
| `scripts/` | `audio-autoswitch`, `airpods-volume-keeper` |
| `systemd/` | User units for the above and for the LibrePods build |
| `legacy/` | The earlier patch set for upstream LibrePods (C++), kept for reference |
| `brand/` | Logo, icons and lockups |

## Install (Omarchy 4.5)

```bash
# 1. LibrePods with Mac-like hand-off and Podisland's patch
git clone -b linux-parity https://github.com/mhijazi1/librepods.git
cd librepods && git checkout ec934719d2acc1a20840dead3753bed5d8b39d8a
git apply /path/to/podisland/librepods/podisland-linux-parity.patch
cd linux-rust && cargo build --release
install -m755 target/release/librepods ~/.local/bin/librepods-handoff

# 2. BlueZ: Apple Device ID (multipoint) and the LE monitor
#    /etc/bluetooth/main.conf  [General]
#      DeviceID = bluetooth:004C:0000:0000
#      Experimental = true
sudo systemctl restart bluetooth      # then re-pair the AirPods once

# 3. Shell plugins and helpers
cp -r shell/plugins/* ~/.config/omarchy/plugins/
install -m755 scripts/* ~/.local/bin/
cp systemd/*.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now librepods-handoff audio-autoswitch airpods-volume-keeper
omarchy restart shell
```

Add the controls shortcut to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + ALT + A", "AirPods controls", "omarchy-shell airpods controls")
```

Debug commands: `omarchy-shell airpods show | exit | hide | state | controls | handoff phone|pc` and
`omarchy-shell island peek | media | state`.

## Apple assets

The controls panel's bud loops, and the worn-bud and case stills used by the notch and the hand-off card, come from Apple's own pairing card videos
(iOS `SharingDeviceAssets`). They are Apple's copyright and are **not** in this repository. Extract them from your
own device's MobileAsset into `shell/plugins/s0mb.airpods/airpods/clips/` and `.../renders/`. Without them, those
spots stay empty, and everything else works.

## Re-rendering the 3D clips

`shell/plugins/s0mb.airpods/airpods/render3d/` holds the offline renderer: a Quickshell `View3D` frame stepper that
draws on the background layer so it never covers your work, plus clip timelines and ffmpeg encoding.

- `run.sh` renders the AirPods clips.
- `run-phone.sh` renders the iPhone and laptop clips.
- The models aren't redistributed; download them from the credits below and convert them with `balsam`.

## Credits

- [LibrePods](https://github.com/kavishdevar/librepods) by kavishdevar, and the
  [linux-parity fork](https://github.com/mhijazi1/librepods) by mhijazi1 (AGPL-3.0).
- "AirPods Pro 3" model, Sketchfab (Standard licence). Only renders are included.
- ["iPhone 11 Pro Max"](https://sketchfab.com/3d-models/iphone-11-pro-max-6db438a9c4604274bd2767491f32f4cd) by
  Spellmansp, CC-BY-4.0.
- ["Laptop and mouse"](https://sketchfab.com/3d-models/laptop-and-mouse-c6e193ac304e477aaed7946289dbe150) by Nick
  Broad, CC-BY-4.0. Only the lid is used, with its light bar recoloured red.
- [Omarchy](https://omarchy.org) and [Quickshell](https://quickshell.org).

AirPods, iPhone and Mac are trademarks of Apple Inc. Podisland isn't affiliated with Apple.

## License

AGPL-3.0 (same as LibrePods). See [LICENSE](LICENSE).

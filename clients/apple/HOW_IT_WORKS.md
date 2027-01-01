# FluxArc: how it works (details)

For anyone who reads or fixes the code. The code says what each block does; this file says why the
hard parts are the way they are. When you change a part, update its section here.

## 1. What FluxArc does
A gaming PC (the **host**) sends picture and sound over the network. The Mac receives, decodes and
shows them, then sends keyboard, mouse and controller input back.

FluxArc is built on Punktfunk, so the code has two parts:

| | Where | Editing |
|---|---|---|
| **FluxArc's own** | folders named `FluxArc/` | Free |
| **Upstream Punktfunk** | everything else | Keep changes small: each edited line can conflict on the next upstream update |

## 2. Four layers
```
PunktfunkClient   Interface: windows, host cards, library, Settings
      ↓ calls
PunktfunkKit      Engine: connection, decoding, presentation, audio, controllers
      ↓ calls
PunktfunkShared   Shared types and settings
      ↓
Rust core         Network protocol (PunktfunkCore.xcframework, source in crates/)
```
A layer calls the one below it. A lower layer knows nothing about the ones above.

## 3. FluxArc folder map

Find by job: pick a branch, then open the file named after the thing you want to fix.

### Engine: `Sources/PunktfunkKit/FluxArc/`
```
FluxArc/
├── Display/                  The picture, from decoder to screen
│   ├── Picture/
│   │   ├── StageMetrics        present pacing, refresh rate, low latency mode
│   │   ├── DrawTimer           GPU time of the draw pass
│   │   ├── MacLoad             how busy the GPU is
│   │   ├── Anime4K             Anime4K upscaler
│   │   ├── PictureEnlarger     enlarges game covers
│   │   ├── NeuralReading       Filter numbers shown in the overlay
│   │   └── StreamReadout       stream numbers shown on screen
│   └── Filter/               FluxArc Filter (a neural network adds detail)
│       ├── NeuralStage         processes one frame
│       ├── NeuralEngine        loads the models and runs them
│       ├── NeuralShaders       GPU code (Metal)
│       ├── NeuralGate          decides which frame gets processed
│       ├── NeuralGovernor      sheds load when the Mac can't keep up
│       └── CharacterFinder     finds characters in the frame
├── Network/
│   ├── AirDrop/              pauses the AirDrop radio while streaming
│   │   ├── AirRadio            entry point: permission, start, stop
│   │   ├── AirRadioAccess      registers and removes the root helper
│   │   ├── AirRadioHelper      recognises our own root helper
│   │   ├── AirRadioChannel     orders the pause, reads the state
│   │   └── AirDropStatus       status text shown in Settings
│   ├── Link/LinkHint         hint when the network is poor
│   ├── Tailscale/
│   │   ├── TailnetNode         Tailscale inside the app
│   │   ├── HostRoute           whether a host goes over LAN or Tailscale
│   │   └── LinkSample          measured link speed
│   └── Moonlight/            Sunshine and Apollo hosts
│       ├── MoonlightSession    one stream session
│       ├── MoonlightHost       pairing, game list
│       ├── MoonlightInput      sends keyboard, mouse and pad input
│       ├── MoonlightRate       automatic bitrate
│       └── SessionBackend      what both host kinds share
├── Audio/MacSpatial          spatial audio
├── Controller/
│   ├── Navigation/           moving around the app: PadStops, PadPointer, PadDrop, InputKind
│   ├── Hardware/             DualSense: PadAudio, PadBluetooth, PadRawReader, PadProfiles, DualSenseTriggerWire
│   └── Test/                 test page: PadModel3D, PadPartModel, PadTestLayout, PadWaves,
│                             PadWeapons, PadHapticDemo, PadTriggerBuzz, PadTouchTrail
├── Input/HeldContacts        fingers and buttons currently held
├── Stream/                   While playing
│   ├── SessionPolicy           applies settings to a session
│   ├── InstantResumeWait       reconnects when the network changes
│   ├── InputDelay              estimates input latency
│   ├── StabilityGuard          steps down when the stream stutters
│   └── PeerTraffic             measures AirDrop and AirPlay traffic
├── Live/                     Broadcasting: LiveBroadcaster, CameraCapture, LiveMic, RTMPPublisher, RTMPWire
├── Security/SealedStore      keeps keys sealed with the Secure Enclave
├── Diagnostics/FaultLog      writes the status report
├── Diagnostics/CrashTrap     records a crash for the next launch
└── App/FluxVersion           version line
```

### Interface: `Sources/PunktfunkClient/FluxArc/`
```
FluxArc/
├── Look/          colours, glass, themes: DesignSystem, MacAppearance, GlassTabs, DropBar, Holiday*, PageScroll, FluxBrand (opening animation), SettingIcon
├── Hosts/         host cards: HostPanel, HostQuick, LinkBench, TailnetSection, TailnetModel (sign-in and peers), MoonlightSheet, CouchMode
├── Library/       MacGameSettingsView, CoverDrop
├── Stream/        while playing: StreamOverlay, DropPanel, MacStreamTools, FluxBoost
├── Settings/      RefreshPicker, UpscaleRow, NeuralRow, StreamPolicySection, FluxUpdates,
│                  LanguageSection (picker, live switch), DisplayProfileRows, StreamPreviewSection, AirDropPermissionSheet
├── Controller/    test page and on-screen keyboard: ControllerTestView+FluxArc, PadKeyboard,
│                  PadTestSection, PadCarousel, PadTestReveal, PadDetailsView, PadProfilesView, PadStrengthRow
├── Diagnostics/   Help → Show Error Report: FaultLogCommands
├── Live/          broadcast panel: LivePanel, LiveControls, LiveLevels
└── Testing/       walks through the app by itself to test the interface: ShotPadWalk, ShotFilm, ShotPadDemo
```

### Shared: `Sources/PunktfunkShared/FluxArc/`
```
FluxArc/
├── StreamPolicy, MacGameOverrides   per-network and per-game settings
├── NeuralSettings, UpscaleQuality   Filter level and upscale level
├── StreamPreview                    the preview box in Settings
├── LiveSettings                     broadcast settings
├── HostAddress                      host addresses
└── Holiday                          holidays for themes
```

### Upstream files that matter
| File | Job |
|---|---|
| `PunktfunkClient/PunktfunkClientApp.swift` | App entry point |
| `PunktfunkClient/ContentView.swift` | Shows the home page or the stream |
| `PunktfunkClient/Home/MacShellView.swift` | Switches between hosts and library |
| `PunktfunkClient/Home/HostCards.swift` | Host cards |
| `PunktfunkClient/Home/LibraryView.swift` | Game library |
| `PunktfunkClient/ConnectFlow.swift` | Steps before connecting |
| `PunktfunkClient/Session/SessionModel.swift` | State of a session and its statistics |
| `PunktfunkKit/Connection/PunktfunkConnection.swift` | Bridge to the Rust core |
| `PunktfunkKit/Video/Stage2Pipeline.swift` | Receives, decodes, schedules frames |
| `PunktfunkKit/Video/MetalVideoPresenter.swift` | Draws frames on the GPU |
| `PunktfunkKit/Views/StreamView.swift` | Stream surface, takes keyboard and mouse |

## 4. What happens on Connect
```
Host card (HostCards)
  → ConnectFlow            checks pairing, unlocks, picks the player
  → SessionModel           opens the session, holds its state
  → PunktfunkConnection    connects: direct LAN, or through TailnetNode
  → StreamView             creates SessionPresenter
  → Stage2Pipeline         the loop below
```

**One frame:**
```
network → PunktfunkConnection → VideoDecoder
        → Stage2Pipeline (picks when to show) → MetalVideoPresenter (colour, upscale) → screen
```

**Sound:** network → `SessionAudio` → speakers. The microphone goes the other way through `MicUplink`.
**Control:** `InputCapture` (keyboard, mouse) and `GamepadCapture` (controllers) → `PunktfunkConnection` → host.
Rumble and trigger effects come back through `GamepadFeedback`.

**Moonlight hosts** take the same path. `MoonlightSession` follows `SessionBackend`, so decoding and
presentation don't care which kind of host it is.

Moonlight bitrate lives in `MoonlightRate.swift`. The app doesn't detect the host type: once video
arrives it asks for the current rate over `/bitrate`, three tries one second apart. If the host
answers, the core optimiser (`abr::Driver`, called through `rate.rs`) raises and lowers it. Three
refusals keep one rate for the session. A silent host (network lost) stays on Auto and is retried
after 1, 2, 4, then 8 s, with `Retrying` in the HUD: giving up would leave a high rate stuck after one
drop. The opening rate is the smaller of what the picture needs and 70% (wired) or 50% (Wi-Fi) of the
Mac's link; outside the home network at most 20 Mb/s, because the Mac's speed says nothing about the
path. A number the player typed is kept. The number at connect includes about 20% FEC while `/bitrate`
sets the encoder directly, so send 4/5 and read back 5/4. Encode time and keyframe requests are not
fed to the optimiser.

Every session, Moonlight included, goes through `SessionPolicy.apply`: network policy, then per-game
overrides, Competitive last. After a lost network a Moonlight session redials by `RedialBudget`, but
only resumes the same app. If that app closed, say so and don't start another. Sunshine keeps the old
session for about 10 s, so a refusal then is retried.

Moonlight can't use the built-in Tailscale because the GameStream library opens its own UDP. If a
tailnet host is unreachable and the Mac has no Tailscale `utun` route, the app asks for the Tailscale app.

## 5. Where to look for a fault
| Symptom | Files | Log category |
|---|---|---|
| Can't connect | `ConnectFlow`, `PunktfunkConnection` | `session`, `core` |
| Can't get through Tailscale | `TailnetNode`, `HostRoute` | `core` |
| Stutter, high latency | `Stage2Pipeline`, `SessionPresenter`, `StageMetrics` | `present`, `stats` |
| Wrong colour, wrong HDR, blurry | `MetalVideoPresenter`, `UpscaleQuality`, `Anime4K` | `presenter` |
| Filter not running, flicker, ghosting | `NeuralGate`, `NeuralStage`, `NeuralGovernor` | `neural` |
| Broken or black picture | `VideoDecoder`, `StreamPump` | `video`, `pump` |
| No sound, crackling | `SessionAudio`, `AudioRing` | `audio` |
| Wrong controller buttons in game | `GamepadCapture`, `PadProfiles` | `gamepad` |
| No rumble, silent pad speaker | `PadAudio`, `PadBluetooth`, `GamepadFeedback` | `pad-audio`, `pad-bluetooth` |
| Controller can't reach a button in the app | `PadStops` | |
| On-screen keyboard missing | `PadKeyboard`, `PadPointer` | |
| Wrong host card | `HostCards`, `HostQuick` | |
| Grey strip or wrong background | `MacShellView` (`WindowBase`), `DesignSystem` | |
| Broadcast fails | `LiveBroadcaster`, `RTMPPublisher` | |
| Update fails | `FluxUpdates`, `updater/flux_update.py` | |

**Read the log** right after the fault; macOS drops detailed entries quickly:
```bash
/usr/bin/log show --last 5m --info --debug --style compact --predicate 'process == "Punktfunk" AND subsystem == "io.unom.punktfunk"'
```
For one category add `AND category == "present"`.

**Report.** `~/Library/Containers/io.unom.punktfunk.clone/Data/Library/Logs/FluxArc-report.txt`
(Help → Show Error Report) lists each area (Display, Sound, Network, Controller, Keyboard and mouse,
FluxArc Filter, VR, App, Crash) as `OK` or with its number of errors, then time, file and line, function and
message of each. It is written at launch and on each new error, and only when its text would change: a
second healthy launch leaves it alone. A repeat from one place is written at most once a minute. The
last report with errors is kept as `FluxArc-report.old.txt`.

`OK` means no `ClientLog.error` or `.fault` since the app opened, not that the area was tested: a
stutter or a wrong-looking animation logs nothing.

**Crashes.** `Diagnostics/CrashTrap` writes the signal and call stack to `FluxArc-crash.txt` as the app
dies; the next launch moves it into the report with the function's name (no line number). A force quit
or a macOS kill leaves nothing; macOS's full report stays in Console → Crash Reports.
Report errors through `ClientLog` so they appear, and add new categories to `FaultArea`.

## 6. How to fix a fault
1. Reproduce it, then open the report and the log.
2. Find the file in the table above. To find text you see on screen: `grep -rn "that text" Sources`.
3. Fix it in one place, then build and test (section 9).
4. Review the change with `git diff`. Drop one file's change with `git checkout -- <file>`.
5. If a new build is broken, open `FluxArc.prev.app`, the previous one.

## 7. Easy to break

### Presentation
- Stream overlay (`StreamOverlay` draws, `StreamReadout` holds numbers, `SessionModel.measure` gathers once a second). "Frame time" counts only decode and GPU on the Mac; network and host are in "Latency" because they don't occupy a frame slot. Decode and GPU run in parallel, so a sum longer than a frame isn't necessarily late; the overlay then adds a line. The player wants Frame time as one bar, not lanes. Input latency measures the most used device of that second: Device is half the gap between two reports (mean wait; keyboards have none), Mac is from the event time (`lastEventTimestamp` or `NSEvent.timestamp`) to the send, Network is half the round trip. Bluetooth airtime and processing on the PC can't be measured from the Mac. `DrawTimer` times Draw with the GPU clock; the rest of GPU time is Upscale, sharpening included. "Too slow" shows only when one part exceeds a frame. The VRR light is inferred: the screen can vary, the app allows it, and frame pacing follows the fps.
- "Frame time" is shown against the fps actually displayed. "Limited" appears when fps is below the request and the stages that share the GPU add up to more than a frame. PyroWave decodes on the GPU so Decode is added; HEVC, H.264 and AV1 decode in their own block in parallel, so Decode is judged alone.
- Target latency and bitrate come from the core via `punktfunk_connection_hud_numbers`, not from parsed text. A Moonlight host has no core latency, so the overlay shows only what the Mac measures; target bitrate comes from `MoonlightRate`.
- DisplayLink ticks are how often the app is woken, not the refresh rate. "Screen now" uses the gap between frames that really reach the screen (`StageMetrics.screenHz`). Don't use `NSScreen.lastDisplayUpdateTimestamp`: drawing 120 times a second it reports 69, drawing 60 it reports 90.
- macOS only runs DisplayLink at divisors of 120: 120, 60, 40, 30. Asking for 75 gives 60 and loses frames.
- When DisplayLink runs slower, present times must still be computed on the 120 grid. Using the slow beat adds up to 33 ms.
- Don't change `maximumDrawableCount` or the pacing choice without measurements.

### Controllers
- Only `PadStops` decides which element can be selected. A view that should be one adds `.padStop(...)`; a row with one button adds `.padRow()`.
- Buttons still held from a stream must be released before they navigate.
- The on-screen keyboard must not take focus from the text field. It opens only with a controller.
- Test page: hold O for 2 s to start or stop, tap O to go back.
- Rumble test: DualSense uses HD rumble, other pads play the same pattern on normal motors (`HapticDemo.motorSteps`). Xbox trigger motors show only when macOS reports them (`ControllerTester.hasTriggerMotors`).
- Recording the intro video with sample data: scene `30-pad-walk`, commands `film`, `cut`, `real`, `model`, `rumble`, `buzz` in `ShotPadWalk.swift`.
- Bluetooth rumble has very little bandwidth. `PadBluetooth` keeps at most 2 packets in flight and never bunches packets to catch up.
- Don't ask a DualSense to send its microphone over Bluetooth: macOS reads it as button presses.
- Rumble waves are drawn in DualSense space and moved to each model's grip with `gripTip` in `PadPartModel`. Measure this point for every new model, or the waves sit off the grip.
- Xbox trigger waves (`PadTriggerBuzz`) share the grip wave shape. A GameCube pad has one motor, so both sides rumble together (`hasOneMotor`).
- Wave lights (`PadWaves`, `PadTriggerBuzz`) must sit in front of the pad. Range is in scene units, not the parent node's scale, so large scenes (`PadPartScene`) need their own range and power.
- DualSense Edge button symbols are separated by the plastic's base colour, not the lit colour; by lit colour they vanish under light.
- The touchpad trail (`PadTouchTrail`) reuses a fixed number of particles to stay light on the GPU.
- Animations on the GitHub page must be under 10 MB, or GitHub serves them as downloads.
- The 3D models are cut by position. A new model file must be cut again or its buttons won't move.

### Network
- Tailscale runs inside the app, not as a system VPN. The core connects to a port on this Mac and `TailnetNode` forwards it.
- Show "Direct" or "Relay" only as Tailscale reports it, never guessed from addresses.

### AirDrop pause
- `Pause AirDrop While Streaming` turns `awdl0` off during a stream because a nearby iPhone makes the Mac's Wi-Fi hop channels and the stream loses packets. The sandboxed app can't do this, so `native/radio` is a small root helper. Turning the setting on registers it with `SMAppService`, macOS opens Login Items for one approval; turning it off removes it. No password script: it looks like malware. `AirDropPermissionSheet` states the reason, what it does and a privacy promise before opening Login Items. It appears once on launch outside a stream (`AirDropPermissionAsk`); after Not Now it isn't asked again. The password field is always macOS's; the app never draws one. The app publishes its process id over Darwin notifications; the helper turns the radio off, turns it off again if macOS turns it on, and restores it when the stream ends or the app dies. `native/radio/test.sh` tests it without touching the real radio. On first run it removes the helper from build 253.
- The helper only turns the radio back on if it turned it off: the marker is written to disk before the change and cleared only after the radio reads on. A radio that was already off stays off. A failed switch is retried 5 times then reported on `.status`; the marker stays for the next run.
- macOS 27 refuses to register a helper without a sandbox when the app has one ("target executable must be sandboxed"), and the old app swallowed the error. `radio.entitlements` enables the sandbox with `(allow default)`: it satisfies macOS and leaves rights unchanged. A sandboxed bare executable must embed `Info.plist` or it dies on launch.
- macOS pins the helper's approval to its `cdhash`. An update with a different helper makes macOS kill it ("Launch Constraint Violation") and may reset the approval, so on launch the app compares fingerprints, registers again and asks once if needed.
- Build 253's helper shared the channel name `clone.radio` with 254–268 and also reported ready as 1. The channel is now `clone.airdrop`; ready carries pid and protocol number, and the app only gives orders when that pid is root and is the file inside the running app. The protocol number lives in two places: `radio.c` and `AirRadioHelper`, and they must match.
- Removing build 253: tell it to quit so it restores the radio itself, delete files only when `launchctl print` returns 113 (service gone), and delete the plist last so an interrupted removal can resume. The old marker doesn't say whether the radio was on, so don't switch it on for it.
- Updating while the helper runs: the app sends `hello`, the helper sees its file was replaced, restores the radio and exits, and launchd starts the new one.
- Picking the route: the path to the PC's address first, then the default route (VPN and Tailscale use it), then the interface list only if it has exactly one kind. Otherwise it's unknown and the radio is left alone.
- The radio is only paused when the physical path is Wi-Fi. Over VPN, look at the first real interface, not the address. Settings shows `Paused` only when the helper confirms it for this process.
- Status truth (`AirDropStatus`): the switch is the saved wish, the coloured line is the real state. "Paused now" only when the helper confirms. Opening the tab never asks for permission.
- macOS may refuse to register again right after removal, so the app retries after 1 s and 3 s, then asks the player. Turning the setting off wins over a renewal in progress. An owed question is kept until the sheet really appears.
- Turning the setting off stops orders at once, but the status stays if macOS hasn't removed the permission or the radio isn't back. A refused registration is an error; only Not Now counts as declining. The helper listens only to the app that contains it; its sandbox is not the permission boundary.

### Interface
- A button inside another button gets no clicks. Buttons on a host card are a layer beside the card.
- System colours (`.green`, `.primary`) on glass turn white or black. Use concrete ones such as `DS.online`.
- Glass is for floating layers. Page changes only fade: resizing a whole glass page stutters.
- Floating panels (`DropPanel`) open and close with Core Animation on the layer, so they stay smooth while content is built. Don't animate by resizing the glass: layout would run every frame.
- A new page (`PageArrival`) is fully built before it fades in.
- No background pictures for the window or host cards: plain interface, theme choice only (`MacTheme`). Game covers stay.
- A custom game cover is upscaled once with MetalFX when chosen and saved.
- The PC information page (`Hosts/HostPanel.swift`) is a `DropPanel`, not a window: from a full-screen window a new window also goes full screen, and the O button's Esc would leave full screen.
- The O button sends Esc when there is nothing to go back to. On the full-screen home `MacShellView` swallows it, except while connecting or waking, where Esc cancels.
- A scroll region has one owner: on a tab change the old page is still in the window briefly, so the new page skips taken regions (`PageScroll`).
- The scroll indicator has its own 20 pt lane and never covers text. Drop panels shrink with the window.
- Home hints follow the last used device (`InputKind`). The mouse counts after 24 pt or a click, so a shaking desk doesn't flip the text. A pointer pushed by the left stick still counts as a controller.
- A card's menu has a connect item when clicking the card opens the library, because a controller can't select buttons inside a card.
- Card button: "Wake and Connect" only when the app can really wake it, otherwise "Try to Connect".

### Settings and preview
- Saved differs from running: Competitive changes only the session's copy. Upscaling and HDR show "Saved · Paused…" with a button to Competitive. If Anime4K is too heavy the picker keeps it and says MetalFX is running instead.
- `StreamPreview` uses the same `EffectiveSettings.resolve` as connecting, so it must follow the presenter's rules (at least 1.2×, MetalFX replaces a too-heavy Anime4K).
- The preview follows the real stream path: the PC sends the small size, the upscaler raises it to the chosen size, then the Mac fits it to the screen. Fill and Stretch that change the ratio say "Not used".
- A render scale above 1 isn't guessed: whether the PC can downscale is known only at connect, so the preview shows both.
- Target is written in Hz. FPS appears only in the overlay, because that one is measured.

### Upscaling
- Two upscalers: MetalFX (default) and Anime4K. FSR 4 Lite was removed: FSR 2 and later need motion data a stream doesn't have, so the picture was softer or more jagged than MetalFX.
- Anime4K (`Anime4K.swift`) is a small network on the GPU. Settings has two choices, Anime4K (M) and Anime4K S. The app never switches between them. Weights are in `Resources/Anime4K` with their MIT licence.
- With HDR, Anime4K runs directly on the 10-bit PQ signal. Of five methods measured PQ was closest to the source. Linear HDR (`HdrMode.linear`) still uses MetalFX.
- If Anime4K can't be created the app falls back to MetalFX.
- MetalFX draws fine detail about 1.5× stronger than the source, so distant objects shimmer as the camera slides. `pf_sharpen` mixes back 45% of a bilinear upscale. On a compressed scene: shimmer 1.07 → 0.69, detail 155% → 97% of source, PSNR +0.9 dB, about 1 ms more GPU at 4K. Catmull-Rom was slightly closer but pushed P95 at 4K120 to 8 ms of an 8.3 ms budget. Raising Sharpness fades the mix out; 100% is plain MetalFX plus sharpening. Linear HDR isn't mixed.
- Anime4K is locked near 4K (over 6 million pixels) above 60 Hz (`Upscaler.fits`); MetalFX replaces it, Anime4K S stays available. M needs 6–11 ms, at or past the 8.3 ms of 120 Hz. The choice is remembered and runs again at 60 Hz.
- Sharpening adds shimmer. On a still compressed scene: Anime4K 0.67, MetalFX 1.08; full sharpening more than triples it. Strength must follow the slider.

### FluxArc Filter
- It sits between decoding and the ready queue: `NeuralGate` takes a decoded frame, `NeuralStage` returns one of the same size and format, so MetalFX, Anime4K, HDR and pacing need no change. PyroWave doesn't pass through here.
- The network is 5–8× slower than a frame, so nothing waits for it. Each run we keep the difference (network output minus input), then every frame shift it by the measured motion and add it to the newest frame. The picture is always new; only the added detail is old.
- Detail accumulates over frames (`neuralGather`, about 0.14 s at default stability), shifted by motion. Cross-fading two results jumped a step each time; accumulating cut flicker by 30%.
- The difference is dropped where the new picture no longer matches the captured one (occlusion, cuts, older than 1.1 s) and at the edge between two motion directions. Strength fades rather than switching off.
- Red streaks and spots on cloth and smooth skin were holes, not the network's painting. Flat areas give nothing to track, motion differs 6.7 points between neighbouring cells, is treated as an edge and the detail is cut out. `neuralTrack` now takes the neighbourhood's mean motion when it matches almost as well (within 0.3 points), and calls an edge only when a neighbour's motion can't explain the pixel. Costs 0.2–0.4 ms GPU per 4K frame.
- The network's light and colour are what make faces look real, so inside a character region keep nearly all of it and amplify by Character Detail. Outside use half to keep the original lighting.
- The network looks at up to two people in turn, each with their own region, and sometimes the whole frame (weight 0.25). The older whole-frame layer isn't shown inside a character region.
- Use a square box around the person, not a person mask: the mask scans sparsely, lags and leaves a rim on hair.
- Inside a character region `align` matches to sub-pixel. A pixel or two off smears skin and collars. The motion picture has lifted shadows. At 120 fps it aligns twice instead of three times.
- Where alignment is poor the result is dropped (`loose`), and added detail is capped at about half the pixel's brightness (`room`). Without both, collar lines fall onto dark shirts as blue dots and brown streaks.
- The network runs with style 1, tone 2, structure 2 (`look` in `FluxNeural.swift`). Style 0 gives grey skin. Tried and rejected: auto mask, 2–3 stacked passes, styles 32 and 128.
- `neuralLuma` computes brightness with neutral colour (half the chroma coefficients added). Using only the Y coefficient and red offset gives a nearly black motion picture and wrong motion and cuts.
- Scene cut: over 20% of cells don't match the previous frame (`cutShare`). Cuts measure 30%+, normal motion under 10%. The GPU drops old detail in that same frame, including a pass in flight (`w` of `track` is 0).
- Very saturated areas (red lights) take only brightness changes, not the network's colour.
- Added pink-red is capped at 5% of the pixel's brightness, 15% of the excess beyond. Brightness and detail aren't reduced.
- Auto picks by decoded frame width: up to 1920 Quality, up to 2560 Balanced, larger Performance. `NeuralGate` checks each frame and reloads on a change, showing the original meanwhile.
- The `FluxArc Filter (Experiment)` switch turns on Auto.
- Remove Model deletes only `Small.dlssmodel` and `HT.dlssmodel` in the app's container, then turns the filter off. The player's originals are untouched. The button appears by file size, not `isInstalled`, so a build without the engine can still delete.
- The player sees "FluxArc Filter". Code still says `Neural…` and setting keys are unchanged.
- The overlay adds a `Filter` line when on: added latency and network passes per second. That latency is already inside On-screen latency. Debug FPS Overlay adds network size and GPU time.
- ⌃⌥⇧F toggles the filter during a stream. Off, frames still go through `NeuralStage.submit` to keep order, and the model stays in RAM.
- `How to Get the Model` opens a guide and downloads nothing: NVIDIA doesn't ship `nvngx_dlssnr.dll` separately and copies online may be modified.
- Settings names the DLL versions that work: 310.9.16.0 (both models) and 310.8.0.0 (HT only). Update that line in `NeuralRow.swift` when MLX-DLSS adds one. Both tool output names (`NeuralRendering*.dlssmodel`) and `HT`/`Small` are accepted.
- The engine (`libFluxNeural.dylib`, `mlx.metallib`) isn't in the repo. `native/neural/build.sh` builds it; packaging copies it into `Contents/Resources/Neural` and signs it before the app. Without it the app runs, just without the filter.
- The app ships no model. The player picks a folder with `Small.dlssmodel` or `HT.dlssmodel` and the app copies it into its container. With the engine or model missing, frames pass straight through.
- Filter Strength defaults to 120%, max 200%, chosen by the player after comparing 100–150%. At 150% wrinkles turn red in warm dark scenes; 200% turns skin orange.
- `neuralGather` softens confidence around each pixel and `neuralApply` limits darkening (22% off skin, 45% on skin). Without both, high strength leaves blotches and lines through hair.
- At 120 fps the network follows one person only.
- The network always runs without memory: it holds one history while we alternate regions.
- `NeuralGovernor` reduces the work before frames get late: longer pauses, then lower resolution, then stop. The compose budget is 70% of a frame but at least 8 ms.
- Balanced uses the HT 432p network, not Small 540p: same time, clearly better skin and light.
- MLX submits one GPU operation at a time (`operationsPerBuffer = 1`) so composing can slip in between: p95 5.6 ms against 7.8 ms with 40 batched.
- Core ML and the Neural Engine were tried and dropped: compiling for the Neural Engine didn't finish in 8 minutes.
- `tools/NeuralBench` measures with recorded video, without the app or a stream.

### Themes
- Holiday themes (`Holiday`, `HolidayLook`, `HolidayWorld`) turn on for their dates, then restore the chosen theme. No calendar is stored: the app asks macOS for the lunar date on launch and at midnight. macOS 26+ uses the Vietnamese lunar calendar, older uses the Chinese one (one day off in 2030).
- Tet has two scenes: `tetEve` from the 26th of the last lunar month, `tet` from day 1 to day 6. The countdown counts to day 1.
- Diwali is the new moon between 17 Oct and 15 Nov and the day before, approximated. It wins over Halloween except on 31 Oct.
- National holidays carry their flag (`Nation`); international ones don't.
- The Holiday theme box shows the running theme even when applied automatically. Choosing None on a holiday also turns off automatic apply.
- Holiday scenes run only while the window is in use, at 30 fps, and stand still with Reduce Motion.

### Updates, pairing, keys
- `flux_update.py` takes FluxArc's difference and applies it to a new upstream. Only committed work counts.
- Keep the bundle id `io.unom.punktfunk.clone` and the "FluxArc Local Signing" signature. Changing either loses pairing and sign-in.
- Moonlight is GPL-3.0: publish the source of exactly what you release.
- Controller test page: rumble and trigger buttons show only while testing (`PadTestReveal`), space reserved so the 3D model doesn't jump.
- Choosing the pending item again resumes it (`DialTarget.resumesWaiting`). An item that runs `steamos-session-select` drops the session, so the reconnect sends no launch.
- Resume doesn't rebuild the stream view, so `SessionModel.exitBackground` reloads the per-game choices (`MacGameOverrides.applyLive`). Only values in `LiveSettings` change mid-session; add a new one to the top group of `MacGameSettingsView`. Global settings are fixed at Connect.
- The device identity key and the livestream key live in `SealedStore`: a file in the app's container encrypted by the Secure Enclave, not the Keychain, which re-asks on every self-signed build. The first read copies from the Keychain. A damaged file is an error, never overwritten. A Mac without a Secure Enclave keeps using the Keychain.
- The version line reads the channel from `SUFeedURL`: present means a GitHub download (`CFBundleVersion`, Sparkle checks the appcast), absent means a local build (`FluxArcBuild`), which must not claim to be the latest. A local build has `CFBundleVersion` 1, so never give it `SUFeedURL`.
- A host card promises "wakes on connect" only for a LAN address: the wake packet doesn't cross Tailscale. The app can't tell asleep from unreachable, so it says Offline.
- `punktfunk-ffi/src/rate.rs` is the C bridge for automatic bitrate on GameStream sessions; no probe runs, so only the stream shape and the caller's cap bound the climb. One thread per handle. A delay far beyond the first reading means the host clock wrapped, not congestion.

## 8. Where settings are stored
In the app's UserDefaults. Names starting with `fluxarc.` or `clone.` are FluxArc's.

| Name | Meaning |
|---|---|
| `clone.theme`, `clone.accent` | Theme and accent colour |
| `fluxarc.holidayAuto` | Apply holiday themes automatically, on by default |
| `fluxarc.holiday` | Holiday theme picked by hand: `None` or a holiday name |
| `fluxarc.boost` | Pause background work while streaming |
| `fluxarc.sharpness` | Upscale sharpness, 0% by default to reduce shimmer |
| `clone.instantResume` | Reconnect automatically |

See all: `defaults read io.unom.punktfunk.clone`. Custom game covers are in `HostArt/` in Application Support.

## 9. Build, test, install
```bash
cd clients/apple
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer; unset SDKROOT
swift build --build-tests
swift test --skip-build
```
The shortcut test skips itself while the Mac is locked.

Commit first, then build and install. Stop any stream before installing:
```bash
/usr/bin/python3 ~/STREAMAC/updater/manual_build.py
/usr/bin/python3 ~/STREAMAC/updater/manual_install.py
```

## 10. Where to put a new file
- Something the player sees: `PunktfunkClient/FluxArc/<feature>/`.
- Something underneath, with no interface: `PunktfunkKit/FluxArc/<feature>/`.
- One job per file, named after the main thing inside.
- Each block opens with `// MARK: - Name` and a short English line saying what it handles, and
  closes with `// End: Name`. `Links:` and `// Link:` name the other files it reaches into.
- Anything with a calculation or a tricky condition gets a test in `Tests/PunktfunkKitTests/`.

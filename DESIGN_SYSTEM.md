# FluxArc system design

## 1. What FluxArc does

```
🖥  Gaming PC
      │  picture and sound
      ▼
💻  Your Mac (FluxArc)
      │  keyboard, mouse, controller
      ▼
🖥  Gaming PC
```

## 2. From click to picture

```
You click a PC      HostCards
▼
Check pairing       ConnectFlow
▼
Open a session      SessionModel
▼
Connect             PunktfunkConnection
▼
Decode              VideoDecoder
▼
Pick the moment     Stage2Pipeline
▼
Draw                MetalVideoPresenter
```

## 3. The four layers

```
PunktfunkClient     what you see
└─▶ PunktfunkKit    does the work
    └─▶ PunktfunkShared   shared bits
        └─▶ crates        network (Rust)
```

## 4. Screens (PunktfunkClient/FluxArc)

```
FluxArc
├── Hosts        your PCs
├── Library      your games
├── Settings     all options
├── Stream       on top of the game
├── Controller   test and set up pads
├── Live         broadcast
├── Look         colours and themes
├── Diagnostics  error report menu
└── Testing      pictures and demos
```

## 5. Engine (PunktfunkKit/FluxArc)

```
FluxArc
├── Display
│   ├── Picture      sharpen, numbers
│   └── Filter       FluxArc Filter
├── Audio            spatial sound
├── Controller
│   ├── Hardware     buttons, rumble
│   ├── Navigation   move in menus
│   └── Test         test screen
├── Input            held touches
├── Network
│   ├── Moonlight    Sunshine PCs
│   ├── Tailscale    away from home
│   ├── AirDrop      pause for Wi-Fi
│   └── Link         network hints
├── Stream           keep it smooth
├── Live             camera, broadcast
├── Security         saved secrets
├── Diagnostics      error and crash log
└── App              version
```

## 6. Something is broken

```
What is wrong?
├── Can't connect
│   └─▶ ConnectFlow
├── Stutter or delay
│   └─▶ Stage2Pipeline
├── Wrong colour or blurry
│   └─▶ MetalVideoPresenter
├── Black picture
│   └─▶ VideoDecoder
├── No sound
│   └─▶ SessionAudio
├── Controller does nothing
│   └─▶ GamepadCapture
└── Not sure
    └─▶ Help → Show Error Report
```

## 7. Build and test

```bash
cd clients/apple
swift build
swift test
```

First time? Build the Rust part first: see the README.

## 8. Want the details?

[HOW_IT_WORKS.md](clients/apple/HOW_IT_WORKS.md): every file, the hard parts, and what breaks easily.

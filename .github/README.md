<div align="center">

<img src="fluxarc/icon.png" width="112" alt="FluxArc icon">

# FluxArc

**Play your PC games on a Mac. Built for the couch, a controller and Liquid Glass.**

**English** · [Tiếng Việt](README.vi.md)

[**Download**](https://github.com/suservu123/FluxArc/releases/latest) · Apple silicon · macOS 14+ · unofficial fork of [Punktfunk](https://github.com/punktfunk/punktfunk)

<img src="fluxarc/tour.gif" width="900" alt="FluxArc tour: hosts, library, settings and the controller test">

[Download the video in full quality](https://github.com/suservu123/FluxArc/raw/fluxarc/.github/fluxarc/tour.mp4)

</div>

> [!NOTE]
> Pictures and video show the **next build**, with sample hosts and games.
> Features marked `next build` are in that build and not in the download yet.

## Every controller, tested before you play `next build`

<img src="fluxarc/controllers.gif" width="900" alt="DualSense Edge, Xbox and Steam Controller 3D models with rumble waves">

Hold **○ / B** for 2 seconds in **Settings → Controllers** and the 3D model copies your pad: buttons, sticks, triggers and every motor.

| Controller | What the test runs | What you see |
|---|---|---|
| **DualSense, DualSense Edge** | HD rumble, plus trigger effects: bow, machine gun, shotgun, flamethrower | The model tilts with the pad, the trigger fires, waves rise from the grips |
| **Xbox Wireless, Elite 2** | All 4 motors: 2 in the grips, 2 in the triggers | Waves on the grips, rings on the trigger that is buzzing |
| **Steam Controller, Switch Pro, DualShock 4, 8BitDo** | Both grip motors, same rumble patterns | Waves on the side that is buzzing |

Rumble patterns: heartbeat, rain, engine, footsteps, left to right and more.
Trigger motors need macOS to expose them for your pad.

## Your games, one click away

<img src="fluxarc/library.png" width="900" alt="Library with a running game and the game menu open">

Covers from Steam, Heroic, GOG and emulators in one library. Pick up a running game, or give one game its own resolution, codec and bitrate.

## Use it all from the couch `next build`

<img src="fluxarc/keyboard.png" width="900" alt="On-screen keyboard opened from a controller">

Move through every screen with the controller. Need to type? A keyboard appears for controllers only, never when you use a real one.

## Sharper picture, less to send

<img src="fluxarc/display.png" width="900" alt="Display settings with resolution, refresh rate, upscaling and low latency mode">

The PC sends a smaller picture and your Mac enlarges it for Retina. Pick the upscaler that suits the game:

| | **MetalFX** | **FSR 4 Lite** `next build` `experimental` |
|---|---|---|
| **What it is** | Apple's upscaler, the default | The light model of AMD FSR 4, running on Metal |
| **Picture** | SDR and HDR | 8-bit, 10-bit and HDR |
| **Frame rate** | Follows your stream | **60 fps only**, the refresh rate locks to 60 |
| **Sharpness** | Your own slider | Built in |
| **Status** | Ready to use | **Experimental, only tested on M1 Pro** |

Turn on **Upscaling** in Settings → Display, then choose the **Upscaler**. Side by side pictures will follow after testing.

You also choose the resolution, codec and, in the next build, any refresh rate you type.

## Everything else

| | |
|---|---|
| **Your PCs at a glance** | Online or asleep, LAN or Tailscale, link speed. Wake, sleep and shut down from the card. |
| **Tailscale built in** | Sign in inside the app and play away from home. It only affects FluxArc. |
| **Go Live** `next build` | Send the game, camera and mic to several platforms at once. |
| **Moonlight hosts** `next build` | Add Sunshine and GameStream PCs next to Punktfunk ones. Early support. |
| **Your background** `next build` | Any picture: fill, fit or stretch. Small ones are enlarged with MetalFX. |
| **Steadier on bad Wi-Fi** | One lost packet no longer drops the Tailscale path, and reconnecting keeps your game open. |

## Install

1. Install the normal [Punktfunk](https://github.com/punktfunk/punktfunk) host on your PC.
2. Download `FluxArc.zip` from [Releases](https://github.com/suservu123/FluxArc/releases/latest), unzip and open it.
3. macOS blocks it because it is not notarised by Apple. Go to **System Settings → Privacy & Security → Open Anyway**.

Later versions install from **Settings → About → Check for Updates**.

<details>
<summary>Build it yourself (Xcode, Rust, Go)</summary>

```bash
git clone https://github.com/suservu123/FluxArc && cd FluxArc
clients/apple/tailscale/build.sh
MAC_TARGETS=aarch64-apple-darwin scripts/build-xcframework.sh
open clients/apple/Punktfunk.xcodeproj
```

</details>

## Good to know

- Early software, tried on one Mac. Not affiliated with or supported by the Punktfunk project: report FluxArc problems here.
- Same licences as Punktfunk ([MIT](../LICENSE-MIT) or [Apache-2.0](../LICENSE-APACHE)). Also uses [libtailscale](https://github.com/tailscale/libtailscale) (BSD-3-Clause) and [Sparkle](https://github.com/sparkle-project/Sparkle) (MIT).
- FSR 4 Lite runs on [fsr4-native-macos](https://github.com/UzenUPoZiTiV4ik/fsr4-native-macos) with model data from AMD's FidelityFX SDK (MIT). Not affiliated with or endorsed by AMD.
- 3D models shown, all [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and split into moving parts: [DualSense](https://sketchfab.com/3d-models/playstation-5-dualsense-878c1f882808477ab81c2fe86d5a3936) by AHarmlessPotato, [Xbox Controller](https://sketchfab.com/3d-models/32d17951703b4e05abed11a1c65f5909) by umkhero, [Steam Controller 2025](https://sketchfab.com/3d-models/fe10b1da83e54dae953f15d898ad6197) by Ranguel.
- Controller names and designs are trademarks of Sony, Microsoft, Nintendo, Valve and 8BitDo.

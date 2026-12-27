<div align="center">

<img src="fluxarc/icon.png" width="112" alt="FluxArc icon">

# FluxArc

**Play your PC games on a Mac. Built for the couch, a controller and Liquid Glass.**

**English** · [Tiếng Việt](README.vi.md)

[**Download**](https://github.com/suservu123/FluxArc/releases/latest) · Apple silicon · macOS 14+ · unofficial fork of [Punktfunk](https://github.com/punktfunk/punktfunk)

https://github.com/user-attachments/assets/52fba164-afb1-4a71-9a66-336e36fbfefe

</div>

> [!NOTE]
> Pictures and video show the **next build**, with sample hosts and games.
> Features marked `next build` are in that build and not in the download yet.

## Every controller, tested before you play `next build`

<img src="fluxarc/controllers.webp" width="900" alt="DualSense Edge, Xbox Elite 2 and Steam Controller models turning while each rumble motor runs">

Hold **○ / B** for 2 seconds in **Settings → Controllers** and the 3D model copies your pad: buttons, sticks, triggers and every motor.

## DualSense and DualSense Edge

<img src="fluxarc/dualsense.webp" width="900" alt="DualSense Edge model showing HD rumble, adaptive triggers, speaker, touchpad and gyro">

**HD rumble, adaptive triggers, the speaker, the touchpad and gyro all work on macOS, over a USB cable or Bluetooth.**

## Your games, one click away

<img src="fluxarc/library.png" width="900" alt="Library with a running game and the game menu open">

Covers from Steam, Heroic, GOG and emulators in one library. Pick up a running game, or give one game its own resolution, codec and bitrate.

## Use it all from the couch `next build`

<img src="fluxarc/keyboard.png" width="900" alt="On-screen keyboard opened from a controller">

Move through every screen with the controller. Need to type? A keyboard appears for controllers only, never when you use a real one.

## Sharper picture, less to send

<img src="fluxarc/display.png" width="900" alt="Display settings with resolution, refresh rate, upscaling and low latency mode">

The PC sends a smaller picture and your Mac enlarges it for Retina with **MetalFX**, Apple's own upscaler. It works in SDR and HDR, follows your stream's frame rate, and has a sharpness slider.

Prefer more detail? Choose **Anime4K** `next build`. It came out closer to the original in our test and uses more of the GPU.

Turn on **Upscaling** in Settings → Display.

https://github.com/user-attachments/assets/cc5aa90d-0061-4c49-8f0b-32e6370c848b

From **1080p to 4K**: low resolution, MetalFX, Anime4K, then the original. Each pause moves in 6 to 12 times closer.

**Wire mesh, 12 times closer: MetalFX or Anime4K**

The two look alike at normal size. Up close, the wires are smoother with Anime4K and more jagged with MetalFX.

<a href="https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98"><img src="fluxarc/detail.webp" width="900" alt="Wire mesh enlarged 12 times, with a divider between MetalFX and Anime4K"></a>

[Drag the divider yourself](https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98): open the page, then choose **Swipe** under the picture.

A 4K recording was reduced to 1920×1080, then enlarged to 3840×2160 with the same MetalFX and Anime4K code FluxArc uses. In three frames, Anime4K was 1.3 to 1.8 dB closer to the original. It comes from a recorded video, not from a live stream.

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
- Music: made for this page.
- Game footage and its sound: [Back 4 Blood - Game Awards Gameplay Demo](https://commons.wikimedia.org/wiki/File:Back_4_Blood_-_Game_Awards_Gameplay_Demo.webm) by the Back 4 Blood channel, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Shortened, reduced, upscaled, with a divider and labels added. Back 4 Blood belongs to its owners, who are not connected with FluxArc.
- 3D models shown, all [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and split into moving parts: [DualSense](https://sketchfab.com/3d-models/playstation-5-dualsense-878c1f882808477ab81c2fe86d5a3936) by AHarmlessPotato, [Xbox Controller](https://sketchfab.com/3d-models/32d17951703b4e05abed11a1c65f5909) by umkhero, [Steam Controller 2025](https://sketchfab.com/3d-models/fe10b1da83e54dae953f15d898ad6197) by Ranguel.
- Controller names and designs are trademarks of Sony, Microsoft, Nintendo, Valve and 8BitDo.

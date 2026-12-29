<div align="center">

<img src="fluxarc/icon.png" width="112" alt="FluxArc icon">

# FluxArc

**Play your PC games on a Mac. Built for the couch, a controller and Liquid Glass.**

**English** · [Tiếng Việt](README.vi.md)

[**Download**](https://github.com/suservu123/FluxArc/releases/latest) · Apple silicon · macOS 14+ · unofficial fork of [Punktfunk](https://github.com/punktfunk/punktfunk)

https://github.com/user-attachments/assets/8479ea58-7fef-4015-b240-f20b2edf5220

</div>

> [!NOTE]
> Pictures and video use sample hosts and games.

## Every controller, tested before you play

<img src="fluxarc/controllers.webp" width="900" alt="DualSense Edge, Xbox Elite 2 and Steam Controller models turning while each rumble motor runs">

Hold **○ / B** for 2 seconds in **Settings → Controllers** and the 3D model copies your pad: buttons, sticks, triggers and every motor.

## DualSense and DualSense Edge

<img src="fluxarc/dualsense.webp" width="900" alt="DualSense Edge model showing HD rumble, adaptive triggers, speaker, touchpad and gyro">

**HD rumble, adaptive triggers, the speaker, the touchpad and gyro all work on macOS, over a USB cable or Bluetooth.**

## Your games, one click away

<img src="fluxarc/library.png" width="900" alt="Library with a running game and the game menu open">

Covers from Steam, Heroic, GOG and emulators in one library. Pick up a running game, or give one game its own resolution, codec and bitrate.

## Use it all from the couch

<img src="fluxarc/keyboard.png" width="900" alt="On-screen keyboard opened from a controller">

Move through every screen with the controller. Need to type? A keyboard appears for controllers only, never when you use a real one.

## Sharper picture, less to send

<img src="fluxarc/display.png" width="900" alt="Display settings with resolution, refresh rate, upscaling and low latency mode">

The PC sends a smaller picture and your Mac enlarges it for Retina with **MetalFX**, Apple's own upscaler. It works in SDR and HDR, follows your stream's frame rate, and has a sharpness slider.

Prefer more detail? Choose **Anime4K**. It came out closer to the original in our test and uses more of the GPU.

Turn on **Upscaling** in Settings → Display.

https://github.com/user-attachments/assets/cc5aa90d-0061-4c49-8f0b-32e6370c848b

From **1080p to 4K**: low resolution, MetalFX, Anime4K, then the original. Each pause moves in 6 to 12 times closer.

**Wire mesh, 12 times closer: MetalFX or Anime4K**

The two look alike at normal size. Up close, the wires are smoother with Anime4K and more jagged with MetalFX.

<a href="https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98"><img src="fluxarc/detail.webp" width="900" alt="Wire mesh enlarged 12 times, with a divider between MetalFX and Anime4K"></a>

[Drag the divider yourself](https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98): open the page, then choose **Swipe** under the picture.

A 4K recording was reduced to 1920×1080, then enlarged to 3840×2160 with the same MetalFX and Anime4K code FluxArc uses. In three frames, Anime4K was 1.3 to 1.8 dB closer to the original. It comes from a recorded video, not from a live stream.

You also choose the resolution, codec and any refresh rate you type.

## FluxArc Filter, an experiment

https://github.com/user-attachments/assets/c8d818db-c448-42d8-8096-98b30d0e1b40

Six games with their own sound. Each close view pauses, switches off and on twice, then the divider moves across it.

AI redraws skin, hair and cloth on your Mac while you play. Turn on **FluxArc Filter (Experiment)** in Settings → Display. **Auto** picks the mode for your stream:

| Stream | Mode | Added delay at 60 fps |
|---|---|---|
| Above 1440p, up to 4K | Performance | about 3.5 ms |
| Above 1080p, up to 1440p | Balanced | about 1.3 ms |
| 1080p and below | Quality | about 0.8 ms |

The stream overlay shows the delay it adds and how often the AI draws.

- **You see it most on close faces.** We chose shots where it shows well. In wide scenes the change is small, and it can be wrong: the AI invents detail the game did not draw.
- **The AI does not draw every frame.** On an M1 Pro it draws 7 to 16 times a second, and that detail follows the motion in between.
- **You need the AI model yourself.** It is 518 MB, comes from NVIDIA and is not included. Settings links to a guide.
- **Not in the download yet.** For now it is only in the source here.

The video and the delays come from recorded video on one M1 Pro, not from a live stream. The video uses Quality at 120% strength.

## See where the time goes

<img src="fluxarc/overlay.png" width="900" alt="Stream overlay in several sizes, with frame time, on-screen latency and input latency split into parts">

The overlay splits **frame time**, **on-screen latency** and **input latency** into their parts, so you can tell the PC, the network and the Mac apart. Numbers shown are samples.

## A look for every season

<img src="fluxarc/holidays.webp" width="900" alt="Animated holiday themes: Tết, Songkran, Hùng Kings, Diwali, Day of the Dead, Thanksgiving and Mid-Autumn">

Pick a plain theme, or let FluxArc change into an animated one when a holiday comes: Tết with a lunar countdown, New Year, Halloween, Christmas and more. You can turn it off in Settings.

## Everything else

| | |
|---|---|
| **Your PCs at a glance** | Online or asleep, LAN or Tailscale, link speed. Wake, sleep and shut down from the card. |
| **Tailscale built in** | Sign in inside the app and play away from home. It only affects FluxArc. |
| **Go Live** | Send the game, camera and mic to several platforms at once. |
| **Moonlight hosts** | Add Sunshine and GameStream PCs next to Punktfunk ones. Automatic bitrate adapts on hosts that allow it. Early support. |
| **Steadier Auto bitrate** | Holds its rate through quiet scenes and short network pauses, and measures the link again when it loses the figure. |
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
scripts/build-moonlight.sh   # needs cmake and openssl@3 from Homebrew
MAC_TARGETS=aarch64-apple-darwin scripts/build-xcframework.sh
open clients/apple/Punktfunk.xcodeproj
```

</details>

## Good to know

- Early software, tried on one Mac. Not affiliated with or supported by the Punktfunk project: report FluxArc problems here.
- Same licences as Punktfunk ([MIT](../LICENSE-MIT) or [Apache-2.0](../LICENSE-APACHE)). Also uses [libtailscale](https://github.com/tailscale/libtailscale) (BSD-3-Clause), [moonlight-common-c](https://github.com/moonlight-stream/moonlight-common-c) (GPL-3.0, so the app as a whole is distributed under GPL-3.0) and [Sparkle](https://github.com/sparkle-project/Sparkle) (MIT).
- Music: made for this page.
- Game footage and its sound: [Back 4 Blood - Game Awards Gameplay Demo](https://commons.wikimedia.org/wiki/File:Back_4_Blood_-_Game_Awards_Gameplay_Demo.webm) by the Back 4 Blood channel, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Shortened, reduced, upscaled, with a divider and labels added. Back 4 Blood belongs to its owners, who are not connected with FluxArc.
- Other games in the FluxArc Filter video and the tour, picture and sound: [Heavy Rain - PC Launch Trailer](https://commons.wikimedia.org/wiki/File:Heavy_Rain_-_PC_Launch_Trailer_%28FR%29.webm) by Quantic Dream, [Detroit: Become Human - PC Release Date Trailer](https://commons.wikimedia.org/wiki/File:Detroit_Become_Human_-_PC_Release_Date_Trailer_-_Quantic_Dream.webm) by Quantic Dream, [Resident Evil 4 - Story Trailer](https://commons.wikimedia.org/wiki/File:Resident_Evil_4_-_Story_Trailer_-_PS5,_PS4,_Xbox_SX-S,_PC_%28Steam%29.webm) by Capcom France, [Hogwarts Legacy - Official 4K Reveal Trailer](https://commons.wikimedia.org/wiki/File:Hogwarts_Legacy_%E2%80%93_Official_4K_Reveal_Trailer.webm) by Hogwarts Legacy, [MK11 Official Spawn Gameplay Trailer](https://commons.wikimedia.org/wiki/File:MK11_Official_Spawn_Gameplay_Trailer.webm) by Mortal Kombat, all [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Shortened, cropped, enlarged, run through FluxArc Filter, with a divider and labels added. The sound goes on while the picture is paused. These games belong to their owners, who do not endorse FluxArc.
- The FluxArc Filter engine is [MLX-DLSS](https://github.com/iamwavecut/MLX-DLSS) (Apache-2.0). NVIDIA and DLSS are trademarks of NVIDIA, which is not involved in FluxArc.
- 3D models shown, all [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and split into moving parts: [DualSense](https://sketchfab.com/3d-models/playstation-5-dualsense-878c1f882808477ab81c2fe86d5a3936) by AHarmlessPotato, [Xbox Controller](https://sketchfab.com/3d-models/32d17951703b4e05abed11a1c65f5909) by umkhero, [Steam Controller 2025](https://sketchfab.com/3d-models/fe10b1da83e54dae953f15d898ad6197) by Ranguel.
- Controller names and designs are trademarks of Sony, Microsoft, Nintendo, Valve and 8BitDo.

<div align="center">

<img src="fluxarc/icon.png" width="72" alt="">

# FluxArc

**Play your PC games on your Mac.**  
Your PC runs the game. Your Mac handles the picture, sound and controls.

**English** · [Tiếng Việt](README.vi.md)

<a href="https://github.com/suservu123/FluxArc/releases/latest/download/FluxArc.zip"><img src="fluxarc/download.svg" width="224" alt="Download for Mac · FluxArc.zip"></a>

**Apple silicon · macOS 14+** · ZIP 75 MB · [Release notes](https://github.com/suservu123/FluxArc/releases/latest)

[Start in 3 steps](#start-in-3-steps) · [Watch the tour](#watch-the-tour) · [All releases](https://github.com/suservu123/FluxArc/releases)

<sub>Unofficial Punktfunk fork. Not notarized by Apple. See the first-launch instructions below.</sub>

</div>

<a href="fluxarc/library.png"><picture><source media="(max-width: 600px)" srcset="fluxarc/hero-phone.jpg"><img src="fluxarc/hero.jpg" width="900" alt="FluxArc library: six PCs along the top, one running game and a row of game covers with a menu open"></picture></a>

Covers from Steam, Heroic, GOG and emulators in one place. Pick up a running game, or give one game its own resolution, codec and bitrate.

[Connection](#connection) · [Controllers](#controllers) · [Picture](#picture) · [FluxArc Filter](#fluxarc-filter) · [Build it yourself](#build-it-yourself)

## Start in 3 steps

1. **Get the PC ready.**
   - *Already have Sunshine, Apollo or another GameStream host?* Keep it. Support is early and not yet tested with a real PC.
   - *Starting fresh?* Install the [Punktfunk host](https://docs.punktfunk.unom.io/docs/quickstart). It is what FluxArc is tested with.
2. **Open FluxArc on the Mac.** Unzip [FluxArc.zip](https://github.com/suservu123/FluxArc/releases/latest/download/FluxArc.zip), move FluxArc to Applications and open it. macOS blocks it the first time: go to **System Settings → Privacy & Security → Open Anyway**.
3. **Add the PC and pair.** Punktfunk PCs on your network show up by themselves. For Sunshine, click **+**, set **Host type** to **Moonlight (Sunshine, Apollo)**, enter the address, then type the PIN from FluxArc into Sunshine's web page.

**Away from home:** sign in to Tailscale inside FluxArc to reach a Punktfunk PC. Sunshine PCs need the separate Tailscale app on the Mac.

Later versions install from **Settings → About → Check for Updates**.

## Watch the tour

https://github.com/user-attachments/assets/0418588c-263b-4198-bb81-63a0b9b7c2c7

A 70-second video, with sound.

> [!NOTE]
> Pictures and videos use sample PCs and games.

## Connection

| Feature | How it works |
|---|---|
| **Your PCs at a glance** | Online or asleep, LAN or Tailscale, link speed. Wake, sleep and shut down from the card. |
| **Tailscale built in** | Sign in inside the app and play away from home. It only affects FluxArc. |
| **Steadier Auto bitrate** | Holds its rate through quiet scenes and short network pauses, and measures the link again when it loses the figure. |
| **Steadier on bad Wi-Fi** | One lost packet no longer drops the Tailscale path, and reconnecting to a Punktfunk PC keeps your game open. |
| **AirDrop pause** | AirDrop shares the Wi-Fi radio and can make a stream stutter. FluxArc can pause it while you play and bring it back after. macOS asks for your permission once. |
| **Sunshine and GameStream PCs** | Sit next to Punktfunk ones. Automatic bitrate adapts on hosts that allow it. Early support. |

The stream overlay splits **frame time**, **on-screen latency** and **input latency** into their parts, so you can tell the PC, the network and the Mac apart. Numbers shown are samples.

<a href="fluxarc/overlay.png"><img src="fluxarc/overlay.jpg" width="420" alt="Stream overlay with frame time, on-screen latency and input latency split into parts"></a>

## Controllers

**Test yours before you play.** Hold **○ / B** for 2 seconds in **Settings → Controllers** and the 3D model copies your pad: buttons, sticks, triggers and every motor.

<a href="fluxarc/controllers.webp"><img src="fluxarc/controllers.jpg" width="900" alt="DualSense Edge, Xbox Elite 2 and Steam Controller models with their rumble motors running"></a>

[Play the animation (9.5 MB)](fluxarc/controllers.webp)

**DualSense and DualSense Edge:** HD rumble, adaptive triggers, the speaker, the touchpad and gyro all work on macOS, over a USB cable or Bluetooth.

<a href="fluxarc/dualsense.webp"><img src="fluxarc/dualsense.jpg" width="900" alt="DualSense Edge model with HD rumble running through the right grip"></a>

[Play the animation (15.2 MB)](fluxarc/dualsense.webp)

<details>
<summary><b>Type with a controller</b></summary>

Move through every screen with the controller. Need to type? This keyboard appears for controllers only, never when you use a real one.

<a href="fluxarc/keyboard.png"><img src="fluxarc/keyboard.jpg" width="543" alt="On-screen keyboard opened from a controller, with the letter E selected"></a>

</details>

## Picture

<a href="fluxarc/display.png"><img src="fluxarc/display.jpg" width="556" alt="Display settings: the stream preview, then resolution, refresh rate and upscaling"></a>

The PC sends a smaller picture and your Mac enlarges it for Retina with **MetalFX**, Apple's own upscaler. It works in SDR and HDR, follows your stream's frame rate, and has a sharpness slider.

Prefer more detail? Choose **Anime4K**. It came out closer to the original in our test and uses more of the GPU.

Turn on **Upscaling** in Settings → Display. **Stream preview** at the top shows what the PC will send and what your Mac will show.

<details>
<summary><b>Compare MetalFX and Anime4K at 4K</b></summary>

https://github.com/user-attachments/assets/cc5aa90d-0061-4c49-8f0b-32e6370c848b

From **1080p to 4K**: low resolution, MetalFX, Anime4K, then the original. Each pause moves in 6 to 12 times closer.

**Wire mesh, 12 times closer: MetalFX or Anime4K**

The two look alike at normal size. Up close, the wires are smoother with Anime4K and more jagged with MetalFX.

<a href="https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98"><img src="fluxarc/detail.jpg" width="900" alt="Wire mesh enlarged 12 times, with a divider between MetalFX and Anime4K"></a>

[Drag the divider yourself](https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98): open the page, then choose **Swipe** under the picture.

A 4K recording was reduced to 1920×1080, then enlarged to 3840×2160 with the same MetalFX and Anime4K code FluxArc uses. In three frames, Anime4K was 1.3 to 1.8 dB closer to the original. It comes from a recorded video, not from a live stream.

You also choose the resolution, codec and any refresh rate you type.

</details>

## FluxArc Filter

**Experimental** · **In the download, but the AI model is not.** You supply that file yourself. Settings lists the versions that work.

https://github.com/user-attachments/assets/dd5bb600-0005-4e96-87e2-51af7f6557cd

Six games with their own sound. Each close view pauses with the game sound, switches off and on twice, then the divider moves across it.

<details>
<summary><b>AI modes, test conditions and limitations</b></summary>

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

The video and the delays come from recorded video on one M1 Pro, not from a live stream. The video uses Quality at 120% strength.

</details>

## Themes and live streaming

Pick a plain theme, or let FluxArc change into an animated one when a holiday comes: Tết with a lunar countdown, New Year, Halloween, Christmas and more. You can turn it off in Settings.

<a href="fluxarc/holidays.webp"><img src="fluxarc/holidays.jpg" width="900" alt="Holiday themes: Tết, Songkran, Hùng Kings, Diwali, Day of the Dead, Thanksgiving and Mid-Autumn"></a>

[Play the animation (2.7 MB)](fluxarc/holidays.webp)

**Go Live** sends the game, camera and mic to several platforms at once.

## Build it yourself

### Where the code is

| Looking for | Open |
| --- | --- |
| Design: file tree, what each part does, how to fix a fault | [DESIGN_SYSTEM.md](../clients/apple/DESIGN_SYSTEM.md) |
| The app's screens | [PunktfunkClient](../clients/apple/Sources/PunktfunkClient) |
| Video, sound, controllers, connection | [PunktfunkKit](../clients/apple/Sources/PunktfunkKit) |
| What FluxArc adds | [PunktfunkKit/FluxArc](../clients/apple/Sources/PunktfunkKit/FluxArc), [PunktfunkClient/FluxArc](../clients/apple/Sources/PunktfunkClient/FluxArc) |
| Network protocol and codecs (Rust) | [crates](../crates) |
| Tests | [Tests](../clients/apple/Tests) |


### How to build

Needs Xcode, Rust and Go.

```bash
git clone https://github.com/suservu123/FluxArc && cd FluxArc
clients/apple/tailscale/build.sh
scripts/build-moonlight.sh   # needs cmake and openssl@3 from Homebrew
MAC_TARGETS=aarch64-apple-darwin scripts/build-xcframework.sh
open clients/apple/Punktfunk.xcodeproj
```

## Good to know

- Early software, tried on one Mac. Not affiliated with or supported by the Punktfunk project: report FluxArc problems here.
- Same licences as Punktfunk ([MIT](../LICENSE-MIT) or [Apache-2.0](../LICENSE-APACHE)). Also uses [libtailscale](https://github.com/tailscale/libtailscale) (BSD-3-Clause), [moonlight-common-c](https://github.com/moonlight-stream/moonlight-common-c) (GPL-3.0, so the app as a whole is distributed under GPL-3.0) and [Sparkle](https://github.com/sparkle-project/Sparkle) (MIT).
- Music: made for this page.
- Game footage and its sound: [Back 4 Blood - Game Awards Gameplay Demo](https://commons.wikimedia.org/wiki/File:Back_4_Blood_-_Game_Awards_Gameplay_Demo.webm) by the Back 4 Blood channel, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Shortened, reduced, upscaled, with a divider and labels added. Back 4 Blood belongs to its owners, who are not connected with FluxArc.
- Other games in the FluxArc Filter video and the tour, picture and sound: [Heavy Rain - PC Launch Trailer](https://commons.wikimedia.org/wiki/File:Heavy_Rain_-_PC_Launch_Trailer_%28FR%29.webm) by Quantic Dream, [Detroit: Become Human - PC Release Date Trailer](https://commons.wikimedia.org/wiki/File:Detroit_Become_Human_-_PC_Release_Date_Trailer_-_Quantic_Dream.webm) by Quantic Dream, [Resident Evil 4 - Story Trailer](https://commons.wikimedia.org/wiki/File:Resident_Evil_4_-_Story_Trailer_-_PS5,_PS4,_Xbox_SX-S,_PC_%28Steam%29.webm) by Capcom France, [Hogwarts Legacy - Official 4K Reveal Trailer](https://commons.wikimedia.org/wiki/File:Hogwarts_Legacy_%E2%80%93_Official_4K_Reveal_Trailer.webm) by Hogwarts Legacy, [MK11 Official Spawn Gameplay Trailer](https://commons.wikimedia.org/wiki/File:MK11_Official_Spawn_Gameplay_Trailer.webm) by Mortal Kombat, all [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Shortened, cropped, enlarged, run through FluxArc Filter, with a divider and labels added. Quiet music added. These games belong to their owners, who do not endorse FluxArc.
- The FluxArc Filter engine is [MLX-DLSS](https://github.com/iamwavecut/MLX-DLSS) (Apache-2.0). NVIDIA and DLSS are trademarks of NVIDIA, which is not involved in FluxArc.
- 3D models shown, all [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and split into moving parts: [DualSense](https://sketchfab.com/3d-models/playstation-5-dualsense-878c1f882808477ab81c2fe86d5a3936) by AHarmlessPotato, [Xbox Controller](https://sketchfab.com/3d-models/32d17951703b4e05abed11a1c65f5909) by umkhero, [Steam Controller 2025](https://sketchfab.com/3d-models/fe10b1da83e54dae953f15d898ad6197) by Ranguel.
- Logos in the tour belong to their projects: [Punktfunk](https://github.com/punktfunk/punktfunk), [Sunshine](https://github.com/SunshineStream/Sunshine), [Apollo](https://github.com/ClassicOldSong/Apollo), [Foundation Sunshine](https://github.com/AlkaidLab/foundation-sunshine), [Wolf](https://github.com/games-on-whales/wolf), [Moonshine](https://github.com/hgaiser/moonshine), [Moonlight](https://github.com/moonlight-stream/moonlight-qt), [Moonlight V+](https://github.com/qiin2333/moonlight-vplus), [Tailscale](https://tailscale.com). FluxArc is not affiliated with them.
- Controller names and designs are trademarks of Sony, Microsoft, Nintendo, Valve and 8BitDo.

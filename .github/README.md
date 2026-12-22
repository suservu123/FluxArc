<div align="center">

<img src="fluxarc/icon.png" width="128" alt="FluxArc icon">

# FluxArc

**Punktfunk, but better on a Mac.**

An unofficial fork of [Punktfunk](https://github.com/punktfunk/punktfunk) that changes the Mac client.
Your PC still runs the normal Punktfunk host.

[**Download**](https://github.com/suservu123/punktfunk/releases/latest) · Apple silicon · macOS 14+

<img src="fluxarc/hosts.png" width="818" alt="FluxArc main window with one host card">

</div>

## What you get

| | |
|---|---|
| **Tailscale built in** | Sign in inside the app and play away from home. No separate Tailscale app; it only affects FluxArc. |
| **MetalFX upscaling** | The PC sends a smaller picture, the Mac sharpens it for Retina. Less to send, less to decode. |
| **One-click controls** | Wi-Fi signal, codec and MetalFX in the toolbar. Wake, sleep, restart and shut down on the host card. |
| **Route and speed on the card** | See whether a host is on your LAN or Tailscale (direct or relayed) and how fast that link is. |
| **Cleaner look** | Liquid Glass, smoother animations, simpler Settings, your own artwork. |
| **Better gamepad test** | DualSense layout and adaptive triggers, rumble, more than one pad. |

<div align="center">
<img src="fluxarc/toolbar.png" width="660" alt="Toolbar and host card">
&nbsp;
<img src="fluxarc/about.png" width="330" alt="About page with the update button">
</div>

## Fewer drops, less stutter

Punktfunk already does the heavy lifting: its own low-latency protocol, error correction for lost
packets and automatic bitrate. FluxArc adds these on top:

**Against disconnects**
- **The Tailscale path survives hiccups.** The app carries the stream into Tailscale through a small
  local relay. One failed packet no longer closes it; that packet is dropped and the stream goes on.
- **Recovery requests are retried.** If the picture is frozen waiting for a fresh frame and the
  request seems lost, the app asks again.
- **Reconnect keeps your game.** After a drop it asks for the same resolution as before, so a
  gamescope host can hand back the running session instead of starting a new one.

**Against stutter**
- **With Automatic bitrate, it climbs in smaller steps,** and stops climbing for a moment when jitter, loss or queueing
  rises. Cutting the bitrate on real trouble still works as usual.
- **Quiet while you play.** Host scanning pauses, and macOS is told the app is latency-critical.
- **Home stays direct.** A host added by its LAN address is reached over your own network, not
  through Tailscale.

**Against latency**
- **Competitive Mode** is one switch for the low-latency settings (frame pacing, VRR, V-Sync).
- **Upscaling helps.** In our own sessions at 120 fps, MetalFX gave about 26–28 ms end to end against
  about 35 ms at full resolution. One Mac, one PC, one network: yours will differ.

No app can fix a bad network. On weak Wi-Fi, lower the resolution (MetalFX on) or the refresh rate.

## Tiếng Việt

Bản fork không chính thức của Punktfunk, chỉ sửa **app Mac**. Máy PC vẫn cài Punktfunk bình thường.

**Có gì:** Tailscale nằm sẵn trong app, phóng hình MetalFX cho nét trên Retina, đổi codec / MetalFX /
tắt mở máy host chỉ một cú bấm, thấy host đang đi đường LAN hay Tailscale và tốc độ bao nhiêu.

**Đỡ rớt mạng, đỡ giật:**
- Đường Tailscale trong app không còn tự đóng khi lỗi một gói.
- Hình đứng vì yêu cầu khung mới bị mất thì app gửi lại.
- Rớt rồi kết nối lại thì xin đúng độ phân giải cũ, để máy host giữ được game đang chơi.
- Bitrate tăng từng bước nhỏ, mạng chập chờn thì tạm ngừng tăng.
- Đang chơi thì app ngừng dò tìm host.
- Ở nhà, thêm host bằng địa chỉ LAN thì đi thẳng trong mạng nhà.

Mạng yếu quá thì app nào cũng chịu: bật MetalFX và hạ độ phân giải hoặc tần số quét.

## Install

1. Download `FluxArc.zip` from [Releases](https://github.com/suservu123/punktfunk/releases/latest) and unzip it.
2. Open it once. macOS blocks it because it is not notarised by Apple.
3. Go to **System Settings → Privacy & Security** and choose **Open Anyway**.

Later versions install from **Settings → About → Check for Updates**.

<details>
<summary>Build it yourself (Xcode, Rust, Go)</summary>

```bash
git clone https://github.com/suservu123/punktfunk && cd punktfunk
clients/apple/tailscale/build.sh
MAC_TARGETS=aarch64-apple-darwin scripts/build-xcframework.sh
open clients/apple/Punktfunk.xcodeproj
```

</details>

## Good to know

- Early software, tried on one Mac.
- Not affiliated with or supported by the Punktfunk project. Report FluxArc problems here.
- Same licences as Punktfunk ([MIT](../LICENSE-MIT) or [Apache-2.0](../LICENSE-APACHE)). The
  Tailscale bridge builds on [libtailscale](https://github.com/tailscale/libtailscale) (BSD-3-Clause);
  updates use [Sparkle](https://github.com/sparkle-project/Sparkle) (MIT).

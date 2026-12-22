# FluxArc — Punktfunk, but better on a Mac

An unofficial fork of [Punktfunk](https://github.com/punktfunk/punktfunk), the low-latency desktop
and game streaming app. This fork only changes the **Mac client** (Apple silicon, macOS). The host
is the normal Punktfunk host.

## What's different

- **Tailscale built in** – sign in inside the app, no separate Tailscale app. It only affects FluxArc.
- **MetalFX upscaling** – stream a smaller picture, show it sharp on Retina. One switch, with a sharpness slider.
- **One-click controls** – Wi-Fi signal, codec and MetalFX in the toolbar; wake, sleep, restart, shut down on the host card.
- **Cleaner look** – Liquid Glass, smoother animations, simpler Settings.
- **Gamepads** – a test screen for buttons, sticks, rumble and DualSense triggers.
- **Your own art** – window background, host card and game covers.
- **Reconnect** asks for the same resolution as before, so the host can keep your session.

## Tiếng Việt

Bản fork không chính thức của Punktfunk, chỉ sửa **app Mac**: có sẵn Tailscale, phóng hình bằng
MetalFX cho nét trên Retina, bấm một phát đổi codec / bật MetalFX / tắt mở máy host, giao diện đẹp
hơn, có màn hình thử tay cầm. Máy host vẫn cài Punktfunk bình thường.

## Get it

Early builds are on the [Releases page](https://github.com/suservu123/punktfunk/releases) (Apple silicon, macOS 14+). To build it yourself you need Xcode, Rust and Go:

```bash
git clone https://github.com/suservu123/punktfunk && cd punktfunk
clients/apple/tailscale/build.sh
MAC_TARGETS=aarch64-apple-darwin scripts/build-xcframework.sh
open clients/apple/Punktfunk.xcodeproj
```

## Good to know

- Not affiliated with or supported by the Punktfunk project. Report FluxArc problems here.
- Same licences as Punktfunk ([MIT](../LICENSE-MIT) or [Apache-2.0](../LICENSE-APACHE)). The
  Tailscale bridge builds on [libtailscale](https://github.com/tailscale/libtailscale) (BSD-3-Clause);
  updates use [Sparkle](https://github.com/sparkle-project/Sparkle) (MIT).

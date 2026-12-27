<div align="center">

<img src="fluxarc/icon.png" width="112" alt="Biểu tượng FluxArc">

# FluxArc

**Chơi game PC ngay trên Mac. Làm cho ghế sofa, tay cầm và Liquid Glass.**

[English](README.md) · **Tiếng Việt**

[**Tải về**](https://github.com/suservu123/FluxArc/releases/latest) · Apple silicon · macOS 14+ · bản fork không chính thức của [Punktfunk](https://github.com/punktfunk/punktfunk)

<img src="fluxarc/tour.webp" width="900" alt="Giới thiệu FluxArc: máy, thư viện, cài đặt và phần test tay cầm">

[Tải video chất lượng đầy đủ](https://github.com/suservu123/FluxArc/raw/fluxarc/.github/fluxarc/tour.mp4)

</div>

> [!NOTE]
> Ảnh và video là của **bản sắp tới**, dùng tên máy và game mẫu.
> Tính năng có dấu `bản sắp tới` nằm trong bản đó, bản đang cho tải chưa có.

## Test mọi tay cầm trước khi chơi `bản sắp tới`

<img src="fluxarc/controllers.webp" width="900" alt="Model 3D DualSense Edge, Xbox Elite 2 và Steam Controller đang rung">

Vào **Settings → Controllers**, giữ **○ / B** 2 giây. Model 3D sẽ làm theo tay cầm của bạn: nút, cần, cò và từng motor rung.

## DualSense và DualSense Edge

<img src="fluxarc/dualsense-1.vi.webp" width="900" alt="Model DualSense Edge minh họa HD Rumble, cò thích ứng và loa">

<img src="fluxarc/dualsense-2.vi.webp" width="900" alt="Model DualSense Edge minh họa touchpad, gyro, USB và Bluetooth">

**HD Rumble, cò thích ứng, loa, touchpad và gyro đều chạy trên macOS, qua cáp USB hoặc Bluetooth.**

[Xem bản nét nhất](https://github.com/suservu123/FluxArc/raw/fluxarc/.github/fluxarc/dualsense.vi.mp4)

## Vào game chỉ một cú bấm

<img src="fluxarc/library.png" width="900" alt="Thư viện có game đang chạy và menu của game">

Game từ Steam, Heroic, GOG và giả lập nằm chung một thư viện. Chơi tiếp game đang mở, hoặc đặt riêng độ phân giải, codec và bitrate cho từng game.

## Ngồi sofa vẫn làm được hết `bản sắp tới`

<img src="fluxarc/keyboard.png" width="900" alt="Bàn phím ảo mở từ tay cầm">

Đi qua mọi màn hình bằng tay cầm. Cần gõ chữ thì bàn phím ảo tự hiện, còn dùng bàn phím thật thì không.

## Hình nét hơn, truyền ít hơn

<img src="fluxarc/display.png" width="900" alt="Cài đặt hiển thị: độ phân giải, tần số quét, phóng hình, độ trễ thấp">

PC gửi hình nhỏ hơn, máy Mac phóng nét lại cho màn Retina. Chọn bộ phóng hình hợp với game:

| | **MetalFX** | **FSR 4 Lite** `bản sắp tới` `thử nghiệm` |
|---|---|---|
| **Là gì** | Bộ phóng hình của Apple, dùng mặc định | Model nhẹ của AMD FSR 4, chạy trên Metal |
| **Hình** | SDR và HDR | 8-bit, 10-bit và HDR |
| **Tốc độ khung** | Theo stream | **Chỉ 60 fps**, tần số quét tự khóa ở 60 |
| **Độ nét** | Có thanh tự chỉnh | Có sẵn |
| **Tình trạng** | Dùng được ngay | **Thử nghiệm, chỉ mới test trên M1 Pro** |

Bật **Upscaling** trong Settings → Display, rồi chọn **Upscaler**.

<img src="fluxarc/upscale.vi.webp" width="900" alt="Một trận Xonotic: độ phân giải thấp, rồi MetalFX, rồi FSR 4 Lite, rồi hình gốc, vuốt lần lượt">

Độ phân giải thấp, MetalFX, FSR 4 Lite, rồi hình gốc. [Xem bản lớn hơn](https://github.com/suservu123/FluxArc/raw/fluxarc/.github/fluxarc/upscale.vi.mp4).

**Chi tiết ở xa, phóng to 4 lần: MetalFX và FSR 4 Lite**

<a href="https://github.com/suservu123/FluxArc/commit/a343bf522873a4aa097ebf01ee5eedd36683781d"><img src="fluxarc/detail.webp" width="900" alt="Nhân vật ở xa phóng to bốn lần, có vạch kéo giữa MetalFX và FSR 4 Lite"></a>

[Tự kéo thanh so sánh](https://github.com/suservu123/FluxArc/commit/a343bf522873a4aa097ebf01ee5eedd36683781d): mở trang rồi chọn **Swipe** dưới ảnh.

Trận đấu được thu nhỏ còn 640×360 rồi phóng lên 1280×720 bằng chính các bộ phóng hình trong FluxArc. Hình lấy từ video quay sẵn, không quay từ một phiên stream.

Bạn cũng chọn được độ phân giải, codec và ở bản sắp tới, tự nhập tần số quét.

## Còn gì nữa

| | |
|---|---|
| **Nhìn là biết máy nào sẵn sàng** | Đang bật hay ngủ, đi LAN hay Tailscale, tốc độ bao nhiêu. Bật, ngủ, tắt máy ngay trên thẻ. |
| **Có sẵn Tailscale** | Đăng nhập trong app để chơi khi xa nhà. Chỉ ảnh hưởng FluxArc. |
| **Phát trực tiếp** `bản sắp tới` | Gửi game, camera và mic lên nhiều nền tảng cùng lúc. |
| **Máy Moonlight** `bản sắp tới` | Thêm máy Sunshine và GameStream cạnh máy Punktfunk. Mới hỗ trợ bước đầu. |
| **Ảnh nền của bạn** `bản sắp tới` | Lấp đầy, vừa khung hoặc kéo giãn. Ảnh nhỏ được phóng nét bằng MetalFX. |
| **Đỡ rớt khi Wi-Fi yếu** | Mất một gói không làm rớt đường Tailscale, kết nối lại vẫn giữ game đang mở. |

## Cài đặt

1. Cài host [Punktfunk](https://github.com/punktfunk/punktfunk) bình thường trên PC.
2. Tải `FluxArc.zip` ở [Releases](https://github.com/suservu123/FluxArc/releases/latest), giải nén rồi mở.
3. macOS sẽ chặn vì app chưa được Apple chứng thực. Vào **System Settings → Privacy & Security → Open Anyway**.

Bản sau cập nhật ngay trong **Settings → About → Check for Updates**.

## Cần biết

- Phần mềm mới, chỉ thử trên một máy Mac. Không thuộc dự án Punktfunk: lỗi của FluxArc xin báo ở đây.
- Cùng giấy phép với Punktfunk ([MIT](../LICENSE-MIT) hoặc [Apache-2.0](../LICENSE-APACHE)). Có dùng [libtailscale](https://github.com/tailscale/libtailscale) (BSD-3-Clause) và [Sparkle](https://github.com/sparkle-project/Sparkle) (MIT).
- FSR 4 Lite chạy bằng [fsr4-native-macos](https://github.com/UzenUPoZiTiV4ik/fsr4-native-macos), dữ liệu model từ FidelityFX SDK của AMD (MIT). Không liên kết với AMD.
- Cảnh game: [Xonotic Gyro & Joysticks on Steam Deck](https://lostpod.space/videos/watch/aa818b75-f163-4555-84ab-00fee1db1a03) của supersquirrel, đăng theo giấy phép Attribution (ghi nguồn). Đã cắt, thu nhỏ, phóng lại và thêm vạch so sánh, nhãn chữ.
- Model 3D trong ảnh, đều theo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) và đã tách thành các phần chuyển động: [DualSense](https://sketchfab.com/3d-models/playstation-5-dualsense-878c1f882808477ab81c2fe86d5a3936) của AHarmlessPotato, [Xbox Controller](https://sketchfab.com/3d-models/32d17951703b4e05abed11a1c65f5909) của umkhero, [Steam Controller 2025](https://sketchfab.com/3d-models/fe10b1da83e54dae953f15d898ad6197) của Ranguel.
- Tên và kiểu dáng tay cầm là nhãn hiệu của Sony, Microsoft, Nintendo, Valve và 8BitDo.

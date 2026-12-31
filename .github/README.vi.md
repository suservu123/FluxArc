<div align="center">

<img src="fluxarc/icon.png" width="72" alt="">

# FluxArc

**Chơi game PC trên máy Mac.**  
PC chạy game. Mac nhận hình, phát âm thanh và gửi thao tác từ tay cầm.

[English](README.md) · **Tiếng Việt**

<a href="https://github.com/suservu123/FluxArc/releases/latest/download/FluxArc.zip"><img src="fluxarc/download-vi.svg" width="224" alt="Tải về cho Mac · FluxArc.zip"></a>

**Apple silicon · macOS 14+** · ZIP 75 MB · [Có gì mới](https://github.com/suservu123/FluxArc/releases/latest)

[Bắt đầu trong 3 bước](#bắt-đầu-trong-3-bước) · [Xem video](#xem-video) · [Mọi bản phát hành](https://github.com/suservu123/FluxArc/releases)

<sub>Bản fork không chính thức của Punktfunk. Apple chưa chứng thực ứng dụng. Xem hướng dẫn mở lần đầu bên dưới.</sub>

</div>

<a href="fluxarc/library.png"><picture><source media="(max-width: 600px)" srcset="fluxarc/hero-phone.jpg"><img src="fluxarc/hero.jpg" width="900" alt="Thư viện FluxArc: sáu PC ở trên, một game đang chạy và một hàng bìa game với menu đang mở"></picture></a>

Game từ Steam, Heroic, GOG và giả lập nằm chung một chỗ. Chơi tiếp game đang mở, hoặc đặt riêng độ phân giải, codec và bitrate cho từng game.

[Kết nối](#kết-nối) · [Tay cầm](#tay-cầm) · [Hình ảnh](#hình-ảnh) · [FluxArc Filter](#fluxarc-filter) · [Tự build](#tự-build)

## Bắt đầu trong 3 bước

1. **Chuẩn bị PC.**
   - *Đã có Sunshine, Apollo hoặc host GameStream khác?* Cứ giữ nguyên. Phần này mới hỗ trợ bước đầu, chưa thử với PC thật.
   - *Chưa có gì?* Cài [host Punktfunk](https://docs.punktfunk.unom.io/docs/quickstart). FluxArc được thử với host này.
2. **Mở FluxArc trên Mac.** Giải nén [FluxArc.zip](https://github.com/suservu123/FluxArc/releases/latest/download/FluxArc.zip), chuyển FluxArc vào Applications rồi mở. Lần đầu macOS sẽ chặn: vào **System Settings → Privacy & Security → Open Anyway**.
3. **Thêm PC và ghép đôi.** PC Punktfunk trong cùng mạng tự hiện ra. Với Sunshine, bấm **+**, chọn **Host type** là **Moonlight (Sunshine, Apollo)**, nhập địa chỉ, rồi gõ mã PIN của FluxArc vào trang web của Sunshine.

**Chơi khi xa nhà:** đăng nhập Tailscale ngay trong FluxArc để vào PC Punktfunk. PC Sunshine thì cần app Tailscale riêng trên Mac.

Bản sau cập nhật ngay trong **Settings → About → Check for Updates**.

## Xem video

https://github.com/user-attachments/assets/0418588c-263b-4198-bb81-63a0b9b7c2c7

Video dài 70 giây, có tiếng, chữ tiếng Anh.

<details>
<summary><b>Dịch sang tiếng Việt</b></summary>

| Trong video | Nghĩa |
|---|---|
| Your games live on a PC. You're over here. | Game nằm ở PC. Bạn thì ngồi ở đây. |
| A host sends. A client plays. FluxArc is the client | Host gửi hình, client nhận để chơi. FluxArc là client: chạy với Punktfunk, host tương thích Moonlight mới hỗ trợ bước đầu |
| At home, over your LAN | Ở nhà: hình đi thẳng từ PC sang Mac qua mạng LAN |
| Going out? | Ra ngoài? Mất mạng LAN |
| Tailscale reconnects you | Tailscale nối lại. Có sẵn trong app cho Punktfunk, host khác cần cài app Tailscale |
| Play your PC games on a Mac | Chơi game PC trên máy Mac |
| Pick a PC, pick a game, play | Chọn máy, chọn game, chơi |
| Picture from the PC, pad on the Mac | Hình từ PC, tay cầm ở Mac |
| Rumble in each grip | Rung tới từng báng: DualSense Edge, Xbox Elite 2, Steam Controller |
| Looks soft? Anime4K sharpens it | Hình bị mờ? Anime4K làm nét lại (ví dụ từ hình 640×360) |
| Still looks plain? Add FluxArc Filter | Chưa có gì đặc biệt? Bật FluxArc Filter. Đây là bản thử nghiệm, có game sẽ không thấy khác, và bạn phải tự kiếm model AI |
| How is it running? Open the overlay | Game chạy ra sao? Mở overlay: chậm do PC, do mạng hay do Mac, nhìn là biết |
| Unstable network? Simulated: frames drop and latency jumps | Mạng chập chờn? Cảnh giả lập: hình khựng, độ trễ tăng vọt |
| Back to smooth. Auto lowers the bitrate. Boost holds it until it settles | Mượt trở lại. Auto hạ bitrate, Boost giữ mức đó tới khi mạng ổn |
| Free and open source | Miễn phí, mã nguồn mở |

</details>

> [!NOTE]
> Ảnh và video dùng tên máy và game mẫu.

## Kết nối

| Tính năng | Cách hoạt động |
|---|---|
| **Nhìn là biết máy nào sẵn sàng** | Đang bật hay ngủ, đi LAN hay Tailscale, tốc độ bao nhiêu. Bật, ngủ, tắt máy ngay trên thẻ. |
| **Có sẵn Tailscale** | Đăng nhập trong app để chơi khi xa nhà. Chỉ ảnh hưởng FluxArc. |
| **Bitrate tự động ổn định hơn** | Giữ mức khi hình đứng yên hoặc mạng khựng ngắn, tự đo lại đường truyền khi mất số đo. |
| **Đỡ rớt khi Wi-Fi yếu** | Mất một gói không làm rớt đường Tailscale, kết nối lại PC Punktfunk vẫn giữ game đang mở. |
| **Tắt sóng AirDrop khi chơi** | AirDrop dùng chung sóng Wi-Fi nên có thể làm stream khựng. FluxArc tạm tắt lúc bạn chơi rồi bật lại sau đó. macOS hỏi bạn cho phép một lần. |
| **PC Sunshine và GameStream** | Nằm cạnh máy Punktfunk. Bitrate tự động tăng giảm với máy cho phép. Mới hỗ trợ bước đầu. |

Bảng thông số tách **thời gian khung hình**, **độ trễ hình** và **độ trễ điều khiển** thành từng phần, nhìn là biết chậm do PC, do mạng hay do Mac. Số trong ảnh là số mẫu.

<a href="fluxarc/overlay.png"><img src="fluxarc/overlay.jpg" width="420" alt="Bảng thông số tách thời gian khung hình, độ trễ hình và độ trễ điều khiển"></a>

## Tay cầm

**Thử tay cầm trước khi chơi.** Vào **Settings → Controllers**, giữ **○ / B** 2 giây. Model 3D sẽ làm theo tay cầm của bạn: nút, cần, cò và từng motor rung.

<a href="fluxarc/controllers.webp"><img src="fluxarc/controllers.jpg" width="900" alt="Model DualSense Edge, Xbox Elite 2 và Steam Controller đang chạy motor rung"></a>

[Xem ảnh động (9,5 MB)](fluxarc/controllers.webp)

**DualSense và DualSense Edge:** HD Rumble, cò thích ứng, loa, touchpad và gyro đều chạy trên macOS, qua cáp USB hoặc Bluetooth.

<a href="fluxarc/dualsense.vi.webp"><img src="fluxarc/dualsense.vi.jpg" width="900" alt="Model DualSense Edge đang chạy HD Rumble ở báng phải"></a>

[Xem ảnh động (15,3 MB)](fluxarc/dualsense.vi.webp)

<details>
<summary><b>Nhập chữ bằng tay cầm</b></summary>

Đi qua mọi màn hình bằng tay cầm. Cần gõ chữ thì bàn phím ảo tự hiện, còn dùng bàn phím thật thì không.

<a href="fluxarc/keyboard.png"><img src="fluxarc/keyboard.jpg" width="543" alt="Bàn phím ảo mở từ tay cầm, đang chọn chữ E"></a>

</details>

## Hình ảnh

<a href="fluxarc/display.png"><img src="fluxarc/display.jpg" width="556" alt="Cài đặt hiển thị: khung xem trước, độ phân giải, tần số quét, phóng hình"></a>

PC gửi hình nhỏ hơn, máy Mac phóng nét lại cho màn Retina bằng **MetalFX** của Apple. Dùng được với SDR và HDR, chạy theo tốc độ khung của stream, có thanh chỉnh độ nét.

Muốn nhiều chi tiết hơn? Chọn **Anime4K**. Trong phép thử của mình nó giống hình gốc hơn, đổi lại dùng nhiều GPU hơn.

Bật **Upscaling** trong Settings → Display. Khung **Stream preview** ở đầu trang cho biết PC sẽ gửi hình cỡ nào và máy Mac sẽ hiện cỡ nào.

<details>
<summary><b>So sánh MetalFX và Anime4K ở 4K</b></summary>

https://github.com/user-attachments/assets/c722698a-05b1-4d29-bc56-732ff0b136c7

Từ **1080p lên 4K**: độ phân giải thấp, MetalFX, Anime4K, rồi hình gốc. Mỗi lần dừng là phóng gần 6 đến 12 lần.

**Lưới sắt, phóng to 12 lần: MetalFX và Anime4K**

Nhìn bình thường hai bên gần như giống nhau. Soi gần thì sợi lưới của Anime4K mượt hơn, của MetalFX răng cưa hơn.

<a href="https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98"><img src="fluxarc/detail.jpg" width="900" alt="Lưới sắt phóng to 12 lần, có vạch kéo giữa MetalFX và Anime4K"></a>

[Tự kéo thanh so sánh](https://github.com/suservu123/FluxArc/commit/60d2b8b8566c6b9efc34bc95803202369dc93b98): mở trang rồi chọn **Swipe** dưới ảnh.

Video 4K được thu nhỏ còn 1920×1080 rồi phóng lên 3840×2160 bằng đúng mã MetalFX và Anime4K mà FluxArc dùng. Ở ba khung hình, Anime4K gần hình gốc hơn từ 1,3 đến 1,8 dB. Hình lấy từ video quay sẵn, không quay từ một phiên stream.

Bạn cũng chọn được độ phân giải, codec và tự nhập tần số quét.

</details>

## FluxArc Filter

**Thử nghiệm** · **Bản tải về đã có phần này, nhưng không kèm model AI.** Bạn phải tự kiếm file đó. Phần cài đặt ghi rõ những phiên bản dùng được.

https://github.com/user-attachments/assets/2e3a9dd3-6115-48e2-b918-0634fef91e66

Sáu game, có tiếng của từng game. Mỗi cảnh cận đều dừng cả hình lẫn tiếng game, tắt bật hai lần, rồi vạch chia chạy qua lại.

<details>
<summary><b>Chế độ AI, điều kiện thử và giới hạn</b></summary>

AI vẽ lại da, tóc và vải ngay trên máy Mac khi bạn chơi. Bật **FluxArc Filter (Experiment)** trong Settings → Display. **Auto** tự chọn chế độ theo stream:

| Stream | Chế độ | Trễ thêm ở 60 fps |
|---|---|---|
| Trên 1440p tới 4K | Performance | khoảng 3,5 ms |
| Trên 1080p tới 1440p | Balanced | khoảng 1,3 ms |
| Từ 1080p trở xuống | Quality | khoảng 0,8 ms |

Overlay khi stream cho biết AI làm trễ thêm bao nhiêu và vẽ mấy lần mỗi giây.

- **Thấy rõ nhất ở mặt cận cảnh.** Các cảnh trong video được chọn vì khác biệt rõ. Cảnh rộng thì khác ít, và có lúc sai: AI tự nghĩ ra chi tiết mà game không vẽ.
- **AI không vẽ từng khung hình.** Trên M1 Pro nó vẽ 7 đến 16 lần mỗi giây, phần chi tiết đó đi theo chuyển động ở giữa các lần vẽ.
- **Bạn phải tự có model AI.** Model nặng 518 MB, là của NVIDIA và không kèm theo app. Settings có đường dẫn tới trang hướng dẫn.

Video và số đo độ trễ lấy từ video quay sẵn trên một máy M1 Pro, không phải stream trực tiếp. Video dùng chế độ Quality, độ mạnh 120%.

</details>

## Giao diện theo mùa và phát trực tiếp

Chọn một theme trơn, hoặc để FluxArc tự đổi sang theme chuyển động khi tới ngày lễ: Tết có lịch âm đếm ngược, năm mới, Halloween, Giáng sinh và nhiều lễ khác. Tắt được trong Settings.

<a href="fluxarc/holidays.webp"><img src="fluxarc/holidays.jpg" width="900" alt="Theme ngày lễ: Tết, Songkran, Giỗ Tổ, Diwali, Lễ người chết Mexico, Lễ Tạ ơn và Trung thu"></a>

[Xem ảnh động (2,7 MB)](fluxarc/holidays.webp)

**Go Live** gửi game, camera và mic lên nhiều nền tảng cùng lúc.

## Tự build

### Mã nguồn nằm ở đâu

| Muốn xem | Mở ở đây |
| --- | --- |
| Thiết kế: sơ đồ cây, mỗi phần làm gì, cách sửa lỗi (tiếng Anh) | [DESIGN_SYSTEM.md](../clients/apple/DESIGN_SYSTEM.md) |
| Giao diện của app | [PunktfunkClient](../clients/apple/Sources/PunktfunkClient) |
| Phần lõi: hình, tiếng, tay cầm, kết nối | [PunktfunkKit](../clients/apple/Sources/PunktfunkKit) |
| Tính năng riêng của FluxArc | [PunktfunkKit/FluxArc](../clients/apple/Sources/PunktfunkKit/FluxArc), [PunktfunkClient/FluxArc](../clients/apple/Sources/PunktfunkClient/FluxArc) |
| Mạng và giải mã (Rust) | [crates](../crates) |
| Test | [Tests](../clients/apple/Tests) |


### Cách build

Cần Xcode, Rust và Go.

```bash
git clone https://github.com/suservu123/FluxArc && cd FluxArc
clients/apple/tailscale/build.sh
scripts/build-moonlight.sh   # cần cmake và openssl@3 từ Homebrew
MAC_TARGETS=aarch64-apple-darwin scripts/build-xcframework.sh
open clients/apple/Punktfunk.xcodeproj
```

## Cần biết

- Phần mềm mới, chỉ thử trên một máy Mac. Không thuộc dự án Punktfunk: lỗi của FluxArc xin báo ở đây.
- Cùng giấy phép với Punktfunk ([MIT](../LICENSE-MIT) hoặc [Apache-2.0](../LICENSE-APACHE)). Có dùng [libtailscale](https://github.com/tailscale/libtailscale) (BSD-3-Clause), [moonlight-common-c](https://github.com/moonlight-stream/moonlight-common-c) (GPL-3.0, nên cả app được phát hành theo GPL-3.0) và [Sparkle](https://github.com/sparkle-project/Sparkle) (MIT).
- Nhạc: làm riêng cho trang này.
- Cảnh game và tiếng game: [Back 4 Blood - Game Awards Gameplay Demo](https://commons.wikimedia.org/wiki/File:Back_4_Blood_-_Game_Awards_Gameplay_Demo.webm) của kênh Back 4 Blood, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Đã cắt ngắn, thu nhỏ, phóng lại và thêm vạch so sánh, nhãn chữ. Back 4 Blood thuộc về chủ sở hữu của nó, không liên quan tới FluxArc.
- Các game khác trong video FluxArc Filter và video tổng thể, cả hình lẫn tiếng: [Heavy Rain - PC Launch Trailer](https://commons.wikimedia.org/wiki/File:Heavy_Rain_-_PC_Launch_Trailer_%28FR%29.webm) của Quantic Dream, [Detroit: Become Human - PC Release Date Trailer](https://commons.wikimedia.org/wiki/File:Detroit_Become_Human_-_PC_Release_Date_Trailer_-_Quantic_Dream.webm) của Quantic Dream, [Resident Evil 4 - Story Trailer](https://commons.wikimedia.org/wiki/File:Resident_Evil_4_-_Story_Trailer_-_PS5,_PS4,_Xbox_SX-S,_PC_%28Steam%29.webm) của Capcom France, [Hogwarts Legacy - Official 4K Reveal Trailer](https://commons.wikimedia.org/wiki/File:Hogwarts_Legacy_%E2%80%93_Official_4K_Reveal_Trailer.webm) của Hogwarts Legacy, [MK11 Official Spawn Gameplay Trailer](https://commons.wikimedia.org/wiki/File:MK11_Official_Spawn_Gameplay_Trailer.webm) của Mortal Kombat, đều theo [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Đã cắt ngắn, cắt khung, phóng to, chạy qua FluxArc Filter, thêm vạch chia và nhãn. Có thêm nhạc nền nhỏ. Các game thuộc về chủ sở hữu của chúng, họ không bảo trợ FluxArc.
- Engine của FluxArc Filter là [MLX-DLSS](https://github.com/iamwavecut/MLX-DLSS) (Apache-2.0). NVIDIA và DLSS là nhãn hiệu của NVIDIA, hãng không liên quan tới FluxArc.
- Model 3D trong ảnh, đều theo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) và đã tách thành các phần chuyển động: [DualSense](https://sketchfab.com/3d-models/playstation-5-dualsense-878c1f882808477ab81c2fe86d5a3936) của AHarmlessPotato, [Xbox Controller](https://sketchfab.com/3d-models/32d17951703b4e05abed11a1c65f5909) của umkhero, [Steam Controller 2025](https://sketchfab.com/3d-models/fe10b1da83e54dae953f15d898ad6197) của Ranguel.
- Logo trong video tổng thể thuộc về từng dự án: [Punktfunk](https://github.com/punktfunk/punktfunk), [Sunshine](https://github.com/SunshineStream/Sunshine), [Apollo](https://github.com/ClassicOldSong/Apollo), [Foundation Sunshine](https://github.com/AlkaidLab/foundation-sunshine), [Wolf](https://github.com/games-on-whales/wolf), [Moonshine](https://github.com/hgaiser/moonshine), [Moonlight](https://github.com/moonlight-stream/moonlight-qt), [Moonlight V+](https://github.com/qiin2333/moonlight-vplus), [Tailscale](https://tailscale.com). FluxArc không liên kết với các dự án này.
- Tên và kiểu dáng tay cầm là nhãn hiệu của Sony, Microsoft, Nintendo, Valve và 8BitDo.

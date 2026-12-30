# FluxArc: thiết kế hệ thống

Tài liệu cho người đọc và sửa code. Code của FluxArc không có chú thích, nên lý do của những chỗ khó nằm ở đây. Sửa một phần thì sửa luôn mục của phần đó.

## 1. FluxArc làm gì
Máy chơi game (**host**) gửi hình và tiếng qua mạng. Mac nhận, giải mã, hiện lên màn hình, rồi gửi phím, chuột và tay cầm ngược lại.

FluxArc được phát triển từ Punktfunk. Code có hai phần:

| | Ở đâu | Có chú thích | Sửa được không |
|---|---|---|---|
| **Của FluxArc** | các thư mục tên `FluxArc/` | Không | Thoải mái |
| **Của Punktfunk gốc** | mọi thư mục khác | Có, tiếng Anh | Được, nhưng sửa ít thôi: mỗi dòng sửa có thể gây xung đột khi cập nhật từ bản gốc |

Muốn xem chú thích cũ của một file FluxArc: `git log --follow -p -- <file>`.

## 2. Bốn lớp
```
PunktfunkClient   Giao diện: cửa sổ, thẻ máy, thư viện, Settings
      ↓ gọi
PunktfunkKit      Phần máy: kết nối, giải mã, hiện hình, tiếng, tay cầm
      ↓ gọi
PunktfunkShared   Kiểu dữ liệu và cài đặt dùng chung
      ↓
Lõi Rust          Giao thức mạng (PunktfunkCore.xcframework, code ở crates/)
```
Lớp trên gọi lớp dưới. Lớp dưới không biết lớp trên.

## 3. Bản đồ thư mục FluxArc

### Giao diện: `Sources/PunktfunkClient/FluxArc/`
| Thư mục | Để làm gì | File nên mở trước |
|---|---|---|
| `Look/` | Màu, nền, kính, thanh nút dạng giọt, theme, bìa game tự chọn | `DesignSystem.swift`, `MacAppearance.swift` |
| `Hosts/` | Nút nguồn trên thẻ máy, LAN hay Tailscale, thêm máy Moonlight | `HostQuick.swift`, `LinkBench.swift` |
| `Library/` | Đổi ảnh bìa, cài đặt riêng từng game | `MacGameSettingsView.swift` |
| `Stream/` | Bảng nổi trong lúc chơi, tạm dừng việc phụ khi stream | `DropPanel.swift`, `FluxBoost.swift` |
| `Live/` | Bảng phát trực tiếp lên YouTube, Twitch… | `LivePanel.swift` |
| `Settings/` | Các mục Settings FluxArc thêm: fps, phóng hình, FluxArc Filter, cập nhật | `RefreshPicker.swift`, `UpscaleRow.swift`, `NeuralRow.swift` |
| `Controller/` | Trang thử tay cầm, bàn phím ảo | `ControllerTestView+FluxArc.swift`, `PadKeyboard.swift` |
| `Testing/` | Tự bấm qua app như có tay cầm, để thử giao diện | `ShotPadWalk.swift` |

### Phần máy: `Sources/PunktfunkKit/FluxArc/`
| Thư mục | Để làm gì | File nên mở trước |
|---|---|---|
| `ControllerNavigation/` | Dùng tay cầm đi trong app | `PadStops.swift` |
| `ControllerHardware/` | Nói chuyện với DualSense: loa, rung, cò, Bluetooth | `PadAudio.swift`, `PadBluetooth.swift` |
| `ControllerTest/` | Mô hình 3D và các bài thử rung, cò | `PadModel3D.swift`, `PadPartModel.swift` |
| `Picture/` | Anime4K, phóng bìa game, đo tần số quét, nhịp hiện hình | `StageMetrics.swift` |
| `Neural/` | FluxArc Filter: chi tiết da, tóc, vải do mạng AI vẽ thêm, chạy không đồng bộ | `NeuralStage.swift` |
| `Stream/` | Tự nối lại, gợi ý khi mạng kém, âm thanh vòm | `InstantResumeWait.swift`, `LinkHint.swift` |
| `Tailscale/` | Tailscale chạy ngay trong app | `TailnetNode.swift` |
| `Moonlight/` | Kết nối host Sunshine, Apollo | `MoonlightSession.swift` |
| `Live/` | Nén và gửi hình khi phát trực tiếp | `LiveBroadcaster.swift` |

### Dùng chung: `Sources/PunktfunkShared/FluxArc/`
Cài đặt riêng từng game, chính sách mạng, mức phóng hình.

### Những file gốc quan trọng
| File | Để làm gì |
|---|---|
| `PunktfunkClient/PunktfunkClientApp.swift` | Điểm bắt đầu của app |
| `PunktfunkClient/ContentView.swift` | Chọn hiện trang chính hay stream |
| `PunktfunkClient/Home/MacShellView.swift` | Chuyển giữa trang máy và thư viện |
| `PunktfunkClient/Home/HostCards.swift` | Thẻ máy |
| `PunktfunkClient/Home/LibraryView.swift` | Thư viện game |
| `PunktfunkClient/ConnectFlow.swift` | Các bước trước khi kết nối |
| `PunktfunkClient/Session/SessionModel.swift` | Trạng thái một phiên stream và bảng thông số |
| `PunktfunkKit/Connection/PunktfunkConnection.swift` | Cầu nối sang lõi Rust |
| `PunktfunkKit/Video/Stage2Pipeline.swift` | Nhận, giải mã, hẹn giờ hiện khung |
| `PunktfunkKit/Video/MetalVideoPresenter.swift` | Vẽ khung bằng GPU |
| `PunktfunkKit/Views/StreamView.swift` | Vùng hiện stream, nhận phím và chuột |

## 4. Chuyện gì xảy ra khi bấm Connect
```
Thẻ máy (HostCards)
  → ConnectFlow            kiểm tra ghép đôi, mở khóa, chọn người chơi
  → SessionModel           mở phiên, giữ trạng thái
  → PunktfunkConnection    kết nối: LAN trực tiếp, hoặc qua TailnetNode
  → StreamView             tạo SessionPresenter
  → Stage2Pipeline         vòng lặp dưới đây
```

**Một khung hình:**
```
mạng → PunktfunkConnection → VideoDecoder (giải mã)
     → Stage2Pipeline (chọn lúc hiện) → MetalVideoPresenter (màu, phóng hình) → màn hình
```
**Tiếng:** mạng → `SessionAudio` → loa. Micro đi ngược lại qua `MicUplink`.
**Điều khiển:** `InputCapture` (phím, chuột) và `GamepadCapture` (tay cầm) → `PunktfunkConnection` → host. Rung và cò từ host về qua `GamepadFeedback`.

**Host Moonlight** cũng đi đường này. `MoonlightSession` làm theo khuôn `SessionBackend`, nên phần giải mã và hiện hình không cần biết host loại nào.

Bitrate của host Moonlight nằm ở `MoonlightRate.swift`. App không dò loại host: hình lên rồi thì xin đúng mức đang chạy qua `/bitrate`, thử 3 lần cách nhau 1 giây. Host trả lời thì bộ tối ưu của lõi (`abr::Driver`, gọi qua `rate.rs`) tăng giảm. Host từ chối đủ 3 lần thì giữ một mức tới hết phiên. Host im lặng (mất mạng) thì vẫn là Auto, thử lại sau 1, 2, 4 rồi 8 giây, HUD ghi `Retrying`: nếu bỏ cuộc thì bitrate cao kẹt lại sau một lần rớt mạng. Mức mở đầu là phần nhỏ hơn giữa nhu cầu của hình và 70% (dây) hoặc 50% (Wi-Fi) đường mạng của Mac; ngoài mạng nhà tối đa 20 Mb/s vì lúc đó tốc độ của Mac không nói gì về đường đi. Số người dùng tự đặt thì giữ nguyên. Số lúc kết nối gồm khoảng 20% FEC còn `/bitrate` đặt thẳng encoder, nên gửi đi 4/5 và đọc về nhân 5/4. Thời gian encode và số lần xin keyframe không đưa vào bộ tối ưu.

Mọi phiên, cả Moonlight, đi qua `SessionPolicy.apply`: chính sách mạng trước, tùy chỉnh theo game sau, Competitive cuối cùng. Mất mạng thì phiên Moonlight cũng quay số lại theo `RedialBudget`, nhưng chỉ `resume` đúng app cũ. App đó đã đóng thì báo, không mở app khác. Sunshine còn giữ phiên cũ khoảng 10 giây nên lời từ chối lúc này vẫn được thử lại.

Moonlight không đi được qua Tailscale tích hợp vì thư viện GameStream tự mở UDP. Không tới được host trong tailnet mà Mac không có đường `utun` của Tailscale thì app nhắc mở app Tailscale.

## 5. Lỗi gì thì xem ở đâu
| Hiện tượng | Xem file | Log |
|---|---|---|
| Không kết nối được | `ConnectFlow`, `PunktfunkConnection` | `session`, `core` |
| Không qua được Tailscale | `TailnetNode`, `HostRoute` | `core` |
| Hình giật, trễ cao | `Stage2Pipeline`, `SessionPresenter`, `StageMetrics` | `present`, `stats` |
| Màu sai, HDR sai, hình mờ | `MetalVideoPresenter`, `UpscaleQuality`, `Anime4K` | `presenter` |
| FluxArc Filter không chạy, nháy, để lại bóng | `NeuralGate`, `NeuralStage`, `NeuralGovernor` | `neural` |
| Hình vỡ, đen | `VideoDecoder`, `StreamPump` | `video`, `pump` |
| Mất tiếng, rè | `SessionAudio`, `AudioRing` | `audio` |
| Nút tay cầm sai khi chơi | `GamepadCapture`, `PadProfiles` | `gamepad` |
| Không rung, loa tay cầm im | `PadAudio`, `PadBluetooth`, `GamepadFeedback` | `pad-audio`, `pad-bluetooth` |
| Tay cầm không tới được một nút trong app | `PadStops` | |
| Bàn phím ảo không hiện | `PadKeyboard`, `PadPointer` | |
| Thẻ máy sai | `HostCards`, `HostQuick` | |
| Dải xám hoặc nền sai | `MacShellView` (`WindowBase`), `DesignSystem` | |
| Phát trực tiếp lỗi | `LiveBroadcaster`, `RTMPPublisher` | |
| Cập nhật lỗi | `FluxUpdates`, `updater/flux_update.py` | |

**Xem log** ngay sau khi lỗi, vì macOS xóa log chi tiết khá nhanh:
```bash
/usr/bin/log show --last 5m --info --debug --style compact --predicate 'process == "Punktfunk" AND subsystem == "io.unom.punktfunk"'
```
Chỉ xem một loại: thêm `AND category == "present"`.

## 6. Cách sửa một lỗi
1. Làm lỗi xảy ra lại, đọc log.
2. Tìm file ở bảng trên. Tìm chữ thấy trên màn hình: `grep -rn "chữ đó" Sources`.
3. Sửa ở một chỗ, rồi build và chạy test (mục 9).
4. Xem lại những gì đã đổi: `git diff`. Bỏ thay đổi của một file: `git checkout -- <file>`.
5. Bản mới hỏng thì mở `FluxArc.prev.app`, là bản trước đó.

## 7. Điều dễ làm hỏng
**Hiện hình**
- Overlay khi stream (`StreamOverlay` vẽ, `StreamReadout` giữ số, `SessionModel.measure` gom mỗi giây một lần). "Frame time" chỉ tính decode và GPU trên Mac; mạng và host nằm ở "Latency" vì không chiếm chỗ trong một khung. Decode và GPU là hai phần chạy song song, nên khi tổng dài hơn một khung thì chưa chắc là trễ; lúc đó overlay ghi thêm một dòng. Người dùng muốn Frame time là một thanh, không tách làn. Input latency đo thiết bị dùng nhiều nhất trong giây đó: Device là nửa khoảng cách giữa hai lần thiết bị gửi (chờ trung bình; bàn phím không có), Mac là từ giờ của sự kiện (`lastEventTimestamp` hoặc `NSEvent.timestamp`) tới lúc gửi, Network là nửa thời gian khứ hồi. Sóng Bluetooth và phần xử lý trên PC không đo được từ Mac nên không tính. `DrawTimer` đo riêng Draw bằng đồng hồ của GPU; phần còn lại của GPU là Upscale, gồm cả làm nét. "Too slow" chỉ hiện khi một phần dài hơn một khung. Đèn VRR là suy ra: màn hình đổi được tần số, app cho phép, và nhịp khung bám theo fps.
- "Frame time" ghi theo fps đang hiện thật. Dòng "Limited" chỉ ra khi fps thấp hơn mức yêu cầu và các khúc dùng chung GPU cộng lại vượt thời gian một khung. PyroWave giải mã trên GPU nên cộng cả Decode; HEVC, H.264, AV1 giải mã ở khối riêng, chạy cùng lúc, nên Decode xét riêng.
- Độ trễ và bitrate mục tiêu lấy từ lõi bằng `punktfunk_connection_hud_numbers`, không đọc ngược từ chữ. Host Moonlight không có độ trễ từ lõi nên overlay chỉ hiện phần đo được trên Mac; bitrate mục tiêu lấy từ `MoonlightRate`.
- Số DisplayLink chỉ là nhịp app được gọi dậy, không phải tần số quét. "Screen now" lấy khoảng cách giữa các khung stream thật sự lên màn hình (`StageMetrics.screenHz`). Không dùng `NSScreen.lastDisplayUpdateTimestamp`: vẽ 120 lần mỗi giây nó báo 69, vẽ 60 lần nó báo 90.
- macOS chỉ chạy DisplayLink ở mức 120 chia đều: 120, 60, 40, 30. Xin 75 sẽ ra 60 và mất khung.
- Khi DisplayLink chạy chậm, giờ hiện khung vẫn phải tính theo lưới 120. Tính theo nhịp chậm thì trễ thêm tới 33 ms.
- Đừng đổi `maximumDrawableCount` hay cách chọn nhịp khi chưa có số đo.

**Tay cầm**
- Chỉ `PadStops` quyết định ô nào chọn được. View muốn thành một ô thì thêm `.padStop(...)`, một dòng có một nút thì thêm `.padRow()`.
- Nút còn giữ từ lúc stream phải được thả ra trước khi dùng để điều hướng.
- Bàn phím ảo không được lấy con trỏ khỏi ô chữ. Nó chỉ mở khi dùng tay cầm.
- Trang thử: giữ O 2 giây để bật hoặc tắt, bấm nhanh O là quay lại.
- Trang thử rung: DualSense dùng HD rumble, tay cầm khác phát cùng kiểu rung bằng motor thường (`HapticDemo.motorSteps`). Motor ở cò Xbox chỉ hiện khi macOS báo có (`ControllerTester.hasTriggerMotors`).
- Quay video giới thiệu bằng dữ liệu mẫu: cảnh `30-pad-walk`, lệnh `film`, `cut`, `real`, `model`, `rumble`, `buzz` trong `ShotPadWalk.swift`.
- Rung qua Bluetooth có băng thông rất nhỏ. `PadBluetooth` chỉ để tối đa 2 gói đang gửi và không dồn gói để đuổi kịp.
- Không yêu cầu DualSense gửi micro qua Bluetooth: macOS hiểu nhầm thành nút bấm.
- Sóng rung vẽ theo khung của DualSense rồi dời tới báng của từng model bằng `gripTip` trong `PadPartModel`. Thêm model mới thì phải đo lại điểm này, nếu không sóng nằm lệch ra ngoài.
- Sóng ở cò Xbox (`PadTriggerBuzz`) dùng chung hình với sóng ở báng. Tay cầm GameCube chỉ có một motor nên cả hai bên rung cùng lúc (`hasOneMotor`).
- Đèn của sóng (`PadWaves`, `PadTriggerBuzz`) phải nằm trước mặt tay cầm. Tầm chiếu tính theo đơn vị của cả cảnh, không theo tỉ lệ của node cha, nên cảnh lớn (`PadPartScene`) cần tầm và công suất riêng.
- Ký hiệu trên nút DualSense Edge được tách theo màu gốc của nhựa, không theo màu sau khi chiếu đèn. Tách theo màu đã chiếu thì ký hiệu mất khi đèn rọi vào.
- Vệt vẽ trên touchpad (`PadTouchTrail`) dùng lại một số hạt cố định, không tạo thêm khi vẽ, để nhẹ GPU.
- Ảnh động trên trang GitHub phải dưới 10 MB. Lớn hơn thì GitHub trả về dạng tệp tải xuống và ảnh không hiện.
- Model 3D được cắt theo vị trí. Thay file model thì phải cắt lại, nếu không các nút sẽ không chuyển động.

**Mạng**
- Tailscale chạy trong app, không phải VPN của máy. Lõi kết nối tới một cổng trên chính máy Mac, `TailnetNode` chuyển tiếp ra ngoài.
- Chỉ ghi "Direct" hay "Relay" theo báo cáo của Tailscale, không đoán từ địa chỉ.

**Giao diện**
- Nút nằm trong một nút khác sẽ không nhận được click. Nút trên thẻ máy là lớp nằm cạnh thẻ.
- Màu hệ thống (`.green`, `.primary`) đặt trên kính sẽ bị đổi thành trắng hoặc đen. Dùng màu cụ thể như `DS.online`.
- Kính dùng cho lớp nổi. Chuyển trang chỉ mờ dần, vì đổi cỡ cả trang kính làm khựng.
- Bảng nổi (`DropPanel`) mở và đóng bằng Core Animation trên layer, nên vẫn mượt khi app đang dựng nội dung. Đừng làm hiệu ứng bằng cách đổi cỡ tấm kính: app phải tính lại bố cục ở mỗi khung hình.
- Trang mới (`PageArrival`) dựng xong rồi mới bắt đầu hiện dần.
- Phóng hình có hai loại: MetalFX (mặc định) và Anime4K. FSR 4 Lite đã gỡ (27/12/2026): FSR 2 trở lên cần dữ liệu chuyển động từ game mà stream không có, nên hình mềm hoặc răng cưa hơn MetalFX.
- Anime4K (`Anime4K.swift`) là mạng nhỏ chạy trên GPU. Settings có hai lựa chọn riêng: Anime4K (bản M) và Anime4K S (bản S). App không tự đổi giữa hai bản. Trọng số ở `Resources/Anime4K`, giấy phép MIT đi kèm.
- Với HDR, Anime4K chạy thẳng trên tín hiệu PQ 10-bit. Đã đo 5 cách: PQ giống hình gốc nhất, đổi sang gamma hay HLG đều kém hơn. HDR kiểu linear (`HdrMode.linear`) vẫn dùng MetalFX.
- Nếu Anime4K không tạo được thì app tự quay về MetalFX.
- MetalFX vẽ chi tiết nhỏ mạnh hơn hình gốc khoảng 1,5 lần, nên vật ở xa bị lắc khi camera trượt. Vì vậy `pf_sharpen` trộn lại 45% bản phóng thường (bilinear). Đo trên cảnh đã nén: độ lắc 1,07 xuống 0,69, chi tiết từ 155% về 97% so với hình gốc, PSNR tăng 0,9 dB, GPU thêm khoảng 1 ms ở 4K. Trộn Catmull-Rom sát hình gốc hơn chút nhưng P95 ở 4K 120 lên 8 ms, sát hạn 8,3 ms. Kéo Sharpness lên thì phần trộn giảm dần, tới 100% là MetalFX nguyên bản cộng làm nét. HDR kiểu linear không trộn.
- Anime4K bị khóa ở khoảng 4K (trên 6 triệu điểm ảnh) khi trên 60 Hz (`Upscaler.fits`), app dùng MetalFX thay; Anime4K S vẫn chọn được. Bản M cần 6 tới 11 ms, sát hoặc quá 8,3 ms của 120 Hz. Lựa chọn Anime4K vẫn được nhớ, về 60 Hz là chạy lại.
- Làm nét (Sharpness) làm chi tiết nhỏ rung nhiều hơn khi camera trượt. Đo trên cảnh tĩnh đã nén: Anime4K 0,67, MetalFX 1,08; làm nét hết cỡ thì gấp hơn 3 lần. Vì vậy độ mạnh phải tỉ lệ với thanh trượt.
- FluxArc Filter nằm giữa giải mã và kho khung chờ: `NeuralGate` nhận khung đã giải mã, `NeuralStage` trả ra một khung cùng kích thước, cùng định dạng. Vì vậy MetalFX, Anime4K, HDR và nhịp hiện hình không phải sửa gì. PyroWave không đi qua đây.
- Mạng AI chậm hơn khung hình 5 tới 8 lần, nên không bao giờ chờ nó. Mỗi lần chạy, ta giữ phần chênh lệch (ảnh AI trừ ảnh vào), rồi mỗi khung dời phần chênh đó theo chuyển động đo được và cộng vào khung mới nhất. Khung hình gốc luôn là khung mới, chỉ phần chi tiết là cũ.
- Chi tiết được cộng dồn qua các khung (`neuralGather`, khoảng 0,14 giây ở mức ổn định mặc định), dời theo chuyển động. Cách trước là chuyển mờ giữa hai kết quả AI: kết quả mới tới khi lần chuyển trước chưa xong nên hình nhảy một bậc mỗi lần; cộng dồn giảm nhấp nháy 30% và ghép nhanh hơn.
- Phần chênh bị bỏ ở nơi hình mới không còn khớp hình lúc chụp (vật bị che, cắt cảnh, tuổi quá 1,1 giây) và ở mép hai hướng chuyển động. Độ mạnh giảm dần chứ không tắt ngay.
- Vệt đỏ và đốm trên vải, da trơn (Connor, Spawn, Scorpion) là lỗ chứ không phải do mạng vẽ: chạy mạng riêng từng khung thì sạch. Vùng trơn không có gì để bám nên chuyển động dò được lệch 6,7 điểm giữa hai ô cạnh nhau, bị coi là mép và phần chênh bị khoét. `neuralTrack` giờ lấy chuyển động trung bình quanh đó khi nó khớp gần bằng (còn 0,3 điểm), và mép chỉ tính khi chuyển động của ô bên không giải thích được điểm ảnh này. Tốn thêm 0,2–0,4 ms GPU mỗi khung 4K.
- Phần sáng và màu do AI vẽ là thứ làm mặt giống người thật, nên trong vùng nhân vật ta giữ gần đủ và còn khuếch đại theo Character Detail. Bản đầu giới hạn nó quá chặt nên nhìn như không có gì. Ngoài vùng nhân vật vẫn dùng một nửa để giữ ánh sáng gốc.
- AI lần lượt nhìn tối đa hai người, mỗi người một vùng riêng, và thỉnh thoảng cả khung (trọng số 0,25). Một vùng chung cho hai người làm mỗi mặt còn quá ít điểm ảnh. Lớp cả khung cũ hơn nên không được hiện bên trong vùng nhân vật.
- Chỉ dùng khung vuông quanh người, không dùng mặt nạ người: mặt nạ quét thưa nên trễ, để lại viền trên tóc.
- Trong vùng nhân vật, `align` căn khớp dưới một điểm ảnh. Lệch một hai điểm ảnh là đủ làm da và cổ áo bị lem. Hình dùng để dò chuyển động được nâng vùng tối, vì tóc tối trên nền tối gần như cùng độ sáng. Ở 120 fps chỉ căn hai vòng thay vì ba, vì ghép hình quá 8 ms thì AI bị bỏ đói.
- Chỗ căn khớp kém thì bỏ kết quả AI (`loose`), và phần AI thêm vào không vượt quá khoảng nửa độ sáng của chính điểm ảnh đó (`room`). Thiếu hai chốt này, nét của áo trắng rơi vào áo tối thành chấm xanh và vệt nâu khi nhân vật cử động.
- Mạng chạy với style 1, tone 2, structure 2 (`look` trong `FluxNeural.swift`). Style 0 mặc định làm da xám; style 1 cho da ấm và có khối. Đã thử và bỏ: mặt nạ tự động (gần như không đổi), chạy 2–3 lượt chồng (quá gắt), style 32 và 128 (sai màu).
- `neuralLuma` tính độ sáng với màu trung tính (cộng nửa hệ số màu). Lấy riêng hệ số Y và offset của hàng đỏ thì hình dò chuyển động gần như đen, nên chuyển động và chuyển cảnh đều sai.
- Chuyển cảnh: hơn 20% ô không khớp khung trước (`cutShare`). Cảnh cắt đo được từ 30%, chuyển động thường dưới 10%. GPU bỏ chi tiết cũ ngay trong khung đó, kể cả lượt AI đang chạy dở (`w` của `track` bằng 0).
- Chỗ màu rất đậm (đèn đỏ) chỉ nhận thay đổi sáng tối, không nhận màu của AI, vì AI hay kéo về màu da thường.
- Phần đỏ hồng AI thêm vào bị chặn ở 5% độ sáng của điểm ảnh, vượt quá chỉ còn 15%. Không chặn thì mũi và má hồng như trang điểm. Sáng tối và chi tiết không bị giảm.
- Auto chọn theo bề ngang của khung hình đang giải mã: tới 1920 là Quality, tới 2560 là Balanced, lớn hơn là Performance. Dùng bề ngang để màn hình 16:10 (1920×1200, 2560×1600) vào đúng nhóm. `NeuralGate` xem từng khung, stream đổi nhóm thì nạp lại AI; trong lúc nạp hiện hình gốc.
- Nút `FluxArc Filter (Experiment)` bật là vào Auto.
- Nút Remove Model chỉ xóa `Small.dlssmodel` và `HT.dlssmodel` trong vùng riêng của app, rồi tắt bộ lọc. Bản gốc người dùng đã chọn không bị đụng tới. Nút hiện theo dung lượng file chứ không theo `isInstalled`, để bản app không có engine vẫn xóa được.
- Tên người dùng thấy là FluxArc Filter. Trong code vẫn là `Neural…`, và khóa cài đặt giữ nguyên.
- Overlay có dòng `Filter` khi tính năng bật: phần trễ thêm (từ lúc nhận khung tới lúc trả khung) và số lượt AI mỗi giây. Phần trễ này đã nằm trong On-screen latency, đừng cộng thêm. Debug FPS Overlay thêm cỡ AI và thời gian GPU.
- ⌃⌥⇧F bật tắt bộ lọc giữa stream. Khi tắt, khung vẫn đi qua `NeuralStage.submit` (không vẽ thêm) để giữ đúng thứ tự khung, và model vẫn nằm trong RAM để bật lại ngay. Tắt stream thì model mới được trả lại.
- `Pause AirDrop While Streaming` tắt sóng `awdl0` khi stream vì iPhone ở gần làm Wi-Fi của Mac nhảy kênh và stream mất gói. App nằm trong sandbox nên không tự tắt được: `native/radio` là phần nhỏ chạy quyền root. Bật nút thì app đăng ký nó bằng `SMAppService`, macOS mở Login Items để người dùng cho phép một lần; tắt nút thì gỡ. Không dùng script hỏi mật khẩu, vì trông như phần mềm xấu. `AirDropPermissionSheet` nói lý do, chức năng và cam kết riêng tư trước khi mở Login Items. Bảng tự hiện một lần khi mở app lúc không stream (`AirDropPermissionAsk`), bấm Not Now thì không hỏi lại, muốn bật thì vào Settings. Ô mật khẩu luôn là của macOS, app không bao giờ tự vẽ ô đó. App báo số tiến trình của mình qua Darwin notification; phần nhỏ tắt sóng, tắt lại nếu macOS bật lên, và bật lại khi stream xong hoặc app chết. Thử bằng `native/radio/test.sh`, không đụng sóng thật. Lần đầu chạy nó gỡ phần cũ của bản 253.
- Phần nhỏ quyền root chỉ trả sóng về bật khi chính nó đã tắt: dấu ghi xuống đĩa trước khi tắt và chỉ xóa khi đọc lại thấy đã bật. Sóng vốn tắt thì để nguyên. Tắt hay bật thất bại thì thử 5 lần rồi báo qua `.status`; dấu còn đó để lần chạy sau trả tiếp. Bài thử `native/radio/test.sh` dùng sóng giả và tên thông báo riêng.
- macOS 27 từ chối đăng ký phần nhỏ nếu app có sandbox mà nó thì không ("target executable must be sandboxed"), và app cũ nuốt lỗi nên bấm Allow không thấy gì. `radio.entitlements` bật sandbox kèm `(allow default)`: chỉ để macOS nhận, quyền vẫn như cũ. Chương trình lẻ có sandbox phải mang `Info.plist` bên trong, nếu không sẽ tắt ngay khi chạy.
- macOS ghim quyền của phần nhỏ theo `cdhash` lúc đăng ký. App cập nhật mang phần nhỏ khác thì macOS giết nó ("Launch Constraint Violation"), nên lúc mở app so dấu vân tay và đăng ký lại. Phần nhỏ không đổi thì `cdhash` giữ nguyên và không phải làm gì.
- Phần nhỏ của bản 253 dùng chung tên kênh `clone.radio` với bản 254–268 và cũng báo sẵn sàng bằng số 1, nên app tưởng nó là bản mới và vẫn ra lệnh. Kênh giờ là `clone.airdrop`; số sẵn sàng mang pid và số giao thức, và app chỉ ra lệnh khi pid đó là root và đúng tệp nằm trong app đang chạy. Số giao thức nằm ở hai chỗ: `radio.c` và `AirRadioHelper`.
- Gỡ bản 253: bảo nó thoát trước để nó tự trả sóng, chỉ xóa tệp khi `launchctl print` trả 113 (không còn dịch vụ), và xóa plist sau cùng để lần sau làm tiếp được nếu bị ngắt. Không bật sóng thay nó vì dấu cũ không ghi sóng vốn bật hay tắt.
- Cập nhật app khi phần nhỏ đang chạy: app gửi `hello`, phần nhỏ thấy tệp của mình đã bị thay thì trả sóng rồi thoát, launchd mở bản mới.
- Chọn đường mạng: đường tới địa chỉ PC trước, rồi đường ra ngoài mặc định (VPN và Tailscale đi trên đó), rồi mới tới danh sách cổng và chỉ khi nó có đúng một loại. Còn lại là không rõ và sóng để nguyên.
- Dòng phiên bản lấy kênh từ `SUFeedURL`: có là bản tải từ GitHub (số `CFBundleVersion`, Sparkle hỏi appcast), không có là bản dựng tại máy (`FluxArcBuild`, chỉ xem mã gốc upstream nên không được nói "mới nhất"). Bản tại máy có `CFBundleVersion` là 1, nên đừng đặt `SUFeedURL` vào nó: Sparkle sẽ đè lên.
- Thẻ máy chỉ hứa "wakes on connect" khi địa chỉ là LAN: gói đánh thức không đi qua Tailscale. App không biết máy đang ngủ hay mất kết nối, nên chỉ nói Offline.
- Chỉ xin tắt sóng khi đường vật lý là Wi-Fi. Đi VPN thì xem card mạng thật đứng đầu, không đoán từ địa chỉ. Settings chỉ ghi `Paused` khi phần nhỏ xác nhận cho đúng tiến trình này.
- Khóa nhận diện máy và khóa livestream nằm trong `SealedStore`: file trong vùng riêng của app, mã hóa bằng Secure Enclave. Không dùng Keychain vì với chữ ký tự tạo, macOS nhớ quyền theo từng bản build nên bản nào cũng hỏi lại. Lần đầu đọc từ Keychain rồi chép sang, khóa cũ giữ nguyên. File hỏng là lỗi, không tạo khóa mới đè lên. Máy không có Secure Enclave thì vẫn dùng Keychain. Thư mục mang mã của máy, nên chuyển sang Mac khác thì ghép cặp lại.
- `How to Get the Model` mở trang hướng dẫn, không tự tải: NVIDIA không phát hành riêng `nvngx_dlssnr.dll`, các bản trên mạng là do người khác đăng, có bản đã bị sửa.
- Settings ghi rõ bản DLL dùng được: 310.9.16.0 (đủ hai model) và 310.8.0.0 (chỉ HT). Khi MLX-DLSS thêm bản mới thì sửa dòng này trong `NeuralRow.swift`. App nhận cả tên file công cụ đó tạo ra (`NeuralRendering*.dlssmodel`) lẫn `HT` và `Small`.
- Engine AI (`libFluxNeural.dylib`, `mlx.metallib`) không nằm trong repo. `native/neural/build.sh` tạo ra, lúc đóng gói chép vào `Contents/Resources/Neural` và ký trước app. Thiếu engine thì app vẫn chạy, chỉ không có FluxArc Filter.
- Filter Strength mặc định 120%, tối đa 200%. Người dùng chọn 120% sau khi so 100, 120, 125, 130 và 150%: đậm hơn 100% một chút mà da ít đỏ hơn 125% trở lên; ở cảnh tối ánh sáng vàng, 150% làm nếp nhăn đỏ, 200% làm da ngả cam. Ở cảnh quán rượu 100% hơi khó thấy; chạy hai lớp AI thì tốc độ AI giảm một nửa mà hình không hơn.
- `neuralGather` làm mềm độ tin cậy quanh mỗi điểm ảnh, và `neuralApply` giới hạn phần làm tối (22% ngoài da, 45% trên da). Thiếu hai chốt này, tăng độ mạnh làm hiện mảng loang ở cổ và đường đen vắt qua tóc.
- Ở 120 fps AI chỉ theo một người. Ba vùng làm phần ghép quá ngân sách và AI tụt còn khoảng 1 lượt mỗi giây.
- Mạng luôn chạy không trí nhớ: nó chỉ giữ được một lịch sử trong khi ta xen kẽ nhiều vùng. Tắt đi thì nhấp nháy không tăng (0,39 so với 0,40).
- `NeuralGovernor` giảm việc của AI trước khi khung hình bị trễ: nghỉ lâu hơn, rồi giảm độ phân giải AI, rồi tạm dừng. Ngân sách ghép hình là 70% một khung nhưng không dưới 8 ms: ở 120 Hz, mức 5,8 ms làm AI gần như ngừng (1 lần mỗi giây) dù khung hình vẫn đủ.
- Balanced dùng mạng HT 432p, không dùng Small 540p: cùng thời gian chạy nhưng da và ánh sáng rõ hơn hẳn.
- MLX nộp lệnh GPU từng phép tính một (`operationsPerBuffer = 1`) để phần ghép hình chen vào giữa. Đo được p95 ghép hình 5,6 ms so với 7,8 ms khi gộp 40 phép.
- App không chứa model. Người dùng chọn thư mục có `Small.dlssmodel` hoặc `HT.dlssmodel` trong Settings, app chép vào vùng riêng của nó vì sandbox không cho đọc chỗ khác. Engine `libFluxNeural.dylib` và `mlx.metallib` nằm trong `Contents/Resources/Neural`, tạo bằng `native/neural/build.sh`. Thiếu một trong hai thì hình đi thẳng như khi tắt.
- Core ML và Neural Engine đã thử và bỏ: bản Small 320×320 chuyển được sang Core ML nhưng nạp cho Neural Engine quá 8 phút chưa xong.
- `tools/NeuralBench` đo bằng video có sẵn, không cần mở app hay stream.
- Không có ảnh nền cho cửa sổ và thẻ máy: người dùng muốn giao diện trơn, chỉ chọn theme (`MacTheme`). Bìa game vẫn giữ.
- Theme ngày lễ (`Holiday`, `HolidayLook`, `HolidayWorld`) tự bật đúng ngày rồi trả lại theme đã chọn. Không lưu cuốn lịch nào: app hỏi lịch âm của macOS lúc mở và lúc qua nửa đêm. macOS 26 trở lên dùng lịch âm Việt Nam, máy cũ hơn dùng lịch Trung Quốc, năm 2030 lệch một ngày.
- Tết có hai cảnh: `tetEve` từ 26 tháng Chạp tới 29 hoặc 30, `tet` từ mùng 1 tới mùng 6. Ngày trên tờ lịch là ngày âm thật, số ngày còn lại đếm tới mùng 1 (28 Chạp của năm chỉ có 29 là còn 2 ngày); xem thử ngoài dịp Tết thì lịch chạy lần lượt.
- Diwali là ngày trăng non từ 17/10 tới 15/11 và ngày trước đó, tính gần đúng. Diwali được ưu tiên hơn Halloween, trừ 31/10.
- Lễ gắn với một nước thì có cờ nước đó (`Nation`). Lễ quốc tế không gắn cờ.
- Ô Holiday theme hiện theme lễ đang chạy, cả khi app tự bật. Chọn None vào đúng ngày lễ thì tắt luôn công tắc tự áp, nếu không theme lễ sẽ hiện lại ngay.
- Cảnh ngày lễ chỉ chạy khi cửa sổ đang được dùng, 30 hình mỗi giây, và đứng yên khi bật Reduce Motion, để không tốn máy lúc stream.
- Bìa game tự chọn được phóng nét bằng MetalFX một lần khi chọn rồi lưu lại, nên lúc hiện không tốn thêm.

**Cập nhật và phát hành**
- `flux_update.py` lấy phần khác biệt của FluxArc rồi áp lên bản gốc mới. Chỉ phần đã commit mới được tính.
- Giữ mã app `io.unom.punktfunk.clone` và chữ ký "FluxArc Local Signing". Đổi là mất ghép đôi và đăng nhập.
- Có Moonlight (GPL-3.0) thì phải đăng mã nguồn của đúng bản phát hành đó.
- Trang test tay cầm: nút rung và cò chỉ hiện khi đang test (`PadTestReveal`). Vị trí luôn giữ chỗ sẵn để model 3D không bị nhảy.
- Bấm lại đúng mục đang chờ thì Resume, không launch lại (`DialTarget.resumesWaiting`). Mục chạy `steamos-session-select` làm host rớt phiên, nên lần tự nối lại không gửi launch: gửi lại là PC chuyển desktop thêm lần nữa rồi lại rớt.
- Resume không dựng lại màn hình stream: view vẫn nằm dưới trang chủ. Vì vậy `SessionModel.exitBackground` phải tự nạp lại lựa chọn riêng của game (`MacGameOverrides.applyLive`). Chỉ các giá trị trong `LiveSettings` được đổi giữa phiên; thêm mục mới vào đó thì thêm vào nhóm trên của `MacGameSettingsView`. Cài đặt chung được chốt lúc Connect, không được đọc lại từ UserDefaults khi đang stream.

- Trang thông tin PC (`Hosts/HostPanel.swift`) là khung thả `DropPanel` như Settings, không phải cửa sổ riêng: mở từ cửa sổ toàn màn hình thì cửa sổ riêng cũng thành toàn màn hình, và nút O gửi Esc làm macOS thoát toàn màn hình.
- Nút O gửi Esc khi không có gì để quay lại. Ở trang chủ toàn màn hình thì `MacShellView` chặn nó, trừ lúc đang kết nối hoặc đánh thức PC vì lúc đó Esc là hủy.

## 8. Cài đặt lưu ở đâu
Trong UserDefaults của app. Tên bắt đầu bằng `fluxarc.` hoặc `clone.` là của FluxArc.

| Tên | Là gì |
|---|---|
| `clone.theme`, `clone.accent` | Giao diện, màu nhấn |
| `fluxarc.holidayAuto` | Tự áp theme theo ngày lễ, mặc định bật |
| `fluxarc.holiday` | Theme lễ chọn tay, giữ quanh năm: `None` hoặc tên một lễ |
| `fluxarc.boost` | Tạm dừng việc phụ khi stream |
| `fluxarc.sharpness` | Độ nét khi phóng hình, mặc định 0% để chi tiết nhỏ bớt rung |
| `clone.instantResume` | Tự nối lại |

Xem tất cả: `defaults read io.unom.punktfunk.clone`. Bìa game tự chọn nằm trong `HostArt/` ở thư mục Application Support.

### Giao diện nói đúng trạng thái
- `AirDropStatus`: công tắc là ý muốn đã lưu, dòng màu là trạng thái thật. "Paused now" chỉ hiện khi helper xác nhận. Mở tab không tự xin quyền.
- Tắt nút là ngừng ra lệnh ngay, nhưng dòng trạng thái vẫn hiện nếu macOS chưa gỡ quyền hoặc sóng chưa bật lại được. Đăng ký bị từ chối thì báo lỗi, chỉ `Not Now` mới tính là từ chối. Helper chỉ nghe đúng app chứa nó; sandbox của nó không phải lớp giới hạn quyền.
- `StreamPreview`: dùng đúng `EffectiveSettings.resolve` như lúc kết nối, nên phải khớp với luật của presenter (tối thiểu 1.2×, Anime4K quá nặng thì MetalFX thay).
- Nút trên thẻ: "Wake and Connect" chỉ khi app thật sự đánh thức được, còn lại là "Try to Connect".
- `PageScroll`: khi đổi tab, trang cũ còn trong cửa sổ một lúc, nên trang mới bỏ qua vùng cuộn đã có chủ.

- **Đã lưu khác với đang chạy.** Competitive chỉ đổi bản sao của phiên, không đổi cài đặt đã lưu. Cạnh Upscaling và HDR ghi "Saved · Paused…" và có nút tới Competitive. Anime4K quá nặng thì bộ chọn vẫn giữ Anime4K, ghi rõ MetalFX chạy thay.
- **Preview đi đúng đường của stream.** Cỡ cố định: PC gửi cỡ nhỏ, bộ phóng kéo lên cỡ đã chọn, rồi Mac thu vừa màn. Bộ phóng xét theo cỡ đã chọn, không theo vùng hiện trên màn. Fill và Stretch làm lệch tỉ lệ thì ghi "Not used".
- **Render scale trên 1 không đoán.** PC có thu nhỏ được hay không chỉ biết lúc kết nối, nên preview nêu cả hai khả năng.
- **Target ghi Hz.** FPS chỉ có ở overlay, vì đó mới là số đo.
- **Gợi ý ở Home theo thiết bị vừa dùng** (`InputKind`). Chuột phải đi quá 24 điểm hoặc bấm mới tính, để bàn rung không làm chữ nhảy. Con trỏ do cần trái đẩy vẫn tính là tay cầm.
- **Menu của thẻ có mục kết nối** khi bấm thẻ mở thư viện, vì tay cầm không chọn riêng được nút trong thẻ.
- **Dấu cuộn có dải riêng 20 điểm**, không phủ lên chữ. Bảng thả co theo cửa sổ khi đổi cỡ.

## 9. Build, test, cài
```bash
cd clients/apple
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer; unset SDKROOT
swift build --build-tests
swift test --skip-build
```
Hai test đã biết là lỗi: `VrPanelTests.testEveryGreyStepOfTheVideoKeepsItsOwnCode`, và `CommandChordTests.testAHungMainThreadGivesTheSystemShortcutsBack` khi Mac đang khóa.

Commit trước, rồi tạo và cài app. Tắt stream trước khi cài:
```bash
/usr/bin/python3 ~/STREAMAC/updater/manual_build.py
/usr/bin/python3 ~/STREAMAC/updater/manual_install.py
```

## 10. Đặt file mới ở đâu
- Thứ người dùng nhìn thấy: `PunktfunkClient/FluxArc/<chức năng>/`.
- Thứ chạy bên dưới, không có giao diện: `PunktfunkKit/FluxArc/<chức năng>/`.
- Mỗi file một việc, tên file là tên thứ chính bên trong.
- Có tính toán hay điều kiện khó thì thêm một test ở `Tests/PunktfunkKitTests/`.

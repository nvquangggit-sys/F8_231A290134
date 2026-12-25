# Lab F8 — Đọc API, quản lý trạng thái, build APK release (Flutter)

**Sinh viên:** Nguyễn Việt Quang — **MSSV:** 231A290134
**Môn:** Lập trình thiết bị di động (INT4211)
**Thiết bị kiểm thử:** máy ảo Pixel 6 API 34 (Android 14, x86_64) — 1080 × 2400, 420 dpi
**Flutter 3.47.3 (stable) · Dart 3.13.3 · Material 3 · http 1.7.0 · sqflite 2.4.8**

Ứng dụng **“Bài viết – 231A290134”** đọc 30 bài viết thật từ
`https://jsonplaceholder.typicode.com/posts?_limit=30`, hiển thị danh sách, lọc ngay tại máy,
kéo xuống để làm mới (giữ nguyên danh sách cũ nếu thất bại) và mở màn hình chi tiết gọi thêm
API thứ hai `/users/{id}` để lấy tên + email tác giả. Toàn bộ tầng mạng nằm trong một lớp
`DichVuApi` duy nhất; trạng thái do `KhoBaiViet` (`ChangeNotifier`) giữ và `ListenableBuilder`
chỉ vẽ lại phần thân cần thiết.

**Bài nâng cao:** lưu bản sao danh sách vào SQLite bằng `sqflite` (`lib/data/kho_cache.dart`).
Khi mở app mà mất mạng, app đọc bản sao và hiện banner
`Đang xem dữ liệu đã lưu lúc dd/MM/yyyy HH:mm:ss (không có mạng).`; khi có mạng trở lại và kéo
làm mới thành công, banner biến mất.

| | |
|---|---|
| Báo cáo (PDF) | [`docs/BaoCao_LabF8_231A290134.pdf`](docs/BaoCao_LabF8_231A290134.pdf) |
| Báo cáo (Word) | [`docs/BaoCao_LabF8_231A290134.docx`](docs/BaoCao_LabF8_231A290134.docx) |
| APK release | [`apk/F8_231A290134_release.apk`](apk/F8_231A290134_release.apk) |
| Video demo (1 phút 50 giây) | [`docs/F8_231A290134_demo.mp4`](docs/F8_231A290134_demo.mp4) |

## Chức năng

- **Gọi API thật bằng gói `http`** — URL dựng bằng `Uri.parse(...).replace(queryParameters: ...)`,
  đặt hạn chờ 15 giây, giải mã `utf8.decode(res.bodyBytes)` nên tiếng Việt đúng dù header không
  ghi `charset`.
- **Đủ nhánh lỗi, mỗi nhánh một thông điệp** — `SocketException` (mất mạng), `TimeoutException`
  (quá hạn chờ), `http.ClientException` (đứt kết nối giữa chừng), HTTP 404, HTTP 5xx, HTTP khác
  (ví dụ 403), JSON hỏng / sai dạng, UTF-8 hỏng.
- **Bốn trạng thái rõ ràng** — `TrangThai.banDau / dangTai / xong / loi`: vòng xoay
  “Đang tải bài viết…”, khối lỗi có nút **Thử lại**, khối rỗng (“Chưa có bài viết nào.” hoặc
  “Không có bài viết nào khớp từ khóa.”), danh sách có dữ liệu.
- **ChangeNotifier + ListenableBuilder** — `KhoBaiViet` là lớp Dart thuần (unit test được),
  `ListenableBuilder` chỉ bọc phần `body`; lọc theo tiêu đề/nội dung nằm trong kho, không gọi lại
  API.
- **Kéo để làm mới** — `RefreshIndicator`; khi làm mới thất bại mà đã có dữ liệu, danh sách cũ
  còn nguyên và hiện `SnackBar` kèm nút **Thử lại**.
- **Màn hình chi tiết** — `ManChiTiet` tạo `Future<TacGia>` **một lần trong `initState`** rồi
  truyền cho `FutureBuilder`; có đủ trạng thái chờ / lỗi / có tác giả. Bấm Back khi đang tải
  không crash, không có `setState after dispose` (kho kiểm tra `_daDong`/`mounted`).
- **APK release có quyền INTERNET** — `android/app/src/main/AndroidManifest.xml` khai báo
  `INTERNET` + `ACCESS_NETWORK_STATE`; đã cài bản release lên máy ảo và gọi API thật thành công.
- **Kiểm thử** — `flutter analyze` sạch, **51 bài `flutter test`** đều qua (model, tầng API với
  `MockClient`, kho + cache SQLite thật qua `sqflite_common_ffi`, widget test). Có ca riêng cho
  UTF-8 hỏng, `DichVuApi.dong()`, kéo làm mới thất bại (giữ danh sách + `SnackBar` + **Thử lại**)
  và bấm Back khi chi tiết còn chờ tác giả.

## Cấu trúc mã nguồn

```
lib/
├── main.dart                 # UI: danh sách, lọc, 4 trạng thái, banner cache, màn chi tiết
├── models/bai_viet.dart      # BaiViet, TacGia — fromJson chịu được kiểu sai / thiếu trường
├── data/
│   ├── dich_vu_api.dart      # NƠI DUY NHẤT có URL + giải mã JSON + phân loại lỗi
│   └── kho_cache.dart        # NƠI DUY NHẤT có SQL của cache ngoại tuyến (sqflite)
└── state/kho_bai_viet.dart   # ChangeNotifier: trạng thái, lọc, tải, đọc/ghi cache
test/
├── bai_viet_test.dart        # 6 bài: fromJson an toàn kiểu, giữ tiếng Việt
├── dich_vu_api_test.dart     # 18 bài: URL, UTF-8, đủ nhánh lỗi, tác giả, UTF-8 hỏng, đóng client
├── kho_bai_viet_test.dart    # 12 bài: trạng thái, lọc, làm mới, cache, dispose
├── kho_cache_test.dart       # 6 bài: ghi/đọc/xoá/thay thế trên SQLite thật (FFI)
└── widget_test.dart          # 9 bài: 4 trạng thái, lọc, chi tiết, banner cache, làm mới lỗi, Back khi chờ
tools/
├── server_thu_nghiem.js      # máy chủ giả lập (Node) cho kiểm thử bổ sung — không nằm trong APK
├── proxy_noi.js              # proxy CONNECT cục bộ cho riêng máy ảo trên máy này
├── quay_video.ps1            # kịch bản quay video demo
└── do_thoi_luong_mp4.js      # đọc thời lượng MP4 không cần ffprobe
docs/                         # báo cáo, ảnh chụp, log, video
apk/F8_231A290134_release.apk # APK release nộp bài (49.905.908 bytes)
```

Luồng dữ liệu một chiều:

```
UI (main.dart, ListenableBuilder)
        │  đọc trạng thái / gọi tai(), datTuKhoa()
        ▼
KhoBaiViet (ChangeNotifier) ──► KhoCache (sqflite: f8_tin_tuc_cache.db)
        │
        ▼
DichVuApi (http, timeout 15s) ──► https://jsonplaceholder.typicode.com
```

## Cách chạy

```bash
flutter pub get
flutter run                     # debug trên máy ảo/máy thật
flutter test                    # 51 bài
flutter build apk --release     # build/app/outputs/flutter-apk/app-release.apk
```

Bản release dùng đúng API mặc định `https://jsonplaceholder.typicode.com`. Khi cần thử các
nhánh lỗi hiếm (404, 503, 403, JSON hỏng, đứt kết nối, quá hạn chờ) hoặc dữ liệu tiếng Việt, ta
build **APK debug harness** trỏ vào máy chủ Node cục bộ (không đưa vào repo vì nặng ~171 MB):

```bash
node tools/server_thu_nghiem.js 8765
flutter build apk --debug --dart-define=API_GOC=http://10.0.2.2:8765
```

## Bảng 10 tình huống kiểm thử (kết quả thật)

| # | Tình huống | Kết quả thật | Ảnh minh chứng |
|---|---|---|---|
| 1 | Mở app lần đầu, mạng tốt | Vòng xoay “Đang tải bài viết…” rồi ra danh sách 30 bài thật | `01_mo_dau_dang_tai.png`, `02_danh_sach_30_bai.png` |
| 2 | Bật chế độ máy bay rồi mở app (đã xoá dữ liệu) | Báo “Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.” + nút Thử lại | `03_may_bay_loi.png`, `27_release_lap_lai_may_bay.png` |
| 3 | Bấm Thử lại sau khi bật lại mạng | Danh sách 30 bài hiện ra bình thường | `04_thu_lai_thanh_cong.png`, `28_release_lap_lai_thu_lai.png` |
| 4 | Kéo xuống để làm mới | Vòng xoay ở trên, danh sách cũ vẫn thấy | `05_keo_lam_moi.png` |
| 5 | Mất mạng giữa lúc kéo làm mới | Danh sách cũ còn nguyên + SnackBar báo lỗi, biểu tượng máy bay | `06_snackbar_loi_lam_moi.png` |
| 6 | Gõ từ khóa vào ô lọc (khi đang bật máy bay) | Lọc ngay tại máy: “qui est” → 1/30 bài; “qui estzzz” → khối rỗng, không gọi thêm mạng | `07_loc_tu_khoa.png`, `08_loc_khong_khop.png` |
| 7 | Bấm một bài → màn hình chi tiết | “Đang lấy thông tin tác giả…” rồi hiện Leanne Graham · Sincere@april.biz | `09_chi_tiet_dang_tai.png`, `10_chi_tiet_tac_gia.png` |
| 8 | Bấm Back ngay khi đang tải chi tiết | Về danh sách, không crash, logcat 0 dòng FATAL/setState-after-dispose | `11_back_khi_dang_tai.png`, `12_sau_khi_back.png`, `logcat_back_khong_crash.txt` |
| 9 | Dữ liệu tiếng Việt / ký tự đặc biệt | Hiển thị đúng dấu, emoji, `<b>` là chữ thường; tác giả Trần Thị Bích Ngọc | `13_tieng_viet_danh_sach.png`, `14_tieng_viet_chi_tiet.png` (debug harness) |
| 10 | Cài APK release rồi lặp lại ca 1–7 | Cài mới, chạy lại từ đầu: giống hệt các ca 1–7 ở bộ ảnh release | `26_release_lap_lai_danh_sach.png` … `28_…png` |

Ghi chú minh bạch: **ca 1–8 và 10 chạy trên APK release với API thật**; **ca 9** và các ca lỗi
bổ sung chạy trên **bản debug harness** với máy chủ Node cục bộ, vì `jsonplaceholder.typicode.com`
chỉ trả dữ liệu Latinh mẫu và không có mã 404/5xx. Không có mã nguồn nào của app bị sửa riêng cho
máy chủ thử nghiệm — chỉ đổi gốc URL lúc build debug bằng `--dart-define=API_GOC=...`.

### Kiểm thử bổ sung cho đủ nhánh lỗi (debug harness, máy chủ Node)

| Chế độ máy chủ | Thông điệp hiển thị trên app | Ảnh | Logcat `[F8_231A290134]` |
|---|---|---|---|
| 404 | Không tìm thấy dữ liệu (404) | `17_loi_404.png` | `HTTP 404` |
| 503 | Máy chủ đang lỗi (503). Thử lại sau. | `18_loi_503.png` | `HTTP 503` |
| 403 | Yêu cầu thất bại (mã 403) | `19_loi_403.png` | `HTTP 403` |
| JSON hỏng | Máy chủ trả về dữ liệu không đúng định dạng | `20_json_hong.png` | `HTTP 200` |
| JSON sai dạng (object thay vì mảng) | Máy chủ trả về dữ liệu không đúng định dạng | `21_sai_dang.png` | `HTTP 200` |
| Ngắt kết nối giữa chừng | Lỗi kết nối: Connection closed before full header was received | `22_mat_ket_noi_ngang.png` | `ClientException: ...` |
| Máy chủ trả mảng rỗng | Chưa có bài viết nào. | `23_danh_sach_rong.png` | `HTTP 200` |
| Trễ 17 giây (hạn chờ 15 giây) | Máy chủ phản hồi quá chậm. Thử lại sau. | `24_het_gio_cho.png` | `TimeoutException after 0:00:15` |
| Bật máy bay (SocketException) | Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G. | `25_socket_mat_mang_harness.png` | `SocketException: ... Network is unreachable` |

### Bài nâng cao — cache ngoại tuyến bằng SQLite

- Bảng `bai_viet_cache (id INTEGER PRIMARY KEY, id_tac_gia INTEGER, tieu_de TEXT, noi_dung TEXT, luu_luc TEXT)`
  trong `f8_tin_tuc_cache.db`; mỗi lần tải thành công ghi đè toàn bộ trong một transaction.
- Mở lại app khi mất mạng: đọc cache, hiện banner tím
  “Đang xem dữ liệu đã lưu lúc 24/12/2026 01:32:01 (không có mạng).” — ảnh
  `15_cache_ngoai_tuyen.png`; tắt máy bay, kéo làm mới → banner biến mất —
  `16_cache_co_mang_tro_lai.png`.
- Đã kéo CSDL thật từ máy ảo và kiểm tra: 30 dòng, `luu_luc = 2026-12-23T18:32:01.570777Z` —
  `docs/logs/cache_sqlite_kiemchung.txt`.

## Kết quả kiểm tra

```
$ flutter analyze
Analyzing F8_231A290134...
No issues found!

$ flutter test
00:08 +51: All tests passed!
```

```
$ aapt dump badging apk/F8_231A290134_release.apk
package: name='vn.edu.vhu.ltdd.f8_231a290134' versionCode='1' versionName='1.0.0'
uses-permission: name='android.permission.INTERNET'
uses-permission: name='android.permission.ACCESS_NETWORK_STATE'
application-label:'F8 Tin tức 231A290134'
```

APK release: 49.905.908 bytes, SHA-256
`94B8BBD5716F701361B6100F79EFBEB69C2E0EC57E77C09BC3149BD0F662AF8F`.
Bản release đã được cài trên máy ảo (không có cờ `debuggable`) và gọi API thật thành công.

## Video demo

`docs/F8_231A290134_demo.mp4` — dài **1:50** (110,585 giây, yêu cầu ≤ 2 phút), 3.894.728 bytes
(SHA-256 `83AD727E…0461`), quay liên tục bằng `adb shell screenrecord --size 720x1600
--bit-rate 3000000` trên APK release, không cắt ghép. Diễn biến theo **thời lượng thật của
video** (đọc từ khung hình, bảng đầy đủ ở [`docs/logs/video_timeline.txt`](docs/logs/video_timeline.txt)):
danh sách 30 bài thật, cuộn xuống/ lên → lọc tại máy “qui est” (1/30 bài) → “qui estzzz” (khối
rỗng) → xoá từ khoá (30 bài) → mở bài #2, “Đang lấy thông tin tác giả…” (proxy giữ kết nối 3,5 s)
→ Leanne Graham · Sincere@april.biz → Back → kéo làm mới thành công → bật máy bay (biểu tượng
máy bay từ 42,6 s), kéo làm mới thất bại: giữ danh sách cũ + `SnackBar` báo mất mạng → mở lại app
khi đang bật máy bay: đọc cache SQLite + banner “Đang xem dữ liệu đã lưu lúc 25/12/2026 14:01:48
(không có mạng).” → tắt máy bay, có Wi-Fi, kéo làm mới (proxy giữ kết nối 1,2 s cho vòng xoay)
→ banner biến mất → bật lại máy bay, xoá dữ liệu, mở lần đầu: màn hình lỗi mất mạng + **Thử
lại** → tắt máy bay (màn hình lỗi vẫn giữ nguyên), bấm **Thử lại**: “Đang tải bài viết…” → danh
sách 30 bài hiện ra và giữ tới hết video (110,585 s).

- Mốc **đồng hồ thực lúc quay** (máy chủ) ở [`docs/logs/video_moc_quay.txt`](docs/logs/video_moc_quay.txt);
  máy ảo chạy chậm hơn đồng hồ thực nên hai bộ mốc không trùng nhau — bảng trong báo cáo và
  `video_timeline.txt` luôn dùng **thời lượng video**.
- Kiểm tra thời lượng: [`docs/logs/video_kiemtra.txt`](docs/logs/video_kiemtra.txt);
  trích log proxy của lần quay: [`docs/logs/video_proxy.log`](docs/logs/video_proxy.log).
- Lưu ý minh bạch: video có lúc hiện thanh “ADB Keyboard {ON}” khi gõ phím; banner cache ghi mốc
  `25/12/2026 14:01:48` của lần quay này (khác mốc `24/12/2026 01:32:01` ở ảnh 15 vì khác phiên
  chạy); các đoạn chờ mạng sau khi tắt máy bay là thời gian thật của máy ảo.

## Minh chứng (docs/)

- [`docs/screenshots/`](docs/screenshots) — 28 ảnh chụp thật từ máy ảo (`adb screencap`), đánh số
  theo thứ tự: 01–16, 27–28 là **APK release + API thật** (gồm cả cache SQLite); 13–14, 17–25 là
  **debug harness + máy chủ Node**.
- [`docs/logs/`](docs/logs) — log `flutter analyze` / `flutter test` / build, `aapt dump badging`,
  `dumpsys package` (quyền INTERNET `granted=true`), logcat các nhánh lỗi, logcat Back khi đang
  tải, log proxy CONNECT tới `jsonplaceholder.typicode.com:443`, kết quả kiểm tra SQLite cache,
  kiểm tra thời lượng video (`video_kiemtra.txt`), mốc video theo thời lượng thật
  (`video_timeline.txt`), mốc đồng hồ thực lúc quay (`video_moc_quay.txt`) và trích log proxy của
  lần quay (`video_proxy.log`).
- Báo cáo chi tiết: [`docs/BaoCao_LabF8_231A290134.pdf`](docs/BaoCao_LabF8_231A290134.pdf) /
  [`.docx`](docs/BaoCao_LabF8_231A290134.docx) (nguồn Markdown:
  [`docs/BaoCao_LabF8_231A290134.md`](docs/BaoCao_LabF8_231A290134.md)).

## Ghi chú kỹ thuật về môi trường quay/chụp

- Máy ảo trên máy này bị QEMU từ chối kết nối TCP trực tiếp tới cổng 443 (cổng 80 vẫn thông),
  nên khi thao tác trên máy ảo đã khởi động kèm `-http-proxy http://127.0.0.1:8888` trỏ vào
  proxy CONNECT cục bộ `tools/proxy_noi.js`. Proxy chỉ chuyển tiếp byte; **TLS vẫn bắt tay đầu-cuối
  giữa app và jsonplaceholder**, không cài chứng chỉ, không sửa APK/mã app. Log proxy ghi rõ các
  lần `CONNECT 104.21.59.19:443` / `172.67.167.151:443` từ app release.
- Để chụp trạng thái “đang tải” và thử Back khi đang tải, proxy có tham số tạm hoãn mở kết nối
  `/__tre?ms=...` (chỉ ảnh hưởng thời gian, không đổi dữ liệu): video dùng 3,5 giây cho lần lấy
  tác giả ở màn chi tiết (21,0–25,4 s) và 1,2 giây cho lần kéo làm mới danh sách cache
  (72,4–76,2 s). Máy chủ Node cũng có `treBai`, `treTacGia` cho cùng mục đích.
- Log `debugPrint('[F8_231A290134] ...')` chỉ chạy trong `kDebugMode`; bản release không in log
  và không thay đổi hành vi.

## CREDITS

Xem [`CREDITS.md`](CREDITS.md).

# CREDITS — Lab F8 (231A290134)

## Tác giả

- **Nguyễn Việt Quang** — MSSV 231A290134 — môn INT4211 (Lập trình thiết bị di động),
  Trường Đại học Văn Hiến.
- Toàn bộ mã nguồn Dart, bố cục giao diện, nội dung báo cáo, kịch bản quay video
  (`tools/quay_video.ps1`) và ba công cụ Node trong `tools/` (`server_thu_nghiem.js`,
  `proxy_noi.js`, `do_thoi_luong_mp4.js`) do tác giả viết cho bài thực hành Lab F8.

## Thư viện và công cụ

| Thành phần | Phiên bản | Dùng để |
|---|---|---|
| Flutter | 3.47.3 (stable) | Khung ứng dụng, Material 3 |
| Dart | 3.13.3 | Ngôn ngữ |
| `http` | 1.7.0 | Gọi API GET, timeout, bắt `ClientException` |
| `sqflite` | 2.4.8 | Bài nâng cao: cache ngoại tuyến bằng SQLite |
| `path` | 1.9.1 | Ghép đường dẫn tệp CSDL |
| `cupertino_icons` | 1.0.9 | Bộ icon mặc định của Flutter |
| `sqflite_common_ffi` | 2.4.8 (dev) | Chạy SQLite thật trong `flutter test` trên máy tính |
| `flutter_lints` | 6.0.0 (dev) | Bộ quy tắc phân tích tĩnh |
| Android SDK / ADB | build-tools 36.0.0, platform-tools | Máy ảo Pixel 6 API 34, chụp ảnh, quay video, logcat |
| Node.js | có sẵn trên máy | Ba công cụ trong `tools/`: máy chủ thử nghiệm, proxy CONNECT, đo thời lượng MP4 (không nằm trong APK) |
| Pandoc + Microsoft Word COM | Pandoc 3.14, Word 16.0 | Sinh báo cáo DOCX/PDF từ nguồn Markdown |

## Dữ liệu và hình ảnh

- API công khai `https://jsonplaceholder.typicode.com` (`/posts?_limit=30`, `/users/{id}`) —
  dữ liệu mẫu Latinh, không cần khoá. APK release trong repo gọi đúng API này.
- Ảnh trong `docs/screenshots/` do tác giả chụp trực tiếp từ máy ảo bằng `adb shell screencap`,
  không chỉnh sửa nội dung. Ảnh 13–14 và 17–25 dùng dữ liệu tiếng Việt/thanh lỗi do máy chủ
  Node `tools/server_thu_nghiem.js` cung cấp (chạy trên bản debug harness), đã ghi chú rõ trong
  README và báo cáo.
- Video `docs/F8_231A290134_demo.mp4` quay liên tục bằng `adb shell screenrecord` trên APK
  release, không cắt ghép; dài 1:50 (110,585 giây, 3.894.728 bytes).
- Không sử dụng hình ảnh, âm thanh hay phông chữ bên ngoài. Giao diện chỉ dùng bộ icon Material
  đi kèm Flutter.

## Công cụ hỗ trợ môi trường (không phải mã ứng dụng)

- `tools/proxy_noi.js`: proxy CONNECT cục bộ chỉ để máy ảo trên máy này vượt qua lỗi QEMU từ
  chối TCP cổng 443; TLS vẫn đầu-cuối, không can thiệp nội dung, không sửa APK.
- `tools/server_thu_nghiem.js`: máy chủ giả lập các mã 404/503/403/JSON hỏng/đứt kết nối/độ trễ
  để kiểm chứng các nhánh lỗi mà `jsonplaceholder.typicode.com` không tạo ra được.
- `tools/quay_video.ps1`, `tools/do_thoi_luong_mp4.js`: kịch bản quay video và đọc thời lượng MP4.

## Tham khảo

- File hướng dẫn `Lab_F8_HuongDanThucHanh.docx` do giảng viên cung cấp.
- Tài liệu chính thức: Flutter API reference (`ChangeNotifier`, `ListenableBuilder`,
  `RefreshIndicator`, `FutureBuilder`), gói `http`, gói `sqflite`.
- Báo cáo và README Lab F7 của cùng tác giả được dùng làm khuôn trình bày.

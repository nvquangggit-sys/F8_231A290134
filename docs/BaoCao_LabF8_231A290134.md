---
title: "BÁO CÁO THỰC HÀNH LAB F8"
subtitle: "Đọc API, quản lý trạng thái, build APK release"
author: "Nguyễn Việt Quang — MSSV 231A290134"
date: "Tháng 12 năm 2026"
lang: vi-VN
---

::: {align=center}
**TRƯỜNG ĐẠI HỌC VĂN HIẾN · KHOA CÔNG NGHỆ THÔNG TIN**

**BÁO CÁO THỰC HÀNH LAB F8**

**Đọc API, quản lý trạng thái, build APK release**

*Ứng dụng “Bài viết – 231A290134”: danh sách 30 bài từ jsonplaceholder, lọc tại máy, kéo làm mới, chi tiết tác giả, cache ngoại tuyến SQLite*

Họ và tên: **Nguyễn Việt Quang** — MSSV: **231A290134**

Lớp: **CNTT – Lập trình thiết bị di động** — Môn: **INT4211**

Flutter 3.47.3 (stable) · Dart 3.13.3 · Material 3 · http 1.7.0 · sqflite 2.4.8

Máy kiểm thử: Pixel 6 API 34 — Android 14 — x86_64 — 1080 × 2400 — 420 dpi

**Tháng 12 năm 2026**
:::

\newpage

# Nội dung báo cáo

1. Checkpoint — đối chiếu yêu cầu đề bài với bài làm
2. Kiến trúc và luồng dữ liệu
3. Tầng mạng `DichVuApi` — nơi duy nhất chứa URL và giải mã JSON
4. Bốn trạng thái và `KhoBaiViet` (`ChangeNotifier` + `ListenableBuilder`)
5. Kéo để làm mới, giữ danh sách cũ khi thất bại
6. Màn hình chi tiết — `FutureBuilder` gọi API thứ hai
7. Bài nâng cao — cache ngoại tuyến bằng SQLite (sqflite)
8. Build APK release, quyền INTERNET và kiểm chứng cài đặt
9. Kiểm thử tự động và bảng 10 tình huống kiểm thử
10. Kiểm thử bổ sung các nhánh lỗi bằng debug harness
11. Minh chứng ảnh chụp màn hình
12. Video demo
13. Ghi chú minh bạch về môi trường và phạm vi kiểm thử
14. Kết luận

Phụ lục A — Lệnh build, chạy, kiểm thử

Phụ lục B — Danh mục minh chứng

\newpage

# Checkpoint — đối chiếu yêu cầu đề bài với bài làm

Bảng dưới đối chiếu 8 mục thang điểm của Lab F8 với phần đã làm và minh chứng tương ứng.
Mọi minh chứng (ảnh, log, video, APK release) đều nằm trong repo.

| # | Yêu cầu (thang điểm) | Đã làm | Minh chứng |
|---|---|---|---|
| 1 | Lớp `DichVuApi` riêng, màn hình không chứa URL nào (1,5 đ) | `lib/data/dich_vu_api.dart` là nơi duy nhất có URL gốc, đường dẫn `/posts`, `/users/{id}` và `jsonDecode`/`utf8.decode`; `main.dart`, `kho_bai_viet.dart` chỉ gọi `layDanhSach()` / `layTacGia(id)`. | Mục 3; `dich_vu_api_test.dart` (18 bài); cấu trúc mã nguồn ở Mục 2 |
| 2 | Bắt đủ: mất mạng / quá hạn chờ / 404 / 5xx, mỗi loại một thông điệp riêng (1,5 đ) | `on SocketException`, `TimeoutException`, `http.ClientException`, `if (statusCode == 404)`, `>= 500`, HTTP khác, JSON/UTF-8 hỏng — mỗi nhánh một câu tiếng Việt riêng. | Mục 3 và Mục 10; Hình 17–25; `logcat_harness_loi.txt`; `dich_vu_api_test.dart` |
| 3 | Đủ bốn trạng thái chờ / lỗi / rỗng / có dữ liệu (1,0 đ) | Enum `TrangThai { banDau, dangTai, xong, loi }`; giao diện có vòng xoay “Đang tải bài viết…”, khối lỗi + nút Thử lại, khối rỗng (2 câu theo ngữ cảnh), danh sách. | Hình 1–2, 3, 23; `widget_test.dart` (9 bài) |
| 4 | `ChangeNotifier` + `ListenableBuilder` cho danh sách chính (1,5 đ) | `KhoBaiViet extends ChangeNotifier`; `ManDanhSach` bọc đúng phần `body` bằng `ListenableBuilder`; lọc và tải nằm trong kho. | Mục 4; `kho_bai_viet_test.dart` (12 bài) |
| 5 | Kéo để làm mới, giữ dữ liệu cũ khi làm mới thất bại (1,0 đ) | `RefreshIndicator` gọi `tai(lamMoi: true)`; khi lỗi và đã có dữ liệu thì giữ nguyên danh sách, hiện `SnackBar` kèm Thử lại. | Hình 5–6; `widget_test.dart`; `kho_bai_viet_test.dart` |
| 6 | Màn hình chi tiết gọi thêm API, dùng `FutureBuilder` đúng cách (1,0 đ) | `ManChiTiet` tạo `_tacGia = _api.layTacGia(...)` một lần trong `initState`, truyền vào `FutureBuilder<TacGia>`; có nhánh chờ / lỗi / có dữ liệu; Back khi đang tải không crash. | Hình 9–12; `logcat_back_khong_crash.txt` |
| 7 | APK release cài được VÀ gọi được mạng (quyền INTERNET) (1,5 đ) | `INTERNET` khai báo trong `AndroidManifest.xml` (main); APK release 49.905.908 bytes cài trên máy ảo, gọi API thật, không `debuggable`. | Mục 8; Hình 1–12, 15–16, 26–28; `aapt_badging_release.txt`, `dumpsys_package_release.txt`, `proxy_noi.log` |
| 8 | Nâng cao: lưu bản sao ngoại tuyến bằng sqflite (1,0 đ) | `lib/data/kho_cache.dart` + bảng `bai_viet_cache` (`f8_tin_tuc_cache.db`); ghi sau mỗi lần tải; đọc khi mở app mất mạng, hiện banner “Đang xem dữ liệu đã lưu lúc … (không có mạng).”; tắt banner khi có mạng. | Hình 15–16; `cache_sqlite_kiemchung.txt`; `kho_cache_test.dart`; `kho_bai_viet_test.dart` |

**Sản phẩm bắt buộc:** repo nguồn (thư mục này), APK release (`apk/F8_231A290134_release.apk`),
báo cáo Word/PDF (tệp này), video 1 phút 50 giây (`docs/F8_231A290134_demo.mp4`).

**Vài điểm khác mã mẫu trong hướng dẫn:**

- Tách `kho_cache.dart` (SQL chỉ ở một chỗ); `kho_bai_viet.dart` không chứa SQL.
- `--dart-define=API_GOC` chỉ để build debug harness; bản release dùng đúng API thật
  `https://jsonplaceholder.typicode.com`.
- `debugPrint('[F8_231A290134] ...')` chỉ chạy khi `kDebugMode`; bản release không in log,
  hành vi không đổi.

\newpage

# 2. Kiến trúc và luồng dữ liệu

## 2.1. Mục tiêu bài lab

Lab F8 gom ba việc của một ứng dụng client thật: (1) gọi API qua mạng bằng gói `http`, dựng URL
an toàn, đặt hạn chờ và phân loại lỗi; (2) quản lý trạng thái bằng `ChangeNotifier` để nhiều màn
hình dùng chung dữ liệu; (3) đóng gói APK release cài được và gọi được mạng. Sản phẩm là app
**“Bài viết – 231A290134”** với hai màn hình: danh sách và chi tiết.

## 2.2. Cấu trúc tệp

```
lib/
├── main.dart                 # ManDanhSach, ManChiTiet, các khối trạng thái, banner cache
├── models/bai_viet.dart      # BaiViet, TacGia — fromJson an toàn kiểu
├── data/
│   ├── dich_vu_api.dart      # URL + http + utf8.decode + jsonDecode + phân loại lỗi
│   └── kho_cache.dart        # SQLite: bảng bai_viet_cache, ghi/đọc/xoá
└── state/kho_bai_viet.dart   # ChangeNotifier: trạng thái, lọc, tải, đọc/ghi cache
test/                         # 51 bài kiểm thử (5 tệp)
android/app/src/main/AndroidManifest.xml   # INTERNET + ACCESS_NETWORK_STATE + nhãn app
tools/                        # server_thu_nghiem.js, proxy_noi.js, quay_video.ps1, đo MP4
```

## 2.3. Luồng dữ liệu một chiều

```
ManDanhSach (ListenableBuilder)
      │ đọc: trangThai, danhSach (đã lọc), loi, dungCache, thoiDiemLuu
      │ gọi: tai(), tai(lamMoi: true), datTuKhoa(), xoaLoi()
      ▼
KhoBaiViet (ChangeNotifier) ──────► KhoCache (sqflite)
      │   ghi sau khi tải thành công
      │   đọc khi tải lần đầu thất bại và chưa có dữ liệu trong bộ nhớ
      ▼
DichVuApi (http.Client, hạn chờ 15 giây)
      │  GET /posts?_limit=30
      │  GET /users/{id}   (từ ManChiTiet)
      ▼
https://jsonplaceholder.typicode.com
```

`ManDanhSach` sở hữu `KhoBaiViet` trong `State` (nếu không được truyền kho giả từ test), gọi
`_kho.tai()` một lần trong `initState` và `dispose()` kho khi màn hình bị huỷ. Màn hình chi tiết
tự tạo `DichVuApi` riêng trong `initState` để gọi API thứ hai.

# 3. Tầng mạng `DichVuApi` — nơi duy nhất chứa URL và giải mã JSON

## 3.1. Dựng URL an toàn và hạn chờ

```dart
static const String _gocMacDinh = 'https://jsonplaceholder.typicode.com';
static const String _gocTuMoiTruong =
    String.fromEnvironment('API_GOC', defaultValue: _gocMacDinh);
static const Duration _hanChoMacDinh = Duration(seconds: 15);

Future<List<BaiViet>> layDanhSach({int soLuong = 30}) async {
  final uri = Uri.parse('$_goc/posts').replace(
    queryParameters: {'_limit': '$soLuong'},
  );
  final body = await _get(uri);
  final ds = _giaiMaJson(body, 'Máy chủ trả về dữ liệu không đúng định dạng');
  if (ds is! List) {
    throw const LoiMang('Máy chủ trả về dữ liệu không đúng định dạng');
  }
  return ds.whereType<Map<String, dynamic>>().map(BaiViet.fromJson).toList();
}
```

`Uri.parse(...).replace(queryParameters: ...)` tự mã hoá dấu cách và ký tự tiếng Việt thay vì
nối chuỗi tay. Mọi lời gọi đều đi qua `_get`, nơi đặt `.timeout(_hanCho)` và kiểm tra mã trạng
thái. Không có tệp nào khác trong `lib/` chứa chuỗi `jsonplaceholder.typicode.com` hay
`jsonDecode`.

## 3.2. Phân loại lỗi — mỗi nhánh một thông điệp

```dart
try {
  res = await _client.get(uri).timeout(_hanCho);
} on SocketException catch (e) {
  if (kDebugMode) debugPrint('[F8_231A290134] SocketException: $e');
  throw const LoiMang('Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.');
} on TimeoutException catch (e) {
  if (kDebugMode) debugPrint('[F8_231A290134] TimeoutException: $e');
  throw const LoiMang('Máy chủ phản hồi quá chậm. Thử lại sau.');
} on http.ClientException catch (e) {
  if (kDebugMode) debugPrint('[F8_231A290134] ClientException: $e');
  throw LoiMang('Lỗi kết nối: ${e.message}');
}
if (res.statusCode == 404) {
  throw const LoiMang('Không tìm thấy dữ liệu (404)');
}
if (res.statusCode >= 500) {
  throw LoiMang('Máy chủ đang lỗi (${res.statusCode}). Thử lại sau.');
}
if (res.statusCode != 200) {
  throw LoiMang('Yêu cầu thất bại (mã ${res.statusCode})');
}
try {
  return utf8.decode(res.bodyBytes);
} on FormatException {
  throw const LoiMang('Dữ liệu máy chủ trả về không đúng UTF-8');
}
```

Bảng đối chiếu nhánh lỗi và thông điệp người dùng thấy:

| Nhánh | Kích hoạt | Thông điệp hiển thị |
|---|---|---|
| `SocketException` | Mất mạng, máy bay, DNS lỗi | Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G. |
| `TimeoutException` | Máy chủ không trả lời trong 15 giây | Máy chủ phản hồi quá chậm. Thử lại sau. |
| `http.ClientException` | Kết nối bị đóng giữa chừng | Lỗi kết nối: \<mô tả của gói http\> |
| HTTP 404 | Không tìm thấy tài nguyên | Không tìm thấy dữ liệu (404) |
| HTTP 5xx | Máy chủ lỗi (500, 503…) | Máy chủ đang lỗi (503). Thử lại sau. |
| HTTP khác | 403, 401… | Yêu cầu thất bại (mã 403) |
| JSON hỏng | `jsonDecode` ném `FormatException` | Máy chủ trả về dữ liệu không đúng định dạng |
| JSON sai dạng | Trả về object thay vì mảng | Máy chủ trả về dữ liệu không đúng định dạng |
| UTF-8 hỏng | `utf8.decode` ném `FormatException` | Dữ liệu máy chủ trả về không đúng UTF-8 |

## 3.3. Vì sao dùng `utf8.decode(res.bodyBytes)`

Gói `http` giải mã `res.body` theo `charset` trong header; nhiều máy chủ không ghi hoặc ghi sai,
khiến tiếng Việt thành “Tiá»ng Viá»t”. `utf8.decode(res.bodyBytes)` luôn đọc đúng byte UTF-8.
Máy chủ thử nghiệm cố tình trả `Content-Type: application/json` **không có charset** để kiểm
chứng: Hình 13–14 hiển thị đúng “Trần Thị Bích Ngọc”, “Cà phê sữa & bánh mì – “đặc biệt” 🎉”.

## 3.4. Model `BaiViet`, `TacGia` không tin kiểu máy chủ

`BaiViet.fromJson` dùng `_soNguyen` nhận `int`, `num`, `String` hoặc `null` đều ra `int`;
`_chuoi` nhận chuỗi/số/null, trim và có giá trị mặc định (`'(không có tiêu đề)'`, `''`,
`'Ẩn danh'`). Nhờ vậy máy chủ đổi `id` thành chuỗi `"1"` hay bỏ trường `name` cũng không crash.
`test/bai_viet_test.dart` có 6 bài cho các tình huống này, gồm cả giữ nguyên tiếng Việt và emoji.

## 3.5. Log chỉ trong debug

Khi `kDebugMode`, mỗi lần gọi in `[F8_231A290134] GET <url>`, `HTTP <mã> <url>`, hoặc tên loại
lỗi kèm mô tả gốc (`SocketException`, `TimeoutException`, `ClientException`). Bản release không
có các dòng này; logcat của máy chủ thử nghiệm (Phụ lục B) là bằng chứng cho từng nhánh.

# 4. Bốn trạng thái và `KhoBaiViet` (`ChangeNotifier` + `ListenableBuilder`)

## 4.1. Vì sao không dùng `setState`

`setState` chỉ vẽ lại widget chứa nó; khi nhiều màn hình cần biết “đang tải chưa / có lỗi gì /
danh sách nào” thì phải truyền cờ qua nhiều tầng (prop drilling) và dữ liệu dính vào giao diện,
khó unit test. `ChangeNotifier` tách dữ liệu ra lớp Dart thuần `KhoBaiViet`; ai cần thì nghe.
`ListenableBuilder` đặt trong `body` của `Scaffold`, nên `AppBar` và phần còn lại không bị vẽ
lại khi kho báo thay đổi.

## 4.2. Trạng thái và các trường của kho

```dart
enum TrangThai { banDau, dangTai, xong, loi }

class KhoBaiViet extends ChangeNotifier {
  TrangThai _trangThai = TrangThai.banDau;
  List<BaiViet> _tatCa = const [];
  String _loi = '';
  String _tuKhoa = '';
  bool _dangCho = false;   // chặn hai lần tải chồng nhau
  bool _daDong = false;    // chặn notifyListeners sau dispose
  bool _dungCache = false; // đang hiển thị bản sao SQLite
  DateTime? _thoiDiemLuu;

  List<BaiViet> get danhSach { /* lọc theo tieuDe/noiDung, không gọi API */ }
}
```

- `banDau` / `dangTai` → giao diện hiện vòng xoay + “Đang tải bài viết…”.
- `loi` → khối lỗi (icon wifi_off, thông điệp, nút **Thử lại** gọi `_kho.tai`).
- `xong` + `danhSach` rỗng → khối rỗng: “Chưa có bài viết nào.” nếu không có từ khoá, hoặc
  “Không có bài viết nào khớp từ khóa.” nếu đang lọc.
- `xong` + có dữ liệu → `ListView.separated`: số thứ tự trong `CircleAvatar`, tiêu đề tối đa 2
  dòng, trích đoạn nội dung 2 dòng, mũi tên sang chi tiết; thanh thông tin
  “Tổng 30 bài viết” hoặc “Khớp 1 / 30 bài viết”.

## 4.3. Tải dữ liệu, lọc tại máy, và an toàn khi huỷ

`tai({bool lamMoi = false})`: nếu `_dangCho` thì bỏ qua; nếu không phải làm mới thì chuyển
`dangTai` và báo người nghe. Khi API trả về: cập nhật `_tatCa`, xoá lỗi, tắt cờ cache, chuyển
`xong`, rồi ghi cache SQLite trong `try/catch` riêng để lỗi cache không làm hỏng kết quả mạng.
Khi bắt `LoiMang` (hoặc lỗi không lường trước): gọi `_xuLyLoi`.

Lọc làm ngay trong kho: `_tuKhoa.trim().toLowerCase()` so với `tieuDe` và `noiDung` đã
`toLowerCase()`; không có lời gọi mạng nào. Vì vậy khi đang bật chế độ máy bay, gõ từ khoá vẫn
lọc được (Hình 7–8). Mọi chỗ dùng `context` sau `await` đều đi sau kiểm tra `mounted`; kho kiểm
tra `_daDong` trước khi `notifyListeners()`, nên bấm Back giữa lúc tải không gây
`setState after dispose`.

# 5. Kéo để làm mới, giữ danh sách cũ khi thất bại

`RefreshIndicator` bọc `ListView.separated`, `physics: AlwaysScrollableScrollPhysics()` để vẫn
kéo được khi danh sách ngắn:

```dart
RefreshIndicator(
  onRefresh: () => _kho.tai(lamMoi: true),
  child: ListView.separated(...),
)
```

Khi `lamMoi: true`, kho **không** chuyển về `dangTai` và không xoá `_tatCa`, nên danh sách cũ
vẫn nằm nguyên dưới vòng xoay của `RefreshIndicator` (Hình 5). Nếu lời gọi thất bại trong lúc
đã có dữ liệu, `_xuLyLoi` giữ `_tatCa`, đặt `_trangThai = xong`; `ManDanhSach` nghe kho, thấy
`loi.isNotEmpty && danhSach.isNotEmpty && !dungCache && mounted` thì hiện `SnackBar` kèm
`SnackBarAction(label: 'Thử lại', onPressed: () => _kho.tai(lamMoi: true))` (Hình 6). Nếu đang
hiển thị cache (banner đã báo lỗi thường trực) thì bỏ qua `SnackBar` để không báo trùng.

# 6. Màn hình chi tiết — `FutureBuilder` gọi API thứ hai

```dart
class _ManChiTietState extends State<ManChiTiet> {
  late final DichVuApi _api;
  late final Future<TacGia> _tacGia;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? DichVuApi();
    _tacGia = _api.layTacGia(widget.baiViet.idTacGia); // tạo MỘT lần
  }

  @override
  void dispose() { _api.dong(); super.dispose(); }
}
```

Future được tạo trong `initState`, không phải trong `build`; nếu viết `future: _api.layTacGia(...)`
trong `build` thì mỗi lần vẽ lại (bàn phím, xoay màn hình, SnackBar) sẽ gọi mạng thêm lần nữa.
`FutureBuilder<TacGia>` có ba nhánh: `waiting` → vòng xoay nhỏ + “Đang lấy thông tin tác giả…”;
`hasError` → “Không lấy được tác giả: \<lỗi\>” (màu lỗi, không crash); có dữ liệu → avatar, tên
tác giả in đậm, email. Phần dưới hiển thị mã bài, mã tác giả, tiêu đề và toàn bộ nội dung.

Vì `ManChiTiet` là `StatefulWidget` và không dùng `setState` sau `await`, việc người dùng bấm
Back ngay khi request tác giả còn treo chỉ đơn giản huỷ State và đóng `http.Client`; `FutureBuilder`
không còn gắn vào cây nên không có lỗi. Logcat khi thử với độ trễ 3,5 giây có **0** dòng
`FATAL EXCEPTION` / `setState() called after dispose` (`docs/logs/logcat_back_khong_crash.txt`).

# 7. Bài nâng cao — cache ngoại tuyến bằng SQLite (sqflite)

## 7.1. Thiết kế

`lib/data/kho_cache.dart` là nơi duy nhất chứa SQL của cache. Cơ sở dữ liệu
`f8_tin_tuc_cache.db` trong thư mục `databases/` của app có bảng:

```sql
CREATE TABLE bai_viet_cache (
  id INTEGER PRIMARY KEY,
  id_tac_gia INTEGER NOT NULL,
  tieu_de TEXT NOT NULL,
  noi_dung TEXT NOT NULL,
  luu_luc TEXT NOT NULL
)
```

- `luu(ds, luc)`: mở transaction, `DELETE` toàn bộ bảng rồi chèn batch danh sách mới kèm
  `luu_luc` (ISO-8601 UTC). Transaction bảo đảm người đọc không bao giờ thấy danh sách dở dang.
- `doc()`: `query(orderBy: 'id ASC')`; trả `DuLieuCache(danhSach, luuLuc)`; thời điểm lưu lấy từ
  dòng đầu và đổi về giờ máy (`toLocal()`).
- `xoa()`, `dong()`: xoá bảng / đóng kết nối.

## 7.2. Luồng xử lý trong `KhoBaiViet`

1. Mỗi lần tải thành công (kể cả kéo làm mới), sau khi cập nhật bộ nhớ, kho gọi
   `_cache.luu(kq, DateTime.now())`; lỗi ghi cache chỉ được log trong debug, không ảnh hưởng
   danh sách vừa tải.
2. Khi tải thất bại (`_xuLyLoi`): nếu trong bộ nhớ **chưa có dữ liệu** (`_tatCa.isEmpty`), kho thử
   `_cache.doc()`. Nếu có bản sao: đặt `_tatCa`, `_thoiDiemLuu`, `_dungCache = true`,
   `_trangThai = xong` → giao diện hiện danh sách kèm banner tím
   “Đang xem dữ liệu đã lưu lúc dd/MM/yyyy HH:mm:ss (không có mạng).” và **không** hiện SnackBar.
3. Nếu đã có dữ liệu trong bộ nhớ (ví dụ đang xem danh sách rồi kéo làm mới lúc mất mạng), kho
   giữ danh sách hiện tại và chỉ báo `SnackBar`; không đọc cache đè lên dữ liệu mới hơn.
4. Khi mạng trở lại và tải thành công: `_dungCache = false`, `_thoiDiemLuu = null` → banner biến
   mất, cache được ghi đè bằng dữ liệu mới.

## 7.3. Kiểm chứng trên máy ảo

- Ảnh Hình 15: bật máy bay (biểu tượng máy bay trên thanh trạng thái), force-stop rồi mở lại
  app: danh sách 30 bài cũ vẫn còn, banner ghi “Đang xem dữ liệu đã lưu lúc 24/12/2026 01:32:01
  (không có mạng).”.
- Ảnh Hình 16: tắt máy bay, kéo làm mới thành công: banner mất, thanh trạng thái trở lại Wi-Fi.
- `adb root` rồi kéo `/data/data/vn.edu.vhu.ltdd.f8_231a290134/databases/f8_tin_tuc_cache.db` ra
  kiểm tra bằng `sqlite3`: bảng đúng schema, **30 dòng**, `luu_luc = 2026-12-23T18:32:01.570777Z`
  (giờ máy ảo UTC+7 là 01:32:01 ngày 24/12) — xem `docs/logs/cache_sqlite_kiemchung.txt`.
- `test/kho_cache_test.dart` (6 bài) chạy trên SQLite thật qua `sqflite_common_ffi`: ghi/đọc
  đúng, ghi đè thay thế toàn bộ, xoá, đọc rỗng trả `luuLuc == null`, giữ tiếng Việt.
  `test/kho_bai_viet_test.dart` kiểm tra luồng đọc cache khi lỗi, không đọc cache đè khi đã có
  dữ liệu, tắt cờ cache khi mạng trở lại, và cache lỗi không làm hỏng kết quả mạng.

# 8. Build APK release, quyền INTERNET và kiểm chứng cài đặt

## 8.1. Manifest chính

`android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
<application android:label="F8 Tin tức 231A290134" ...>
```

Flutter đặt sẵn quyền `INTERNET` trong manifest **debug/profile** nhưng không có trong manifest
**main**; thiếu dòng trong `src/main` thì bản release cài được nhưng mọi lời gọi mạng ném
`SocketException` (đúng lỗi “Debug chạy, release không gọi được mạng” trong hướng dẫn). Bài này
khai báo tường minh trong `src/main` và đã kiểm chứng bằng `aapt` lẫn chạy thật.

## 8.2. Kết quả build và thông tin APK

```
$ flutter build apk --release
Running Gradle task 'assembleRelease'...                           45.5s
√ Built build\app\outputs\flutter-apk\app-release.apk (47.6MB)

$ aapt dump badging apk/F8_231A290134_release.apk
package: name='vn.edu.vhu.ltdd.f8_231a290134' versionCode='1' versionName='1.0.0'
uses-permission: name='android.permission.INTERNET'
uses-permission: name='android.permission.ACCESS_NETWORK_STATE'
application-label:'F8 Tin tức 231A290134'
```

- Kích thước: **49.905.908 bytes** (47,6 MB); SHA-256:
  `94B8BBD5716F701361B6100F79EFBEB69C2E0EC57E77C09BC3149BD0F662AF8F`.
- `aapt dump xmltree ... AndroidManifest.xml` xác nhận `android.permission.INTERNET` và
  `android.permission.ACCESS_NETWORK_STATE` có trong APK; không có thuộc tính `debuggable`
  (`docs/logs/android_manifest_release.txt`, `docs/logs/aapt_badging_release.txt`).
- `adb install apk/F8_231A290134_release.apk` → `Success`; `dumpsys package` ghi
  `android.permission.INTERNET: granted=true`, `versionName=1.0.0`, không có cờ debug
  (`docs/logs/dumpsys_package_release.txt`).

## 8.3. Bằng chứng bản release gọi mạng thật

- Sau khi cài mới và `pm clear`, mở app: danh sách 30 bài với tiêu đề Latinh của
  jsonplaceholder (“sunt aut facere repellat provident…”, “qui est esse”…) hiện ra (Hình 1–2).
- Màn hình chi tiết bài #1 gọi `/users/1` và hiện “Leanne Graham · Sincere@april.biz”
  (Hình 9–10).
- Log proxy (chỉ là đường truyền của máy ảo trên máy này, xem Mục 13) ghi các lần
  `CONNECT 104.21.59.19:443` / `172.67.167.151:443` (IP của jsonplaceholder.typicode.com) từ
  tiến trình app release trong suốt các lần chụp ảnh và video.
- Khi bật máy bay (hoặc rút mạng) và xoá dữ liệu, app hiện đúng thông điệp mất mạng; tắt máy
  bay, bấm **Thử lại** thì danh sách xuất hiện (Hình 3–4, 26–28). Đây là bằng chứng quyền
  `INTERNET` hoạt động trong bản release.

# 9. Kiểm thử tự động và bảng 10 tình huống kiểm thử

## 9.1. `flutter analyze` và `flutter test`

```
$ flutter analyze
Analyzing F8_231A290134...
No issues found! (ran in 9.0s)

$ flutter test
00:08 +51: All tests passed!
```

51 bài chia theo tệp: `bai_viet_test.dart` (6), `dich_vu_api_test.dart` (18),
`kho_cache_test.dart` (6), `kho_bai_viet_test.dart` (12), `widget_test.dart` (9). Trong đó:

- `dich_vu_api_test.dart` dùng `MockClient` kiểm tra URL có `_limit=30`, giải mã UTF-8 khi
  header không ghi charset, `SocketException`, `TimeoutException`, `ClientException`, 404, 500,
  503, 403, JSON hỏng, JSON sai dạng, **UTF-8 hỏng** (không lọt `FormatException`),
  `layTacGia` thành công/lỗi, và `dong()` đóng client (`MockClient` đánh dấu `daDong`). Log
  `[F8_231A290134]` xuất hiện trong `flutter_test.txt` chứng minh đúng nhánh được gọi.
- `kho_bai_viet_test.dart` kiểm tra trạng thái ban đầu/đang tải/xong/lỗi, lọc không gọi API,
  kéo làm mới giữ dữ liệu cũ, SnackBar/lỗi được xoá, cache fallback, tắt cờ cache khi mạng trở
  lại, `dispose` giữa lúc tải không gọi `notifyListeners`.
- `widget_test.dart` dùng `_CacheGia` kế thừa `KhoCache` (không đụng SQLite thật trong vòng async
  giả của Flutter) để kiểm tra giao diện: dang_tai, danh sách + lọc, lỗi + Thử lại, rỗng, banner
  cache, chi tiết chờ → có tác giả, chi tiết lỗi tác giả, **kéo làm mới thất bại → giữ danh sách
  cũ + SnackBar rồi bấm Thử lại (gọi lại API, danh sách mới)**, và **bấm Back khi chi tiết đang
  chờ tác giả → không crash, không gọi lại API**.

## 9.2. Bảng 10 tình huống kiểm thử (kết quả thật)

Cột “Ảnh / log” chỉ tệp trong `docs/screenshots` và `docs/logs`. Các ca 1–8, 10 chạy trên **APK
release** với API thật; ca 9 chạy trên bản **debug harness** (Mục 10, 13).

| # | Tình huống | Kết quả đúng | Kết quả thật | Ảnh / log |
|---|---|---|---|---|
| 1 | Mở app lần đầu, mạng tốt | Hiện vòng xoay rồi ra danh sách | Đạt: vòng xoay + “Đang tải bài viết…” (đặt độ trễ 7 giây để chụp), sau đó danh sách 30 bài thật, thanh “Tổng 30 bài viết” | Hình 1–2 (`01`, `02`) |
| 2 | Bật chế độ máy bay rồi mở app | Thông báo mất mạng + nút Thử lại | Đạt: sau `pm clear`, biểu tượng máy bay trên thanh trạng thái, thông điệp “Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.”, nút Thử lại; không crash | Hình 3 (`03`, `27`) |
| 3 | Bấm Thử lại sau khi bật lại mạng | Danh sách hiện ra bình thường | Đạt: tắt máy bay, chờ có mạng, bấm Thử lại → danh sách 30 bài hiện ra | Hình 4 (`04`, `28`) |
| 4 | Kéo xuống để làm mới | Vòng xoay ở trên, danh sách cũ vẫn thấy | Đạt: vòng xoay của `RefreshIndicator` phía trên, danh sách 30 bài cũ vẫn hiển thị bên dưới | Hình 5 (`05`) |
| 5 | Mất mạng giữa lúc kéo làm mới | Danh sách cũ còn nguyên + SnackBar báo lỗi | Đạt: bật máy bay sau khi bắt đầu kéo; danh sách cũ còn nguyên, SnackBar “Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.” + nút Thử lại | Hình 6 (`06`) |
| 6 | Gõ từ khoá vào ô lọc | Lọc ngay, không gọi lại API | Đạt (đang bật máy bay): “qui est” → “Khớp 1 / 30 bài viết”, chỉ còn bài “qui est esse”; thêm “zzz” → “Không có bài viết nào khớp từ khóa.”; proxy không có CONNECT mới | Hình 7–8 (`07`, `08`) |
| 7 | Bấm vào một bài → màn hình chi tiết | Hiện tên tác giả sau một nhịp chờ | Đạt: “Bài #1”, vòng xoay + “Đang lấy thông tin tác giả…”, sau ~3 giây hiện “Leanne Graham” và “Sincere@april.biz” | Hình 9–10 (`09`, `10`) |
| 8 | Bấm Back ngay khi đang tải chi tiết | Không crash, không báo setState after dispose | Đạt: đặt độ trễ 3,5 giây, bấm Back lúc đang quay; về danh sách 30 bài; logcat 0 dòng `FATAL EXCEPTION` / `setState after dispose` | Hình 11–12 (`11`, `12`); `logcat_back_khong_crash.txt` |
| 9 | Dữ liệu có tiếng Việt / ký tự đặc biệt | Hiển thị đúng, không ra ký tự lạ | Đạt (debug harness): dấu tiếng Việt, emoji 🎉🚀, “<b>” là chữ thường, tiêu đề + tác giả “Trần Thị Bích Ngọc” đúng; header `application/json` không charset | Hình 13–14 (`13`, `14`); `logcat_harness_binhthuong.txt` |
| 10 | Cài APK release rồi lặp lại ca 1–7 | Giống hệt bản debug | Đạt: cài lại APK release từ đầu, `pm clear`, lặp lại: danh sách 30 bài, bật máy bay báo lỗi, tắt máy bay bấm Thử lại ra danh sách; các ca 4–7 đã chụp trên chính bản release (Hình 5–12) | Hình 26–28 (`26`, `27`, `28`); `aapt_badging_release.txt`, `dumpsys_package_release.txt` |

**Ghi chú về ca 9 và “giống hệt bản debug” ở ca 10:** `jsonplaceholder.typicode.com` chỉ có dữ
liệu mẫu tiếng Anh/Latinh (“qui est esse”, “Leanne Graham”) và không có mã lỗi 404/5xx, nên ca 9
không thể chứng minh tiếng Việt bằng dữ liệu thật của API này. Bài dùng **bản debug harness**
cùng mã nguồn, chỉ khác gốc URL lúc build (`--dart-define=API_GOC=http://10.0.2.2:8765`), trỏ
vào máy chủ Node cục bộ trả dữ liệu tiếng Việt và các mã lỗi. Bản release là bản được kiểm thử
cho toàn bộ luồng chính (ca 1–8, 10) và được chứng minh gọi API thật. Không có đoạn mã nào rẽ
nhánh theo môi trường thử nghiệm ngoài hằng số `API_GOC` và log `kDebugMode`.

# 10. Kiểm thử bổ sung các nhánh lỗi bằng debug harness

Công cụ `tools/server_thu_nghiem.js` (Node, cổng 8765) trả 30 bài tiếng Việt và đổi chế độ qua
`/__mode?mode=...`. APK debug harness cài trên cùng máy ảo gọi `http://10.0.2.2:8765` (địa chỉ
alias của máy thật trong máy ảo; proxy cục bộ ánh xạ `10.0.2.2` về `127.0.0.1`). Trước mỗi ca,
`pm clear` để xoá cache SQLite hòng tránh màn hình rơi về banner cache thay vì màn hình lỗi.

| Chế độ | Phản hồi máy chủ | Thông điệp app hiển thị (thật) | Logcat `[F8_231A290134]` | Ảnh |
|---|---|---|---|---|
| `loi404` | HTTP 404 | Không tìm thấy dữ liệu (404) | `HTTP 404 …/posts?_limit=30` | `17_loi_404.png` |
| `loi503` | HTTP 503 | Máy chủ đang lỗi (503). Thử lại sau. | `HTTP 503 …` | `18_loi_503.png` |
| `loi403` | HTTP 403 | Yêu cầu thất bại (mã 403) | `HTTP 403 …` | `19_loi_403.png` |
| `json_hong` | HTTP 200, body `{khong phai json` | Máy chủ trả về dữ liệu không đúng định dạng | `HTTP 200 …` | `20_json_hong.png` |
| `sai_dang` | HTTP 200, object thay vì mảng | Máy chủ trả về dữ liệu không đúng định dạng | `HTTP 200 …` | `21_sai_dang.png` |
| `ngat` | Đóng socket giữa chừng | Lỗi kết nối: Connection closed before full header was received | `ClientException: Connection closed before full header was received…` | `22_mat_ket_noi_ngang.png` |
| `rong` | HTTP 200, `[]` | Chưa có bài viết nào. | `HTTP 200 …` | `23_danh_sach_rong.png` |
| `binhthuong`, `treBai=17000` | Trễ 17 giây (hạn chờ 15 giây) | Máy chủ phản hồi quá chậm. Thử lại sau. | `TimeoutException: TimeoutException after 0:00:15.000000` | `24_het_gio_cho.png` |
| Máy bay bật (mode bình thường) | Không có route | Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G. | `SocketException: … Network is unreachable, errno = 101` | `25_socket_mat_mang_harness.png` |

Trích logcat thật (`docs/logs/logcat_harness_loi.txt`):

```
=== mode=loi404 (may chu tra 404) ===
12-24 01:34:41.409  7613  7613 I flutter : [F8_231A290134] GET http://10.0.2.2:8765/posts?_limit=30
12-24 01:34:42.400  7613  7613 I flutter : [F8_231A290134] HTTP 404 http://10.0.2.2:8765/posts?_limit=30
=== mode=ngat ===
12-24 01:36:09.755  8092  8092 I flutter : [F8_231A290134] GET http://10.0.2.2:8765/posts?_limit=30
12-24 01:36:10.758  8092  8092 I flutter : [F8_231A290134] ClientException: ClientException: Connection closed before full header was received, uri=http://10.0.2.2:8765/posts?_limit=30
=== mode=binhthuong&treBai=17000 (qua han cho 15s) ===
12-24 01:36:50.747  8287  8287 I flutter : [F8_231A290134] GET http://10.0.2.2:8765/posts?_limit=30
12-24 01:37:05.809  8287  8287 I flutter : [F8_231A290134] TimeoutException: TimeoutException after 0:00:15.000000: Future not completed
=== mode=airplane ON (SocketException, debug in logcat) ===
12-24 01:37:32.314  8493  8493 I flutter : [F8_231A290134] GET http://10.0.2.2:8765/posts?_limit=30
12-24 01:37:32.607  8493  8493 I flutter : [F8_231A290134] SocketException: ClientException with SocketException: Connection failed (OS Error: Network is unreachable, errno = 101), address = 10.0.2.2, port = 8765, uri=http://10.0.2.2:8765/posts?_limit=30
```

Với `ngat`, gói `http` ném `ClientException` (không phải `SocketException`) nên app hiện đúng
nhánh “Lỗi kết nối: …”; đây cũng là lý do cần bắt riêng `ClientException` bên cạnh
`SocketException`. Với `json_hong`/`sai_dang`, HTTP vẫn 200 nên lỗi xảy ra ở bước giải mã/kiểm
tra kiểu; app bắt `FormatException` và kiểm tra `ds is! List` để không lọt exception thô ra màn
hình.

# 11. Minh chứng ảnh chụp màn hình

Toàn bộ 28 ảnh được chụp từ máy ảo bằng `adb shell screencap`, không chỉnh sửa nội dung. Ảnh
1080 × 2400 được thu nhỏ khi đưa vào báo cáo. Ảnh Hình 1–12, 15–16, 26–28 là **APK release +
API thật**; Hình 13–14 và 17–25 là **debug harness + máy chủ Node**.

## 11.1. Ca 1–3: mở app, lỗi mất mạng, Thử lại (APK release, API thật)

| ![Hình 1](screenshots/01_mo_dau_dang_tai.png){width=2.25in} | ![Hình 2](screenshots/02_danh_sach_30_bai.png){width=2.25in} |
|---|---|

**Hình 1–2.** Mở app lần đầu: vòng xoay “Đang tải bài viết…” (proxy tạm trễ 7 giây để chụp) rồi
danh sách 30 bài thật từ `jsonplaceholder.typicode.com`.

| ![Hình 3](screenshots/03_may_bay_loi.png){width=2.25in} | ![Hình 4](screenshots/04_thu_lai_thanh_cong.png){width=2.25in} |
|---|---|

**Hình 3–4.** Trái: bật chế độ máy bay (biểu tượng máy bay trên thanh trạng thái) rồi mở app sau
khi xoá dữ liệu — “Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.” + nút **Thử lại**. Phải: tắt
máy bay, bấm Thử lại — danh sách 30 bài hiện ra.

## 11.2. Ca 4–5: kéo làm mới và mất mạng giữa lúc làm mới (APK release, API thật)

| ![Hình 5](screenshots/05_keo_lam_moi.png){width=2.25in} | ![Hình 6](screenshots/06_snackbar_loi_lam_moi.png){width=2.25in} |
|---|---|

**Hình 5–6.** Trái: kéo làm mới — vòng xoay của `RefreshIndicator` ở trên, danh sách cũ vẫn
thấy. Phải: bật máy bay giữa lúc đang làm mới — danh sách cũ còn nguyên, `SnackBar` báo mất mạng
kèm nút **Thử lại**.

## 11.3. Ca 6–8: lọc tại máy, chi tiết tác giả, Back khi đang tải (APK release)

| ![Hình 7](screenshots/07_loc_tu_khoa.png){width=2.25in} | ![Hình 8](screenshots/08_loc_khong_khop.png){width=2.25in} |
|---|---|

**Hình 7–8.** Lọc khi đang bật máy bay (biểu tượng máy bay vẫn còn): “qui est” → “Khớp 1 / 30
bài viết”, chỉ còn bài “qui est esse”; thêm “zzz” → “Không có bài viết nào khớp từ khóa.”. Không
có lời gọi mạng mới.

| ![Hình 9](screenshots/09_chi_tiet_dang_tai.png){width=2.25in} | ![Hình 10](screenshots/10_chi_tiet_tac_gia.png){width=2.25in} |
|---|---|

**Hình 9–10.** Màn hình chi tiết bài #1: đang chờ `/users/1` (“Đang lấy thông tin tác giả…”) rồi
hiện Leanne Graham · Sincere@april.biz.

| ![Hình 11](screenshots/11_back_khi_dang_tai.png){width=2.25in} | ![Hình 12](screenshots/12_sau_khi_back.png){width=2.25in} |
|---|---|

**Hình 11–12.** Trái: đang tải tác giả (độ trễ 3,5 giây). Phải: bấm Back ngay lúc đó, về danh
sách bình thường; logcat không có `FATAL EXCEPTION` hay `setState after dispose`
(`logcat_back_khong_crash.txt`).

## 11.4. Ca 9: tiếng Việt và ký tự đặc biệt (debug harness, dữ liệu Node)

| ![Hình 13](screenshots/13_tieng_viet_danh_sach.png){width=2.25in} | ![Hình 14](screenshots/14_tieng_viet_chi_tiet.png){width=2.25in} |
|---|---|

**Hình 13–14.** Danh sách và chi tiết dữ liệu tiếng Việt có dấu, emoji, dấu ngoặc kép, `<b>` hiển
thị là chữ thường đúng nghĩa (không phải HTML), tác giả “Trần Thị Bích Ngọc · ngoc@vidu.vn”.
Header máy chủ cố tình không ghi `charset` để kiểm chứng `utf8.decode(res.bodyBytes)`.

## 11.5. Bài nâng cao: cache ngoại tuyến SQLite (APK release)

| ![Hình 15](screenshots/15_cache_ngoai_tuyen.png){width=2.25in} | ![Hình 16](screenshots/16_cache_co_mang_tro_lai.png){width=2.25in} |
|---|---|

**Hình 15–16.** Trái: máy bay đang bật, mở lại app sau force-stop — danh sách đọc từ SQLite kèm
banner “Đang xem dữ liệu đã lưu lúc 24/12/2026 01:32:01 (không có mạng).”. Phải: tắt máy bay, kéo
làm mới thành công — banner biến mất, Wi-Fi trở lại.

## 11.6. Các nhánh lỗi bổ sung (debug harness, máy chủ Node)

| ![Hình 17](screenshots/17_loi_404.png){width=2.25in} | ![Hình 18](screenshots/18_loi_503.png){width=2.25in} |
|---|---|

**Hình 17–18.** HTTP 404 → “Không tìm thấy dữ liệu (404)”; HTTP 503 → “Máy chủ đang lỗi (503).
Thử lại sau.”.

| ![Hình 19](screenshots/19_loi_403.png){width=2.25in} | ![Hình 20](screenshots/20_json_hong.png){width=2.25in} |
|---|---|

**Hình 19–20.** HTTP 403 (nhánh “mã khác”) → “Yêu cầu thất bại (mã 403)”; JSON hỏng → “Máy chủ
trả về dữ liệu không đúng định dạng”.

| ![Hình 21](screenshots/21_sai_dang.png){width=2.25in} | ![Hình 22](screenshots/22_mat_ket_noi_ngang.png){width=2.25in} |
|---|---|

**Hình 21–22.** JSON đúng cú pháp nhưng sai dạng (object thay vì mảng) → cùng thông điệp định
dạng; kết nối bị đóng giữa chừng → “Lỗi kết nối: Connection closed before full header was
received”.

| ![Hình 23](screenshots/23_danh_sach_rong.png){width=2.25in} | ![Hình 24](screenshots/24_het_gio_cho.png){width=2.25in} |
|---|---|

**Hình 23–24.** Máy chủ trả mảng rỗng → trạng thái rỗng “Chưa có bài viết nào.”; máy chủ trễ 17
giây → hết hạn chờ 15 giây, “Máy chủ phản hồi quá chậm. Thử lại sau.”.

| ![Hình 25](screenshots/25_socket_mat_mang_harness.png){width=2.5in} | |
|---|---|

**Hình 25.** Bật máy bay trên bản debug harness → `SocketException` (Network is unreachable,
errno 101), thông điệp “Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.”. Trên bản release, cùng
thông điệp này được chứng minh bằng Hình 3 và 27.

## 11.7. Ca 10: cài lại APK release và lặp lại (APK release, API thật)

| ![Hình 26](screenshots/26_release_lap_lai_danh_sach.png){width=1.85in} | ![Hình 27](screenshots/27_release_lap_lai_may_bay.png){width=1.85in} | ![Hình 28](screenshots/28_release_lap_lai_thu_lai.png){width=1.85in} |
|---|---|---|

**Hình 26–28.** Cài lại `apk/F8_231A290134_release.apk` (bản cuối, SHA-256 ở Mục 8), `pm clear`:
(26) danh sách 30 bài thật; (27) bật máy bay, mở app — lỗi mất mạng + Thử lại; (28) tắt máy bay,
bấm Thử lại — danh sách hiện lại. Các ca 4–8 đã được chụp trên chính bản release này (Hình 5–12,
15–16).

# 12. Video demo

- Tệp: `docs/F8_231A290134_demo.mp4` — **1 phút 50 giây** (110,585 giây; yêu cầu ≤ 2 phút),
  3.894.728 bytes, SHA-256 `83AD727E58DBD6F23D3D34E7A26910C07574EEC394C4C698D00DF40C18068461`.
  Quay liên tục bằng `adb shell screenrecord --size 720x1600 --bit-rate 3000000 --time-limit 124`
  trên **APK release** (đúng tệp ở Mục 8, không build lại mã nguồn), không cắt ghép.
  `ffmpeg -i` xác nhận H.264, 720×1600, `Duration: 00:01:50.59`; hộp `mvhd` đọc bằng
  `tools/do_thoi_luong_mp4.js` cho `1105855` tick / `timescale 10000` = 110,585 giây
  (`docs/logs/video_kiemtra.txt`).
- Kịch bản quay là `tools/quay_video.ps1` (chờ giao diện thật qua `uiautomator dump`, không ngủ
  cố định sau `pm clear`). Video bắt đầu sau khi danh sách 30 bài thật đã hiện; mọi thao tác đều
  chạy trên APK release + API thật (không dùng debug harness).
- **Bảng dưới đây tính theo thời lượng thật của video** (giây, đọc từ khung hình; bảng đầy đủ ở
  `docs/logs/video_timeline.txt`), không phải đồng hồ thực lúc quay (`docs/logs/video_moc_quay.txt`)
  vì máy ảo chạy chậm hơn đồng hồ thực và độ lệch thay đổi theo tải.

| Thời lượng video | Nội dung trên màn hình |
|---|---|
| 0,0–4,4 s | Danh sách 30 bài thật (`Tổng 30 bài viết`); cuộn xuống rồi về đầu (0,5–3,4 s) |
| 4,5–6,4 s | Chạm ô lọc, bàn phím ADB Keyboard hiện, gõ “qui est” |
| 6,5–14,8 s | Lọc tại máy: “qui est” → `Khớp 1 / 30 bài viết` (chỉ bài #2); thêm “zzz” → `Không có bài viết nào khớp từ khóa.` |
| 15,0–20,8 s | Xoá từ khoá → 30 bài trở lại; bàn phím ẩn từ 18,0 s |
| 20,9–25,5 s | Mở bài #2: `Bài #2` + `Đang lấy thông tin tác giả…` (proxy giữ kết nối mới 3,5 s — `/__tre?ms=3500`) |
| 25,6–30,7 s | Hiện tác giả `Leanne Graham` + `Sincere@april.biz` (từ `/users/2`) |
| 30,8–39,8 s | Bấm Back → danh sách; kéo làm mới thành công, vòng xoay `RefreshIndicator` trên danh sách cũ (34,4–39,8 s), không có SnackBar |
| 40,0–42,4 s | Danh sách 30 bài, thanh trạng thái Wi-Fi |
| 42,6–45,6 s | Bật chế độ máy bay: biểu tượng máy bay xuất hiện (42,6 s); kéo làm mới thất bại (vòng xoay 45,4–45,6 s) |
| 45,8–51,6 s | Danh sách cũ còn nguyên + `SnackBar` “Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.” + nút **Thử lại** |
| 51,8–57,2 s | Force-stop → màn hình chính (51,8–52,8 s) → mở lại app: splash Flutter (53,0–57,2 s), vẫn bật máy bay |
| 57,4–70,0 s | Đọc cache SQLite: danh sách 30 bài + banner “Đang xem dữ liệu đã lưu lúc 25/12/2026 14:01:48 (không có mạng).”; tắt máy bay theo kịch bản (biểu tượng máy bay mất khoảng 60–64 s, vạch sóng trở lại 64,6 s, Wi-Fi 69,6 s, có mạng 70,0 s); banner vẫn còn |
| 72,4–76,2 s | Kéo làm mới danh sách cache (proxy giữ kết nối mới 1,2 s — `/__tre?ms=1200`): vòng xoay trên nền banner; banner vẫn hiển thị trong lúc tải |
| 76,4–84,6 s | Banner biến mất; danh sách 30 bài mới; không còn SnackBar |
| 84,8–91,0 s | Màn hình chính (84,8–86,6 s) → mở lại app: splash Flutter (86,8–91,0 s) |
| 91,2–103,2 s | Xoá dữ liệu, mở app lần đầu khi bật máy bay: màn hình lỗi “Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.” + nút **Thử lại**; máy bay vẫn bật (biểu tượng máy bay đến ~95,0 s), sau đó hệ thống tắt máy bay và mạng trở lại (vạch sóng ~96,5 s, Wi-Fi ~102 s) nhưng màn hình lỗi vẫn giữ nguyên |
| 103,4–106,2 s | Bấm **Thử lại**: vòng xoay + “Đang tải bài viết…” |
| 106,4–110,585 s | Danh sách 30 bài thật hiện ra (`Tổng 30 bài viết`), giữ nguyên tới hết video |

Video đáp ứng yêu cầu “có cảnh bật chế độ máy bay để chứng minh phần xử lý lỗi” (cả khi đã có
dữ liệu lẫn khi mở lần đầu), minh hoạ lọc tại máy, chi tiết tác giả, kéo làm mới và cache ngoại
tuyến SQLite. Log proxy của đúng lần quay (`docs/logs/video_proxy.log`) ghi `TRE 3500` lúc
`07:01:30.892Z`, `TRE 1200` lúc `07:02:22.029Z`, các `CONNECT 172.67.167.151:443` /
`104.21.59.19:443` và khoảng không có `CONNECT` nào tới jsonplaceholder trong lúc đọc cache
(07:01:47Z–07:02:24Z, tương ứng khoảng 38–75 s của video).

# 13. Ghi chú minh bạch về môi trường và phạm vi kiểm thử

1. **Máy ảo không nối được TCP 443 trực tiếp.** Trên máy này, QEMU của máy ảo bị từ chối
   (RST) khi mở TCP tới cổng 443 từ khách, trong khi cổng 80 và máy thật gọi 443 bình thường.
   Cách xử lý chỉ nằm ở môi trường chạy máy ảo: khởi động emulator với
   `-http-proxy http://127.0.0.1:8888`, trỏ vào `tools/proxy_noi.js` — proxy CONNECT do Node
   chạy trên máy thật, chuyển tiếp byte TCP; **TLS vẫn bắt tay đầu-cuối giữa app và
   jsonplaceholder**, không cài chứng chỉ, không giải mã, không sửa APK/mã nguồn. Log proxy ghi
   `CONNECT 104.21.59.19:443` / `172.67.167.151:443`. Khi giảng viên cài APK lên máy thật hoặc
   máy ảo có mạng 443 bình thường, app gọi thẳng API, không cần proxy.
2. **Độ trễ nhân tạo để chụp ảnh/quay video.** Để thấy vòng xoay “đang tải” và bấm Back kịp
   lúc, proxy có tham số `/__tre?ms=...` hoãn mở kết nối mới (chỉ thời gian, không đổi dữ liệu);
   máy chủ Node có `treBai`, `treTacGia`, `treBai=17000` cho ca quá hạn chờ. Trong video: 3,5
   giây cho kết nối mới lấy tác giả ở màn chi tiết (hiện “Đang lấy thông tin tác giả…” 21,0–25,4
   s) và 1,2 giây cho kết nối mới khi kéo làm mới danh sách cache (vòng xoay 72,4–76,2 s); các
   thao tác khác không đặt trễ.
3. **Ca 9 và các ca lỗi bổ sung dùng bản debug harness.** APK debug harness (171,79 MB) không
   đưa lên GitHub; chỉ có mã nguồn và `tools/server_thu_nghiem.js` để tái tạo bằng
   `flutter build apk --debug --dart-define=API_GOC=http://10.0.2.2:8765`. Bản release nộp bài
   chỉ gọi `https://jsonplaceholder.typicode.com`.
4. **Log `debugPrint` chỉ có trong debug.** Bản release không in log; mọi kết luận về release
   dựa trên ảnh chụp, log proxy, `aapt`/`dumpsys` và thao tác thật trên máy ảo.
5. **Thanh “ADB Keyboard {ON}”** ở đáy màn hình (Hình 12) do bàn phím ảo của adb; trong video
   thanh này hiện lúc gõ từ khoá (5,0–17,5 s) và khi quay lại từ màn chi tiết do ô lọc lấy lại
   tiêu điểm (31,0–51,6 s); không ảnh hưởng nội dung chứng minh.
6. **Địa chỉ IP** trong log proxy (104.21.59.19, 172.67.167.151) là IP CDN của
   `jsonplaceholder.typicode.com` tại thời điểm kiểm thử.
7. **Lịch sử git:** mã nguồn, báo cáo, ảnh, video và APK release nằm trong repo
   `F8_231A290134`. Không có thư mục nào của đồ án `INT4211-Nhom555-555Rental` bị chỉnh sửa.
8. **Riêng bản quay video cuối (take 3).** Đồng hồ thực của máy chủ lúc quay
   (`docs/logs/video_moc_quay.txt`) chạy nhanh hơn đồng hồ máy ảo nên **không dùng mốc thực để
   cắt hay đọc mốc video**; mốc trong Mục 12 đọc từ khung hình (`video_timeline.txt`). Banner
   cache trong video ghi `25/12/2026 14:01:48` — thời điểm lưu thật của phiên quay này; ảnh 15
   ghi `24/12/2026 01:32:01` của phiên chụp trước, khác phiên nên khác mốc, không phải sai lệch
   số liệu. Khi mở lại app lúc 57,4 s, chế độ máy bay vẫn bật (chỉ có pin trên thanh trạng thái,
   không có Wi-Fi/sóng, proxy không có `CONNECT` mới); vạch sóng trở lại lúc 64,6 s, Wi-Fi trở
   lại 69,6 s và có mạng (VALIDATED) lúc 70,0 s, rồi mới kéo làm mới ở 72,4 s. Tương tự, màn
   hình lỗi lúc 91,2 s vẫn giữ nguyên khi mạng trở lại (~96,5–102 s) cho tới khi người dùng bấm
   **Thử lại** lúc ~103,3 s. Video không cắt ghép; các đoạn chờ là thời gian thật của máy ảo.

# 14. Kết luận

Bài lab đã hoàn thành đủ bốn sản phẩm và tám mục thang điểm: tầng mạng tách riêng `DichVuApi`
với đủ nhánh lỗi và thông điệp riêng; kho trạng thái `KhoBaiViet` dùng `ChangeNotifier` +
`ListenableBuilder` với bốn trạng thái; kéo làm mới giữ dữ liệu cũ và báo `SnackBar`; màn hình
chi tiết gọi API thứ hai bằng `FutureBuilder` tạo trong `initState`, an toàn khi Back lúc đang
tải; APK release có quyền `INTERNET`, cài được và gọi API thật; bài nâng cao cache SQLite giúp
mở app ngoại tuyến vẫn xem được dữ liệu cũ kèm thời điểm lưu. 51 bài kiểm thử tự động và bộ 28
ảnh + log + video (1:50) làm minh chứng cho từng tình huống.

Hướng phát triển tiếp: thêm nút xoá cache hoặc banner có nút “Thử lại” ngay trên banner; lưu
riêng từng bài/tác giả; phân trang `_page`/`_limit` khi cuộn; dùng `provider` hoặc `InheritedNotifier`
để chia sẻ kho giữa nhiều màn hình; và khi nối backend Render của đồ án, chỉ cần đổi gốc URL và cấu
hình xác thực trong `DichVuApi`.

\newpage

# Phụ lục A — Lệnh build, chạy, kiểm thử

```bash
# Lấy gói và kiểm tra
flutter pub get
flutter analyze
flutter test

# Chạy thử / build APK release
flutter run
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Kiểm tra quyền INTERNET trong APK
aapt dump badging apk/F8_231A290134_release.apk | grep -E "package:|uses-permission"

# Debug harness + máy chủ thử nghiệm (không dùng cho bản nộp)
node tools/server_thu_nghiem.js 8765
flutter build apk --debug --dart-define=API_GOC=http://10.0.2.2:8765

# Kiểm tra thời lượng video
node tools/do_thoi_luong_mp4.js docs/F8_231A290134_demo.mp4
```

# Phụ lục B — Danh mục minh chứng

## B.1. Ảnh chụp (`docs/screenshots/`)

| Tệp | Nội dung | Nguồn |
|---|---|---|
| `01_mo_dau_dang_tai.png` | Đang tải lần đầu (vòng xoay + chữ) | release, API thật |
| `02_danh_sach_30_bai.png` | Danh sách 30 bài thật | release, API thật |
| `03_may_bay_loi.png` | Máy bay + lỗi mất mạng + Thử lại | release, API thật |
| `04_thu_lai_thanh_cong.png` | Thử lại thành công sau khi tắt máy bay | release, API thật |
| `05_keo_lam_moi.png` | Vòng xoay làm mới trên danh sách cũ | release, API thật |
| `06_snackbar_loi_lam_moi.png` | Mất mạng giữa lúc làm mới: danh sách cũ + SnackBar | release, API thật |
| `07_loc_tu_khoa.png` | Lọc “qui est” → 1/30 bài (đang bật máy bay) | release, API thật |
| `08_loc_khong_khop.png` | Lọc không khớp → khối rỗng | release, API thật |
| `09_chi_tiet_dang_tai.png` | Chi tiết: “Đang lấy thông tin tác giả…” | release, API thật |
| `10_chi_tiet_tac_gia.png` | Chi tiết: Leanne Graham · Sincere@april.biz | release, API thật |
| `11_back_khi_dang_tai.png` | Chi tiết đang tải tác giả (trước khi bấm Back) | release, API thật |
| `12_sau_khi_back.png` | Danh sách sau khi Back lúc đang tải | release, API thật |
| `13_tieng_viet_danh_sach.png` | Danh sách tiếng Việt + emoji | debug harness |
| `14_tieng_viet_chi_tiet.png` | Chi tiết tiếng Việt, tác giả Trần Thị Bích Ngọc | debug harness |
| `15_cache_ngoai_tuyen.png` | Mở lại khi máy bay: cache SQLite + banner | release, API thật |
| `16_cache_co_mang_tro_lai.png` | Có mạng trở lại: banner cache tắt | release, API thật |
| `17_loi_404.png` | HTTP 404 | debug harness |
| `18_loi_503.png` | HTTP 503 | debug harness |
| `19_loi_403.png` | HTTP 403 | debug harness |
| `20_json_hong.png` | JSON hỏng | debug harness |
| `21_sai_dang.png` | JSON sai dạng | debug harness |
| `22_mat_ket_noi_ngang.png` | ClientException (đứt kết nối) | debug harness |
| `23_danh_sach_rong.png` | Mảng rỗng | debug harness |
| `24_het_gio_cho.png` | Timeout 15 giây | debug harness |
| `25_socket_mat_mang_harness.png` | SocketException khi máy bay | debug harness |
| `26_release_lap_lai_danh_sach.png` | Cài lại release: danh sách 30 bài | release, API thật |
| `27_release_lap_lai_may_bay.png` | Cài lại release: máy bay báo lỗi | release, API thật |
| `28_release_lap_lai_thu_lai.png` | Cài lại release: Thử lại thành công | release, API thật |

## B.2. Log (`docs/logs/`)

| Tệp | Nội dung |
|---|---|
| `flutter_analyze.txt` | `flutter analyze` — No issues found! |
| `flutter_test.txt` | `flutter test` — 51 bài qua (`00:08 +51: All tests passed!`) |
| `flutter_build_release.txt`, `flutter_build_debug_harness.txt`, `flutter_build_debug.txt` | Log build APK |
| `aapt_badging_release.txt`, `android_manifest_release.txt` | Thông tin package, quyền INTERNET trong APK release |
| `sha256_release_apk.txt` | SHA-256 APK release |
| `dumpsys_package_release.txt` | `dumpsys package`: INTERNET granted=true, versionName 1.0.0 |
| `proxy_noi.log` | Log proxy CONNECT của máy ảo (các lần gọi jsonplaceholder:443) |
| `cache_sqlite_kiemchung.txt` | Schema, 30 dòng, `luu_luc` của cache SQLite kéo từ máy ảo |
| `logcat_back_khong_crash.txt` | Logcat ca 8 + xác nhận 0 dòng FATAL/setState-after-dispose |
| `logcat_harness_binhthuong.txt` | Logcat ca 9: GET posts + GET users/2 |
| `logcat_harness_loi.txt` | Logcat 9 ca lỗi bổ sung (404, 503, 403, JSON hỏng, sai dạng, ngắt, rỗng, timeout, SocketException) |
| `may_chu_thu_nghiem.log` | Log máy chủ Node thử nghiệm (mode, request) |
| `emulator_boot.log`, `emulator_boot.err.log` | Log khởi động máy ảo (có dòng `-http-proxy`/system image) |
| `video_kiemtra.txt` | Bytes, SHA-256; `mvhd` (110,585 s = 1:50) và `ffmpeg -i` (Duration 00:01:50.59, 720×1600, H.264) |
| `video_timeline.txt` | Mốc nội dung theo thời lượng thật của video (đọc từ khung hình, làm tròn 0,1 s) |
| `video_moc_quay.txt` | Mốc đồng hồ thực (máy chủ) lúc quay — không phải thời lượng video |
| `video_proxy.log` | Trích log proxy của đúng lần quay video: `TRE 3500`, `TRE 1200`, các `CONNECT` tới jsonplaceholder, khoảng không có CONNECT khi đọc cache |

## B.3. Tệp nộp chính

| Tệp | Kích thước | Ghi chú |
|---|---|---|
| `apk/F8_231A290134_release.apk` | 49.905.908 bytes | SHA-256 `94B8BBD5…F8F` |
| `docs/BaoCao_LabF8_231A290134.docx` / `.pdf` | — | Báo cáo này |
| `docs/F8_231A290134_demo.mp4` | 3.894.728 bytes | 1 phút 50 giây (110,585 s), có cảnh máy bay, SHA-256 `83AD727E…0461` |

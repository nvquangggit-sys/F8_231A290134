// lib/main.dart — Lab F8: đọc dữ liệu từ API, quản lý trạng thái, build APK
//
// Ứng dụng "F8 Tin tức" — MSSV 231A290134.
// Toàn bộ URL và cách giải mã JSON nằm ở lib/data/dich_vu_api.dart;
// file này chỉ dựng giao diện.
import 'package:flutter/material.dart';

import 'data/dich_vu_api.dart';
import 'models/bai_viet.dart';
import 'state/kho_bai_viet.dart';

const String mssv = '231A290134';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const UngDungTinTuc());
}

class UngDungTinTuc extends StatelessWidget {
  const UngDungTinTuc({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'F8 Tin tức – $mssv',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1C5D99),
        useMaterial3: true,
      ),
      home: const ManDanhSach(),
    );
  }
}

// =====================================================================
// Màn hình danh sách
// =====================================================================
class ManDanhSach extends StatefulWidget {
  /// Cho phép test truyền kho giả; app thật để null và tự tạo kho.
  final KhoBaiViet? kho;

  const ManDanhSach({super.key, this.kho});

  @override
  State<ManDanhSach> createState() => _ManDanhSachState();
}

class _ManDanhSachState extends State<ManDanhSach> {
  // Kho sống cùng vòng đời của màn hình này.
  // App nhiều màn hình cần dùng chung kho thì dựng ở gốc cây widget
  // (InheritedNotifier, hoặc gói provider — xem phần nâng cao).
  late final KhoBaiViet _kho;
  late final bool _soHuuKho;
  final TextEditingController _timCtl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _soHuuKho = widget.kho == null;
    _kho = widget.kho ?? KhoBaiViet();
    // KHÔNG gọi hàm async trực tiếp trong initState rồi quên await.
    // Ở đây tai() tự xử lý lỗi bên trong nên gọi thẳng là an toàn.
    _kho.tai();
    _kho.addListener(_khiKhoDoi);
  }

  void _khiKhoDoi() {
    // Hiện lỗi dạng SnackBar khi danh sách cũ vẫn còn trên màn hình.
    // (Khi đang hiện bản cache ngoại tuyến, banner phía trên đã báo lỗi
    // thường trực nên không cần thêm SnackBar trùng lặp.)
    if (_kho.loi.isNotEmpty &&
        _kho.danhSach.isNotEmpty &&
        !_kho.dungCache &&
        mounted) {
      final tin = _kho.loi;
      _kho.xoaLoi();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(tin),
            action: SnackBarAction(
              label: 'Thử lại',
              onPressed: () => _kho.tai(lamMoi: true),
            ),
          ),
        );
    }
  }

  @override
  void dispose() {
    _kho.removeListener(_khiKhoDoi);
    _timCtl.dispose();
    if (_soHuuKho) _kho.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bài viết – $mssv'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: SearchBar(
              key: const Key('o_tim_kiem'),
              controller: _timCtl,
              hintText: 'Lọc theo tiêu đề hoặc nội dung…',
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              onChanged: _kho.datTuKhoa,
            ),
          ),
        ),
      ),
      // ListenableBuilder nghe KhoBaiViet. Mỗi lần kho gọi notifyListeners,
      // ĐÚNG phần cây bên trong builder này được vẽ lại — không phải cả màn hình.
      body: ListenableBuilder(
        listenable: _kho,
        builder: (context, _) {
          switch (_kho.trangThai) {
            case TrangThai.banDau:
            case TrangThai.dangTai:
              return const Center(
                key: Key('dang_tai'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Đang tải bài viết…'),
                  ],
                ),
              );
            case TrangThai.loi:
              return _KhoiLoi(thongDiep: _kho.loi, onThuLai: _kho.tai);
            case TrangThai.xong:
              final ds = _kho.danhSach;
              if (ds.isEmpty) {
                return _KhoiTrong(
                  chu: _kho.tuKhoa.trim().isEmpty
                      ? 'Chưa có bài viết nào.'
                      : 'Không có bài viết nào khớp từ khóa.',
                );
              }
              // RefreshIndicator: kéo xuống để tải lại.
              // onRefresh phải trả về Future; Flutter giữ vòng xoay cho tới
              // khi Future đó hoàn tất.
              return Column(
                children: [
                  if (_kho.dungCache)
                    _BannerCache(thoiDiemLuu: _kho.thoiDiemLuu),
                  _ThanhThongTin(
                    tongSo: _kho.tongSo,
                    soKhop: ds.length,
                    dangLoc: _kho.tuKhoa.trim().isNotEmpty,
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _kho.tai(lamMoi: true),
                      child: ListView.separated(
                        key: const Key('ds_bai_viet'),
                        // AlwaysScrollable để kéo-làm-mới vẫn chạy khi danh sách ngắn.
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: ds.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final b = ds[i];
                          return ListTile(
                            key: ValueKey('bai_${b.id}'),
                            leading: CircleAvatar(child: Text('${b.id}')),
                            title: Text(
                              b.tieuDe,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              b.noiDung,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ManChiTiet(baiViet: b),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              );
          }
        },
      ),
    );
  }
}

class _ThanhThongTin extends StatelessWidget {
  final int tongSo;
  final int soKhop;
  final bool dangLoc;

  const _ThanhThongTin({
    required this.tongSo,
    required this.soKhop,
    required this.dangLoc,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: cs.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        dangLoc ? 'Khớp $soKhop / $tongSo bài viết' : 'Tổng $tongSo bài viết',
        key: const Key('thanh_thong_tin'),
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
      ),
    );
  }
}

class _BannerCache extends StatelessWidget {
  final DateTime? thoiDiemLuu;

  const _BannerCache({required this.thoiDiemLuu});

  String _dinhDang(DateTime? d) {
    if (d == null) return 'không rõ';
    String hai(int n) => n.toString().padLeft(2, '0');
    return '${hai(d.day)}/${hai(d.month)}/${d.year} '
        '${hai(d.hour)}:${hai(d.minute)}:${hai(d.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      key: const Key('banner_cache'),
      width: double.infinity,
      color: cs.tertiaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.cloud_off, color: cs.onTertiaryContainer, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Đang xem dữ liệu đã lưu lúc ${_dinhDang(thoiDiemLuu)} '
              '(không có mạng).',
              style: TextStyle(color: cs.onTertiaryContainer, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _KhoiLoi extends StatelessWidget {
  final String thongDiep;
  final VoidCallback onThuLai;

  const _KhoiLoi({required this.thongDiep, required this.onThuLai});

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('khoi_loi'),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off,
                size: 56, color: Theme.of(context).disabledColor),
            const SizedBox(height: 12),
            Text(thongDiep, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('nut_thu_lai'),
              onPressed: onThuLai,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KhoiTrong extends StatelessWidget {
  final String chu;

  const _KhoiTrong({required this.chu});

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('khoi_trong'),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off,
                size: 56, color: Theme.of(context).disabledColor),
            const SizedBox(height: 12),
            Text(chu, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// Màn hình chi tiết — gọi thêm MỘT API nữa để lấy tác giả
// =====================================================================
class ManChiTiet extends StatefulWidget {
  final BaiViet baiViet;
  final DichVuApi? api;

  const ManChiTiet({super.key, required this.baiViet, this.api});

  @override
  State<ManChiTiet> createState() => _ManChiTietState();
}

class _ManChiTietState extends State<ManChiTiet> {
  late final DichVuApi _api;
  late final Future<TacGia> _tacGia;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? DichVuApi();
    // Tạo Future MỘT LẦN ở đây. Nếu viết future: _api.layTacGia(...) ngay
    // trong build thì mỗi lần vẽ lại là thêm một lần gọi mạng.
    _tacGia = _api.layTacGia(widget.baiViet.idTacGia);
  }

  @override
  void dispose() {
    _api.dong();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.baiViet;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      key: const Key('man_chi_tiet'),
      appBar: AppBar(title: Text('Bài #${b.id}')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(b.tieuDe,
              key: const Key('chi_tiet_tieu_de'),
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: FutureBuilder<TacGia>(
              future: _tacGia,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Row(
                    key: Key('dang_tai_tac_gia'),
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 10),
                      Text('Đang lấy thông tin tác giả…'),
                    ],
                  );
                }
                if (snap.hasError) {
                  return Row(
                    key: const Key('loi_tac_gia'),
                    children: [
                      Icon(Icons.error_outline, color: cs.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Không lấy được tác giả: ${snap.error}',
                          style: TextStyle(color: cs.error),
                        ),
                      ),
                    ],
                  );
                }
                final tg = snap.data!;
                return Row(
                  key: const Key('thong_tin_tac_gia'),
                  children: [
                    CircleAvatar(
                      backgroundColor: cs.primaryContainer,
                      child: Icon(Icons.person_outline,
                          color: cs.onPrimaryContainer, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tg.ten,
                            key: const Key('ten_tac_gia'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tg.email,
                            style: TextStyle(
                                color: cs.onSurfaceVariant, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Mã bài #${b.id} · Mã tác giả #${b.idTacGia}',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
          const Divider(height: 32),
          Text('Nội dung', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            b.noiDung,
            key: const Key('chi_tiet_noi_dung'),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

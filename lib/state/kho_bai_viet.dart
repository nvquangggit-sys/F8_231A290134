// lib/state/kho_bai_viet.dart
//
// QUẢN LÝ TRẠNG THÁI bằng ChangeNotifier — lớp có sẵn của Flutter,
// không cần cài thêm gói nào.
//
// Vì sao không dùng setState như các lab trước?
// - setState chỉ vẽ lại ĐÚNG widget đang chứa nó. Khi ba màn hình cùng
//   cần biết "đang tải hay chưa", setState bắt bạn truyền cờ đó đi khắp nơi.
// - ChangeNotifier tách DỮ LIỆU ra khỏi GIAO DIỆN: kho giữ dữ liệu và
//   gọi notifyListeners(); widget nào đang nghe thì tự vẽ lại.
// - Kho là lớp Dart thuần nên unit test được, không cần dựng giao diện.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/dich_vu_api.dart';
import '../data/kho_cache.dart';
import '../models/bai_viet.dart';

enum TrangThai { banDau, dangTai, xong, loi }

class KhoBaiViet extends ChangeNotifier {
  final DichVuApi _api;
  final KhoCache _cache;

  KhoBaiViet({DichVuApi? api, KhoCache? cache})
      : _api = api ?? DichVuApi(),
        _cache = cache ?? KhoCache();

  TrangThai _trangThai = TrangThai.banDau;
  List<BaiViet> _tatCa = const [];
  String _loi = '';
  String _tuKhoa = '';
  bool _dangCho = false;
  bool _daDong = false;
  bool _dungCache = false;
  DateTime? _thoiDiemLuu;

  TrangThai get trangThai => _trangThai;
  String get loi => _loi;
  String get tuKhoa => _tuKhoa;

  /// true khi danh sách đang hiển thị là bản sao đọc từ SQLite vì mất mạng.
  bool get dungCache => _dungCache;
  DateTime? get thoiDiemLuu => _thoiDiemLuu;

  /// Danh sách ĐÃ LỌC để màn hình vẽ. Việc lọc nằm ở đây, không nằm trong
  /// build() của widget — build() có thể bị gọi hàng chục lần mỗi giây.
  List<BaiViet> get danhSach {
    if (_tuKhoa.trim().isEmpty) return _tatCa;
    final k = _tuKhoa.trim().toLowerCase();
    return _tatCa
        .where((b) =>
            b.tieuDe.toLowerCase().contains(k) ||
            b.noiDung.toLowerCase().contains(k))
        .toList();
  }

  int get tongSo => _tatCa.length;

  Future<void> tai({bool lamMoi = false}) async {
    // Đang tải rồi thì đừng gọi chồng lên nhau.
    if (_dangCho) return;
    _dangCho = true;

    // Khi kéo để làm mới, giữ nguyên danh sách cũ trên màn hình
    // thay vì xóa trắng rồi hiện vòng xoay — người dùng đỡ chói mắt.
    if (!lamMoi) {
      _trangThai = TrangThai.dangTai;
      _bao();
    }

    try {
      final kq = await _api.layDanhSach();
      if (_daDong) return;
      _tatCa = kq;
      _loi = '';
      _dungCache = false;
      _thoiDiemLuu = null;
      _trangThai = TrangThai.xong;
      // Ghi bản sao ngoại tuyến; lỗi cache không được làm hỏng kết quả mạng.
      try {
        await _cache.luu(kq, DateTime.now());
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[F8_231A290134] Không ghi được cache: $e');
        }
      }
    } on LoiMang catch (e) {
      if (!_daDong) await _xuLyLoi(e.thongDiep);
    } catch (e) {
      if (!_daDong) await _xuLyLoi('Lỗi không lường trước: $e');
    } finally {
      _dangCho = false;
      _bao();
    }
  }

  Future<void> _xuLyLoi(String thongDiep) async {
    _loi = thongDiep;

    // Chỉ đọc bản sao SQLite khi trong bộ nhớ chưa có dữ liệu nào.
    if (_tatCa.isEmpty) {
      try {
        final daLuu = await _cache.doc();
        if (_daDong) return;
        if (!daLuu.rong) {
          _tatCa = daLuu.danhSach;
          _thoiDiemLuu = daLuu.luuLuc;
          _dungCache = true;
          _trangThai = TrangThai.xong;
          return;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[F8_231A290134] Không đọc được cache: $e');
        }
      }
    }

    // Có dữ liệu cũ thì vẫn hiện, chỉ báo lỗi bằng SnackBar/banner.
    _trangThai = _tatCa.isEmpty ? TrangThai.loi : TrangThai.xong;
  }

  void datTuKhoa(String v) {
    if (v == _tuKhoa) return;
    _tuKhoa = v;
    _bao();
  }

  void xoaLoi() {
    if (_loi.isEmpty) return;
    _loi = '';
    _bao();
  }

  void _bao() {
    if (!_daDong) notifyListeners();
  }

  @override
  void dispose() {
    _daDong = true;
    _api.dong();
    unawaited(_cache.dong());
    super.dispose();
  }
}

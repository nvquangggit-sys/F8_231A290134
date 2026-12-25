// lib/data/dich_vu_api.dart
//
// Tầng gọi mạng. Giống vai trò của DAO ở Lab A12/A13: đây là NƠI DUY NHẤT
// trong app biết tới địa chỉ URL và cách giải mã JSON.
// Màn hình chỉ gọi layDanhSach() / layTacGia() và nhận về model Dart.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/bai_viet.dart';

/// Lỗi của riêng tầng mạng, có thông điệp đọc được bằng tiếng Việt.
/// Ném kiểu này ra ngoài thay vì để SocketException lọt lên màn hình.
class LoiMang implements Exception {
  final String thongDiep;
  const LoiMang(this.thongDiep);

  @override
  String toString() => thongDiep;
}

class DichVuApi {
  // Không để dấu / ở cuối, vì bên dưới ta tự ghép '/posts'.
  static const String _gocMacDinh = 'https://jsonplaceholder.typicode.com';

  // Có thể đổi lúc build debug để thử harness cục bộ:
  // flutter build apk --debug --dart-define=API_GOC=http://10.0.2.2:8080
  // Bản release nộp bài dùng đúng mặc định jsonplaceholder.typicode.com.
  static const String _gocTuMoiTruong =
      String.fromEnvironment('API_GOC', defaultValue: _gocMacDinh);

  // Mạng di động có thể treo rất lâu mà không báo lỗi. Luôn đặt thời gian chờ.
  static const Duration _hanChoMacDinh = Duration(seconds: 15);

  final http.Client _client;
  final Duration _hanCho;
  final String _goc;

  DichVuApi({http.Client? client, Duration? hanCho, String? goc})
      : _client = client ?? http.Client(),
        _hanCho = hanCho ?? _hanChoMacDinh,
        _goc = (goc ?? _gocTuMoiTruong).replaceAll(RegExp(r'/+$'), '');

  /// Số lượng bài tối đa lấy về (mặc định 30 như hướng dẫn Lab F8).
  Future<List<BaiViet>> layDanhSach({int soLuong = 30}) async {
    final uri = Uri.parse('$_goc/posts').replace(
      // Dùng queryParameters thay vì tự nối chuỗi: nó tự mã hóa
      // dấu cách và ký tự tiếng Việt cho đúng.
      queryParameters: {'_limit': '$soLuong'},
    );
    final body = await _get(uri);
    final ds = _giaiMaJson(body, 'Máy chủ trả về dữ liệu không đúng định dạng');
    if (ds is! List) {
      throw const LoiMang('Máy chủ trả về dữ liệu không đúng định dạng');
    }
    return ds
        .whereType<Map<String, dynamic>>()
        .map(BaiViet.fromJson)
        .toList();
  }

  Future<TacGia> layTacGia(int id) async {
    final body = await _get(Uri.parse('$_goc/users/$id'));
    final m = _giaiMaJson(body, 'Không đọc được thông tin tác giả');
    if (m is! Map<String, dynamic>) {
      throw const LoiMang('Không đọc được thông tin tác giả');
    }
    return TacGia.fromJson(m);
  }

  dynamic _giaiMaJson(String body, String thongDiepLoi) {
    try {
      return jsonDecode(body);
    } on FormatException {
      throw LoiMang(thongDiepLoi);
    }
  }

  /// Phần chung của mọi lời gọi GET: bắt lỗi mạng, kiểm tra mã trạng thái,
  /// giải mã UTF-8.
  Future<String> _get(Uri uri) async {
    http.Response res;
    try {
      if (kDebugMode) {
        debugPrint('[F8_231A290134] GET $uri');
      }
      res = await _client.get(uri).timeout(_hanCho);
    } on SocketException catch (e) {
      // Không có mạng, hoặc không phân giải được tên miền.
      if (kDebugMode) debugPrint('[F8_231A290134] SocketException: $e');
      throw const LoiMang(
          'Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.');
    } on TimeoutException catch (e) {
      if (kDebugMode) debugPrint('[F8_231A290134] TimeoutException: $e');
      throw const LoiMang('Máy chủ phản hồi quá chậm. Thử lại sau.');
    } on http.ClientException catch (e) {
      if (kDebugMode) debugPrint('[F8_231A290134] ClientException: $e');
      throw LoiMang('Lỗi kết nối: ${e.message}');
    }
    if (kDebugMode) {
      debugPrint('[F8_231A290134] HTTP ${res.statusCode} $uri');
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
    // res.body giải mã theo charset ghi trong header; nhiều máy chủ ghi sai
    // hoặc không ghi, khiến tiếng Việt thành "Tiá»ng Viá»t".
    // utf8.decode trên bodyBytes là cách chắc chắn.
    try {
      return utf8.decode(res.bodyBytes);
    } on FormatException {
      throw const LoiMang('Dữ liệu máy chủ trả về không đúng UTF-8');
    }
  }

  void dong() => _client.close();
}

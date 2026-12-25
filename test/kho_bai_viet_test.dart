import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:f8_231a290134/data/dich_vu_api.dart';
import 'package:f8_231a290134/data/kho_cache.dart';
import 'package:f8_231a290134/state/kho_bai_viet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Bộ thử nghiệm khép kín: MockClient + SQLite tạm trên đĩa.
class _MoiTruong {
  final Directory thuMuc;
  final String duongDanDb;
  final List<String> nhatKyGoi = [];

  bool loiMang = false;
  bool loi5xx = false;
  int? treMs;
  Completer<void>? cho;
  List<Map<String, dynamic>> duLieu = [
    {
      'id': 1,
      'userId': 1,
      'title': 'Tiêu đề một',
      'body': 'Nội dung một',
    },
    {
      'id': 2,
      'userId': 2,
      'title': 'Hai là số hai',
      'body': 'Có tiếng Việt',
    },
  ];

  _MoiTruong(this.thuMuc, this.duongDanDb);

  int get soLanGoi => nhatKyGoi.length;

  late final DichVuApi api = DichVuApi(
    goc: 'https://vidu.test',
    client: MockClient((req) async {
      nhatKyGoi.add(req.url.toString());
      if (cho != null) await cho!.future;
      if (treMs != null) await Future.delayed(Duration(milliseconds: treMs!));
      if (loiMang) throw const SocketException('mất mạng');
      if (loi5xx) {
        return http.Response.bytes(utf8.encode('{}'), 500);
      }
      final body = req.url.path.startsWith('/users/')
          ? jsonEncode({'id': 1, 'name': 'Nguyễn Văn Tác Giả', 'email': 'tg@vidu.vn'})
          : jsonEncode(duLieu);
      return http.Response.bytes(
        utf8.encode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );

  KhoCache cacheMoi() =>
      KhoCache(factory: databaseFactoryFfi, duongDan: duongDanDb);
}

void main() {
  sqfliteFfiInit();

  late Directory thuMuc;
  late _MoiTruong mt;
  KhoBaiViet? kho;

  setUp(() async {
    thuMuc = await Directory.systemTemp.createTemp('f8_kho_test_');
    mt = _MoiTruong(thuMuc, p.join(thuMuc.path, 'cache.db'));
    kho = null;
  });

  tearDown(() async {
    kho?.dispose();
    if (await thuMuc.exists()) await thuMuc.delete(recursive: true);
  });

  test('trạng thái ban đầu là banDau, tải xong chuyển xong + lưu cache',
      () async {
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    expect(k.trangThai, TrangThai.banDau);

    final trangThais = <TrangThai>[];
    k.addListener(() => trangThais.add(k.trangThai));

    await k.tai();

    expect(k.trangThai, TrangThai.xong);
    expect(k.danhSach, hasLength(2));
    expect(k.tongSo, 2);
    expect(k.loi, isEmpty);
    expect(k.dungCache, isFalse);
    expect(trangThais.first, TrangThai.dangTai);
    expect(trangThais.last, TrangThai.xong);
    expect(mt.soLanGoi, 1);
    expect(mt.nhatKyGoi.single, 'https://vidu.test/posts?_limit=30');

    // Cache đã được ghi thật vào SQLite tạm.
    final k2 = KhoCache(
        factory: databaseFactoryFfi,
        duongDan: p.join(thuMuc.path, 'cache.db'));
    final daLuu = await k2.doc();
    await k2.dong();
    expect(daLuu.danhSach, hasLength(2));
    expect(daLuu.luuLuc, isNotNull);
  });

  test('mất mạng khi chưa có cache → trạng thái lỗi + thông điệp', () async {
    mt.loiMang = true;
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());

    await k.tai();

    expect(k.trangThai, TrangThai.loi);
    expect(k.danhSach, isEmpty);
    expect(k.loi, 'Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.');
    expect(k.dungCache, isFalse);
  });

  test('5xx khi chưa có cache → trạng thái lỗi với thông điệp máy chủ',
      () async {
    mt.loi5xx = true;
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());

    await k.tai();

    expect(k.trangThai, TrangThai.loi);
    expect(k.loi, 'Máy chủ đang lỗi (500). Thử lại sau.');
  });

  test('Thử lại sau lỗi: khi mạng trở lại danh sách hiện bình thường',
      () async {
    mt.loiMang = true;
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k.tai();
    expect(k.trangThai, TrangThai.loi);

    mt.loiMang = false;
    await k.tai();

    expect(k.trangThai, TrangThai.xong);
    expect(k.danhSach, hasLength(2));
    expect(k.loi, isEmpty);
    expect(mt.soLanGoi, 2);
  });

  test('mở app khi mất mạng nhưng đã có cache → đọc bản sao + báo giờ lưu',
      () async {
    // Lần chạy 1: mạng tốt, ghi cache.
    final k1 = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k1.tai();
    k1.dispose();

    // Lần chạy 2: tiến trình mới (kho mới), mạng mất, cùng tệp SQLite.
    mt.loiMang = true;
    final k2 = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k2.tai();

    expect(k2.trangThai, TrangThai.xong);
    expect(k2.danhSach, hasLength(2));
    expect(k2.danhSach.first.tieuDe, 'Tiêu đề một');
    expect(k2.dungCache, isTrue);
    expect(k2.thoiDiemLuu, isNotNull);
    expect(k2.loi, 'Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.');
  });

  test('kéo làm mới thất bại → giữ nguyên danh sách cũ + báo lỗi',
      () async {
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k.tai();
    final truoc = k.danhSach;
    expect(truoc, hasLength(2));

    mt.loiMang = true;
    await k.tai(lamMoi: true);

    expect(k.trangThai, TrangThai.xong);
    expect(k.danhSach, hasLength(2));
    expect(k.danhSach.first.id, truoc.first.id);
    expect(k.loi, 'Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.');
    expect(k.dungCache, isFalse);
  });

  test('kéo làm mới không chuyển về dangTai (không xóa trắng danh sách)',
      () async {
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k.tai();

    mt.cho = Completer<void>();
    final f = k.tai(lamMoi: true);
    await Future.delayed(const Duration(milliseconds: 20));

    expect(k.trangThai, TrangThai.xong);
    expect(k.danhSach, hasLength(2));

    mt.cho!.complete();
    await f;
    expect(k.trangThai, TrangThai.xong);
  });

  test('gõ từ khóa lọc ngay tại máy, KHÔNG gọi lại API', () async {
    mt.duLieu = [
      {
        'id': 1,
        'userId': 1,
        'title': 'Lập trình Flutter',
        'body': 'Học ChangeNotifier'
      },
      {
        'id': 2,
        'userId': 1,
        'title': 'Nấu ăn',
        'body': 'Cà phê sữa và bánh mì'
      },
    ];
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k.tai();
    expect(mt.soLanGoi, 1);

    k.datTuKhoa('flut');
    expect(k.danhSach, hasLength(1));
    expect(k.danhSach.single.id, 1);
    expect(mt.soLanGoi, 1);

    k.datTuKhoa('CÀ PHÊ');
    expect(k.danhSach, hasLength(1));
    expect(k.danhSach.single.id, 2);
    expect(mt.soLanGoi, 1);

    k.datTuKhoa('không khớp');
    expect(k.danhSach, isEmpty);
    expect(k.tongSo, 2);
    expect(mt.soLanGoi, 1);

    k.datTuKhoa('');
    expect(k.danhSach, hasLength(2));
    expect(mt.soLanGoi, 1);
  });

  test('gọi tai() chồng lên nhau khi đang tải bị bỏ qua', () async {
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    mt.cho = Completer<void>();

    final f1 = k.tai();
    final f2 = k.tai();
    final f3 = k.tai(lamMoi: true);
    await Future.delayed(const Duration(milliseconds: 20));
    mt.cho!.complete();
    await Future.wait([f1, f2, f3]);

    expect(mt.soLanGoi, 1);
    expect(k.trangThai, TrangThai.xong);
  });

  test('mạng trở lại sau khi đang xem cache → tải mới, tắt cờ cache',
      () async {
    final k1 = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k1.tai();
    k1.dispose();

    mt.loiMang = true;
    final k2 = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k2.tai();
    expect(k2.dungCache, isTrue);

    mt.loiMang = false;
    mt.duLieu = [
      {'id': 3, 'userId': 1, 'title': 'Bài mới', 'body': 'Mới hoàn toàn'}
    ];
    await k2.tai(lamMoi: true);

    expect(k2.dungCache, isFalse);
    expect(k2.thoiDiemLuu, isNull);
    expect(k2.loi, isEmpty);
    expect(k2.danhSach.single.id, 3);
  });

  test('xoaLoi() xóa lỗi và thông báo cho listener', () async {
    mt.loiMang = true;
    final k = kho = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    await k.tai();
    expect(k.loi, isNotEmpty);

    var bao = 0;
    k.addListener(() => bao++);
    k.xoaLoi();
    expect(k.loi, isEmpty);
    expect(bao, 1);
    k.xoaLoi();
    expect(bao, 1);
  });

  test('dispose khi đang tải không gây notifyListeners sau khi dispose',
      () async {
    final k = KhoBaiViet(api: mt.api, cache: mt.cacheMoi());
    mt.cho = Completer<void>();
    final f = k.tai();
    await Future.delayed(const Duration(milliseconds: 10));

    k.dispose();
    mt.cho!.complete();
    await expectLater(f, completes);
  });
}

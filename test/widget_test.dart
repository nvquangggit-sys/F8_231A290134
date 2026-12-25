import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:f8_231a290134/data/dich_vu_api.dart';
import 'package:f8_231a290134/data/kho_cache.dart';
import 'package:f8_231a290134/main.dart';
import 'package:f8_231a290134/models/bai_viet.dart';
import 'package:f8_231a290134/state/kho_bai_viet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Bản thay thế KhoCache bằng bộ nhớ để widget test chạy trong vùng async giả
/// của Flutter (không vướng I/O SQLite thật). KhoCache thật được kiểm chứng
/// riêng ở test/kho_cache_test.dart và test/kho_bai_viet_test.dart.
class _CacheGia extends KhoCache {
  List<BaiViet> _ds = const [];
  DateTime? _luc;

  _CacheGia()
      : super(
          factory: databaseFactoryFfi,
          duongDan: 'khong_dung_trong_widget_test.db',
        );

  @override
  Future<void> luu(List<BaiViet> ds, DateTime luc) async {
    _ds = List.of(ds);
    _luc = luc;
  }

  @override
  Future<DuLieuCache> doc() async => DuLieuCache(List.of(_ds), _luc);

  @override
  Future<void> xoa() async {
    _ds = const [];
    _luc = null;
  }

  @override
  Future<void> dong() async {}
}

void main() {
  sqfliteFfiInit();

  KhoBaiViet taoKho(MockClient client, {KhoCache? cache}) => KhoBaiViet(
        api: DichVuApi(client: client, goc: 'https://vidu.test'),
        cache: cache ?? _CacheGia(),
      );

  http.Response traDanhSach(List<Map<String, dynamic>> ds) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(ds)),
        200,
        headers: {'content-type': 'application/json'},
      );

  testWidgets('danh sách hiển thị, lọc ngay tại máy không gọi lại API',
      (tester) async {
    var soLanGoi = 0;
    final kho = taoKho(MockClient((req) async {
      soLanGoi++;
      return traDanhSach([
        {'id': 1, 'userId': 1, 'title': 'Lập trình Flutter', 'body': 'ChangeNotifier'},
        {'id': 2, 'userId': 1, 'title': 'Nấu ăn', 'body': 'Cà phê sữa'},
      ]);
    }));
    addTearDown(kho.dispose);

    await tester.pumpWidget(MaterialApp(home: ManDanhSach(kho: kho)));
    await tester.pumpAndSettle();

    expect(find.text('Lập trình Flutter'), findsOneWidget);
    expect(find.text('Nấu ăn'), findsOneWidget);
    expect(find.text('Tổng 2 bài viết'), findsOneWidget);
    expect(soLanGoi, 1);

    await tester.enterText(find.byKey(const Key('o_tim_kiem')), 'flut');
    await tester.pump();
    expect(find.text('Lập trình Flutter'), findsOneWidget);
    expect(find.text('Nấu ăn'), findsNothing);
    expect(find.text('Khớp 1 / 2 bài viết'), findsOneWidget);
    expect(soLanGoi, 1);

    await tester.enterText(find.byKey(const Key('o_tim_kiem')), 'không có');
    await tester.pump();
    expect(find.text('Không có bài viết nào khớp từ khóa.'), findsOneWidget);
    expect(soLanGoi, 1);

    await tester.enterText(find.byKey(const Key('o_tim_kiem')), '');
    await tester.pump();
    expect(find.text('Nấu ăn'), findsOneWidget);
  });

  testWidgets('mất mạng hiện lỗi + nút Thử lại; bấm Thử lại thì có danh sách',
      (tester) async {
    var lan = 0;
    final kho = taoKho(MockClient((req) async {
      lan++;
      if (lan == 1) throw const SocketException('mất mạng');
      return traDanhSach([
        {'id': 7, 'userId': 1, 'title': 'Sau khi thử lại', 'body': 'Thành công'},
      ]);
    }));
    addTearDown(kho.dispose);

    await tester.pumpWidget(MaterialApp(home: ManDanhSach(kho: kho)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('khoi_loi')), findsOneWidget);
    expect(find.text('Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.'),
        findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nut_thu_lai')));
    await tester.pumpAndSettle();

    expect(find.text('Sau khi thử lại'), findsOneWidget);
    expect(find.text('Tổng 1 bài viết'), findsOneWidget);
    expect(lan, 2);
  });

  testWidgets('đang tải lần đầu hiện vòng xoay + chữ Đang tải bài viết…',
      (tester) async {
    final cho = Completer<void>();
    final kho = taoKho(MockClient((req) async {
      await cho.future;
      return traDanhSach([
        {'id': 1, 'userId': 1, 'title': 'Bài một', 'body': 'Nội dung'},
      ]);
    }));
    addTearDown(kho.dispose);

    await tester.pumpWidget(MaterialApp(home: ManDanhSach(kho: kho)));
    await tester.pump();

    expect(find.byKey(const Key('dang_tai')), findsOneWidget);
    expect(find.text('Đang tải bài viết…'), findsOneWidget);

    cho.complete();
    await tester.pumpAndSettle();
    expect(find.text('Bài một'), findsOneWidget);
  });

  testWidgets('mất mạng khi đã có bản sao SQLite → hiện danh sách + banner cache',
      (tester) async {
    var loiMang = false;
    final client = MockClient((req) async {
      if (loiMang) throw const SocketException('mất mạng');
      return traDanhSach([
        {'id': 1, 'userId': 1, 'title': 'Bài đã lưu', 'body': 'Nội dung cũ'},
      ]);
    });
    final cache = _CacheGia();
    final kho = taoKho(client, cache: cache);
    addTearDown(kho.dispose);

    // Lần chạy đầu: nạp được và ghi cache.
    await tester.pumpWidget(MaterialApp(home: ManDanhSach(kho: kho)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('banner_cache')), findsNothing);
    expect(find.text('Bài đã lưu'), findsOneWidget);

    // Giả lập mở lại app khi mất mạng: kho mới, cùng cache, API lỗi.
    loiMang = true;
    final kho2 = taoKho(client, cache: cache);
    addTearDown(kho2.dispose);
    await tester.pumpWidget(
        MaterialApp(key: UniqueKey(), home: ManDanhSach(kho: kho2)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('banner_cache')), findsOneWidget);
    expect(find.textContaining('Đang xem dữ liệu đã lưu lúc'), findsOneWidget);
    expect(find.text('Bài đã lưu'), findsOneWidget);
  });

  testWidgets('API trả về danh sách rỗng → hiện trạng thái rỗng, không phải lỗi',
      (tester) async {
    final kho = taoKho(MockClient((req) async => traDanhSach(const [])));
    addTearDown(kho.dispose);

    await tester.pumpWidget(MaterialApp(home: ManDanhSach(kho: kho)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('khoi_trong')), findsOneWidget);
    expect(find.text('Chưa có bài viết nào.'), findsOneWidget);
    expect(find.byKey(const Key('khoi_loi')), findsNothing);
  });

  testWidgets('màn hình chi tiết hiện chờ rồi hiện tên + email tác giả',
      (tester) async {
    final cho = Completer<void>();
    final api = DichVuApi(
      goc: 'https://vidu.test',
      client: MockClient((req) async {
        await cho.future;
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'id': 2,
            'name': 'Nguyễn Văn Tác Giả',
            'email': 'tacgia@vidu.vn',
          })),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(
      home: ManChiTiet(
        api: api,
        baiViet: const BaiViet(
          id: 5,
          idTacGia: 2,
          tieuDe: 'Tiêu đề chi tiết',
          noiDung: 'Nội dung chi tiết đầy đủ.',
        ),
      ),
    ));
    await tester.pump();

    expect(find.text('Bài #5'), findsOneWidget);
    expect(find.text('Tiêu đề chi tiết'), findsOneWidget);
    expect(find.text('Đang lấy thông tin tác giả…'), findsOneWidget);

    cho.complete();
    await tester.pumpAndSettle();

    expect(find.text('Nguyễn Văn Tác Giả'), findsOneWidget);
    expect(find.text('tacgia@vidu.vn'), findsOneWidget);
    expect(find.text('Nội dung chi tiết đầy đủ.'), findsOneWidget);
  });

  testWidgets('chi tiết khi API tác giả lỗi hiện thông điệp lỗi, không crash',
      (tester) async {
    final api = DichVuApi(
      goc: 'https://vidu.test',
      client: MockClient((_) async => throw const SocketException('mất mạng')),
    );

    await tester.pumpWidget(MaterialApp(
      home: ManChiTiet(
        api: api,
        baiViet: const BaiViet(
            id: 9, idTacGia: 1, tieuDe: 'T', noiDung: 'N'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Không lấy được tác giả:'),
        findsOneWidget);
    expect(find.textContaining('Không có kết nối mạng'),
        findsOneWidget);
  });

  testWidgets(
      'kéo làm mới thất bại → giữ danh sách cũ + SnackBar; bấm Thử lại thì tải lại',
      (tester) async {
    var lan = 0;
    final client = MockClient((req) async {
      lan++;
      if (lan == 2) throw const SocketException('mất mạng');
      return traDanhSach([
        if (lan >= 3)
          {'id': 2, 'userId': 1, 'title': 'Bài mới sau làm mới', 'body': 'Mới'}
        else
          {'id': 1, 'userId': 1, 'title': 'Bài cũ vẫn còn', 'body': 'Cũ'},
      ]);
    });
    final kho = taoKho(client);
    addTearDown(kho.dispose);

    await tester.pumpWidget(MaterialApp(home: ManDanhSach(kho: kho)));
    await tester.pumpAndSettle();
    expect(find.text('Bài cũ vẫn còn'), findsOneWidget);
    expect(lan, 1);

    // Kéo xuống để làm mới: lần gọi thứ 2 thất bại.
    await tester.fling(
        find.byKey(const Key('ds_bai_viet')), const Offset(0, 350), 1000);
    await tester.pumpAndSettle();

    expect(lan, 2);
    expect(find.text('Bài cũ vẫn còn'), findsOneWidget);
    expect(find.text('Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.'),
        findsOneWidget);
    final nutThuLai = find.widgetWithText(SnackBarAction, 'Thử lại');
    expect(nutThuLai, findsOneWidget);

    // Bấm Thử lại trên SnackBar: lần gọi thứ 3 thành công, danh sách đổi mới.
    await tester.tap(nutThuLai);
    await tester.pumpAndSettle();

    expect(lan, 3);
    expect(find.text('Bài mới sau làm mới'), findsOneWidget);
    expect(find.text('Bài cũ vẫn còn'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('bấm Back khi chi tiết đang chờ tác giả → không crash, không gọi lại API',
      (tester) async {
    final choTacGia = Completer<void>();
    var lanGoiApi = 0;
    final api = DichVuApi(
      goc: 'https://vidu.test',
      client: MockClient((req) async {
        lanGoiApi++;
        await choTacGia.future;
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'id': 2,
            'name': 'Nguyễn Văn Tác Giả',
            'email': 'tacgia@vidu.vn',
          })),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ManChiTiet(
                    api: api,
                    baiViet: const BaiViet(
                      id: 5,
                      idTacGia: 2,
                      tieuDe: 'Tiêu đề chi tiết',
                      noiDung: 'Nội dung chi tiết.',
                    ),
                  ),
                ),
              ),
              child: const Text('Mở chi tiết'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Mở chi tiết'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Đang lấy thông tin tác giả…'), findsOneWidget);
    expect(lanGoiApi, 1);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Đang lấy thông tin tác giả…'), findsNothing);
    expect(find.text('Mở chi tiết'), findsOneWidget);

    // Request tác giả hoàn tất SAU khi màn hình chi tiết đã bị huỷ.
    choTacGia.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(lanGoiApi, 1);
  });
}

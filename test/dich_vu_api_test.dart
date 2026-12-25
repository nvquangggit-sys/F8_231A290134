import 'dart:convert';
import 'dart:io';

import 'package:f8_231a290134/data/dich_vu_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

DichVuApi _api(MockClient client, {Duration? hanCho}) => DichVuApi(
      client: client,
      hanCho: hanCho,
      goc: 'https://vidu.test',
    );

http.Response _jsonBytes(String body,
        {int status = 200, String contentType = 'application/json'}) =>
    http.Response.bytes(
      utf8.encode(body),
      status,
      headers: {'content-type': contentType},
    );

Matcher _loiMang(String thongDiep) => isA<LoiMang>()
    .having((e) => e.thongDiep, 'thongDiep', thongDiep);

/// MockClient có đánh dấu lần bị đóng để kiểm chứng DichVuApi.dong().
class _MockClientTheoDoi extends MockClient {
  bool daDong = false;

  _MockClientTheoDoi(super.fn);

  @override
  void close() {
    daDong = true;
    super.close();
  }
}

void main() {
  group('DichVuApi.layDanhSach', () {
    test('gọi đúng URL có _limit=30 và giải mã danh sách', () async {
      late Uri daGoi;
      final client = MockClient((req) async {
        daGoi = req.url;
        return _jsonBytes(jsonEncode([
          {
            'id': 1,
            'userId': 2,
            'title': 'Tiếng Việt có dấu: Cà phê sữa & bánh mì',
            'body': 'Nội dung “đặc biệt” 🎉',
          },
          {
            'id': '2',
            'userId': '9',
            'title': 'Bài hai',
            'body': 'Nội dung hai',
          },
        ]));
      });

      final ds = await _api(client).layDanhSach();

      expect(daGoi.toString(), 'https://vidu.test/posts?_limit=30');
      expect(ds, hasLength(2));
      expect(ds.first.tieuDe, 'Tiếng Việt có dấu: Cà phê sữa & bánh mì');
      expect(ds.first.noiDung, 'Nội dung “đặc biệt” 🎉');
      expect(ds.last.id, 2);
      expect(ds.last.idTacGia, 9);
    });

    test('utf8.decode(bodyBytes) đọc đúng dù header không ghi charset',
        () async {
      // Header cố tình KHÔNG có charset: nếu dùng res.body, gói http sẽ đoán
      // latin-1 và chuỗi tiếng Việt bên dưới sẽ vỡ thành ký tự lạ.
      final client = MockClient((_) async => _jsonBytes(
            jsonEncode([
              {
                'id': 1,
                'userId': 1,
                'title': 'Khu trọ 555 Bình Thạnh – Hẻm 12/5 Nguyễn Xí',
                'body': 'Điện 3.500 đ/kWh · Nước 20.000 đ/m³',
              }
            ]),
            contentType: 'application/json',
          ));

      final ds = await _api(client).layDanhSach();

      expect(ds.single.tieuDe, 'Khu trọ 555 Bình Thạnh – Hẻm 12/5 Nguyễn Xí');
      expect(ds.single.noiDung, 'Điện 3.500 đ/kWh · Nước 20.000 đ/m³');
    });

    test('truyền soLuong khác 30 vào query _limit', () async {
      late Uri daGoi;
      final client = MockClient((req) async {
        daGoi = req.url;
        return _jsonBytes('[]');
      });

      final ds = await _api(client).layDanhSach(soLuong: 12);

      expect(ds, isEmpty);
      expect(daGoi.toString(), 'https://vidu.test/posts?_limit=12');
    });

    test('404 → thông điệp riêng', () async {
      final client = MockClient((_) async => _jsonBytes('{}', status: 404));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(_loiMang('Không tìm thấy dữ liệu (404)')),
      );
    });

    test('5xx → thông điệp riêng kèm mã', () async {
      final client = MockClient((_) async => _jsonBytes('{}', status: 503));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(
            _loiMang('Máy chủ đang lỗi (503). Thử lại sau.')),
      );
    });

    test('mã khác 200 (ví dụ 403) → thông điệp riêng', () async {
      final client = MockClient((_) async => _jsonBytes('{}', status: 403));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(_loiMang('Yêu cầu thất bại (mã 403)')),
      );
    });

    test('SocketException → thông điệp mất mạng', () async {
      final client = MockClient(
          (_) async => throw const SocketException('Failed host lookup'));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(_loiMang('Không có kết nối mạng. Kiểm tra Wi-Fi hoặc 4G.')),
      );
    });

    test('quá hạn chờ → thông điệp chậm, không treo vô hạn', () async {
      final client = MockClient((_) async {
        await Future.delayed(const Duration(milliseconds: 250));
        return _jsonBytes('[]');
      });
      final api = _api(client, hanCho: const Duration(milliseconds: 30));
      await expectLater(
        api.layDanhSach(),
        throwsA(_loiMang('Máy chủ phản hồi quá chậm. Thử lại sau.')),
      );
    });

    test('http.ClientException → thông điệp lỗi kết nối', () async {
      final client =
          MockClient((_) async => throw http.ClientException('bị ngắt'));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(isA<LoiMang>().having((e) => e.thongDiep, 'thongDiep',
            startsWith('Lỗi kết nối: bị ngắt'))),
      );
    });

    test('JSON hỏng → LoiMang, không lọt FormatException', () async {
      final client =
          MockClient((_) async => _jsonBytes('{không phải json'));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(_loiMang('Máy chủ trả về dữ liệu không đúng định dạng')),
      );
    });

    test('JSON là object thay vì mảng → LoiMang', () async {
      final client = MockClient((_) async => _jsonBytes('{"id": 1}'));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(_loiMang('Máy chủ trả về dữ liệu không đúng định dạng')),
      );
    });

    test('UTF-8 hỏng → LoiMang, không lọt FormatException', () async {
      // Body không phải UTF-8 hợp lệ: utf8.decode ném FormatException và
      // tầng mạng phải đổi thành LoiMang có thông điệp tiếng Việt.
      final client = MockClient((_) async => http.Response.bytes(
            const [0xC3, 0x28],
            200,
            headers: {'content-type': 'application/json'},
          ));
      await expectLater(
        _api(client).layDanhSach(),
        throwsA(_loiMang('Dữ liệu máy chủ trả về không đúng UTF-8')),
      );
    });

    test('bỏ phần tử không phải Map trong mảng một cách an toàn', () async {
      final client = MockClient((_) async => _jsonBytes(jsonEncode([
            {'id': 1, 'userId': 1, 'title': 'OK', 'body': 'B'},
            'rác',
            null,
            123,
          ])));
      final ds = await _api(client).layDanhSach();
      expect(ds, hasLength(1));
      expect(ds.single.id, 1);
    });
  });

  group('DichVuApi.layTacGia', () {
    test('gọi đúng /users/{id} và parse tên/email tiếng Việt', () async {
      late Uri daGoi;
      final client = MockClient((req) async {
        daGoi = req.url;
        return _jsonBytes(jsonEncode({
          'id': 4,
          'name': 'Nguyễn Thị Bích Ngọc',
          'email': 'ngoc@vidu.vn',
        }));
      });

      final tg = await _api(client).layTacGia(4);

      expect(daGoi.toString(), 'https://vidu.test/users/4');
      expect(tg.id, 4);
      expect(tg.ten, 'Nguyễn Thị Bích Ngọc');
      expect(tg.email, 'ngoc@vidu.vn');
    });

    test('404 khi tác giả không tồn tại', () async {
      final client = MockClient((_) async => _jsonBytes('{}', status: 404));
      await expectLater(
        _api(client).layTacGia(999),
        throwsA(_loiMang('Không tìm thấy dữ liệu (404)')),
      );
    });

    test('JSON không phải object → thông điệp tác giả', () async {
      final client = MockClient((_) async => _jsonBytes('[]'));
      await expectLater(
        _api(client).layTacGia(1),
        throwsA(_loiMang('Không đọc được thông tin tác giả')),
      );
    });
  });

  test('dong() đóng http.Client bên dưới', () {
    final client = _MockClientTheoDoi((_) async => _jsonBytes('[]'));
    final api = DichVuApi(client: client, goc: 'https://vidu.test');
    expect(client.daDong, isFalse);

    api.dong();

    expect(client.daDong, isTrue);
  });

  test('goc có dấu / cuối vẫn ghép URL đúng (không bị //)', () async {
    late Uri daGoi;
    final client = MockClient((req) async {
      daGoi = req.url;
      return _jsonBytes('[]');
    });
    final api = DichVuApi(client: client, goc: 'https://vidu.test///');
    await api.layDanhSach();
    expect(daGoi.toString(), 'https://vidu.test/posts?_limit=30');
  });
}

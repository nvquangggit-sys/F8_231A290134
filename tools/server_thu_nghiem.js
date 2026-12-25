// tools/server_thu_nghiem.js
//
// Máy chủ giả lập cục bộ dùng cho kiểm thử bổ sung (không nằm trong APK nộp).
// Mô phỏng API giống jsonplaceholder nhưng có tiếng Việt, độ trễ và các mã lỗi
// để kiểm chứng đủ các nhánh trong DichVuApi: 404, 5xx, 403, JSON hỏng,
// mất kết nối giữa chừng, phản hồi chậm (Timeout / Back khi đang tải).
//
// Chạy:  node tools/server_thu_nghiem.js 8765
// Đổi chế độ:  curl "http://localhost:8765/__mode?mode=loi500&treBai=0&treTacGia=0"
//   mode: binhthuong | loi404 | loi500 | loi503 | loi403 | json_hong | sai_dang | ngat
//   treBai / treTacGia: độ trễ mili giây
const http = require('http');

const PORT = Number(process.argv[2] || 8765);

const users = [
  { id: 1, name: 'Nguyễn Việt Quang', email: 'quang@vidu.vn' },
  { id: 2, name: 'Trần Thị Bích Ngọc', email: 'ngoc@vidu.vn' },
  { id: 3, name: 'Lê Hoàng Phúc', email: 'phuc@vidu.vn' },
  { id: 4, name: 'Phạm Thảo Vy', email: 'vy@vidu.vn' },
  { id: 5, name: 'Võ Minh Khôi', email: 'khoi@vidu.vn' },
  { id: 6, name: 'Đặng Thu Hà', email: 'ha@vidu.vn' },
  { id: 7, name: 'Bùi Đức Thịnh', email: 'thinh@vidu.vn' },
  { id: 8, name: 'Hồ Ngọc Mai', email: 'mai@vidu.vn' },
  { id: 9, name: 'Dương Anh Tuấn', email: 'tuan@vidu.vn' },
  { id: 10, name: 'Đỗ Khánh Linh', email: 'linh@vidu.vn' },
];

const dauBai = [
  {
    id: 1,
    userId: 1,
    title: 'Khu trọ 555 Bình Thạnh – Hẻm 12/5 Nguyễn Xí',
    body: 'Phòng mới sơn, có ban công thoáng mát. Giá 3.500.000 đ/tháng, cọc 1 tháng. Liên hệ chủ trọ để xem phòng.',
  },
  {
    id: 2,
    userId: 2,
    title: 'Cà phê sữa & bánh mì – “đặc biệt” 🎉',
    body: 'Thực đơn sáng: cà phê sữa đá 20.000 đ, bánh mì chả cá 25.000 đ. Mở cửa 6:00 – 10:30 mỗi ngày.',
  },
  {
    id: 3,
    userId: 3,
    title: 'Lập trình Flutter: ChangeNotifier và ListenableBuilder',
    body: 'Kho dữ liệu kế thừa ChangeNotifier, gọi notifyListeners() sau mỗi lần đổi dữ liệu. Widget nghe bằng ListenableBuilder.',
  },
  {
    id: 4,
    userId: 4,
    title: 'Điện 3.500 đ/kWh · Nước 20.000 đ/m³',
    body: 'Hóa đơn điện nước tính theo chỉ số công tơ. Số tiền làm tròn đến 1.000 đ. Không phụ thu khác.',
  },
  {
    id: 5,
    userId: 5,
    title: 'Tiếng Việt có dấu: ă â đ ê ô ơ ư – Á À Ả Ã Ạ',
    body: 'Kiểm thử UTF-8: <b>không phải HTML</b>, “ngoặc kép”, dấu & và emoji 🎉🚀. Dòng 1\nDòng 2 sau xuống dòng.',
  },
];

const posts = [...dauBai];
for (let i = 6; i <= 30; i++) {
  posts.push({
    id: i,
    userId: ((i - 1) % 10) + 1,
    title: `Bài viết số ${i} – Kiểm thử hiển thị tiếng Việt`,
    body: `Nội dung bài ${i}: danh sách 30 bài viết lấy từ máy chủ thử nghiệm. Từ khóa đặc biệt: Flutter, SQLite, ngoại tuyến.`,
  });
}

let mode = 'binhthuong';
let treBai = 0;
let treTacGia = 0;

function log(...args) {
  console.log(new Date().toISOString(), ...args);
}

function guiJson(res, status, body, contentType = 'application/json') {
  const data = Buffer.from(typeof body === 'string' ? body : JSON.stringify(body), 'utf8');
  res.writeHead(status, {
    // Cố tình KHÔNG ghi charset để kiểm chứng utf8.decode(res.bodyBytes).
    'Content-Type': contentType,
    'Content-Length': data.length,
  });
  res.end(data);
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const path = url.pathname;

  if (path === '/__mode') {
    if (url.searchParams.has('mode')) mode = url.searchParams.get('mode');
    if (url.searchParams.has('treBai')) treBai = Math.max(0, Number(url.searchParams.get('treBai')) || 0);
    if (url.searchParams.has('treTacGia')) treTacGia = Math.max(0, Number(url.searchParams.get('treTacGia')) || 0);
    if (url.searchParams.has('reset')) {
      mode = 'binhthuong';
      treBai = 0;
      treTacGia = 0;
    }
    log('MODE', JSON.stringify({ mode, treBai, treTacGia }));
    guiJson(res, 200, { mode, treBai, treTacGia });
    return;
  }

  if (path === '/posts') {
    const limit = Number(url.searchParams.get('_limit') || 30);
    log(`GET /posts?_limit=${limit}`, `mode=${mode}`, `treBai=${treBai}`);
    if (mode === 'ngat') {
      log('NGAT KET NOI');
      req.socket.destroy();
      return;
    }
    const traLoi = () => {
      if (mode === 'loi404') return guiJson(res, 404, { loi: 'khong tim thay' });
      if (mode === 'loi500') return guiJson(res, 500, { loi: 'may chu loi' });
      if (mode === 'loi503') return guiJson(res, 503, { loi: 'may chu qua tai' });
      if (mode === 'loi403') return guiJson(res, 403, { loi: 'khong co quyen' });
      if (mode === 'json_hong') return guiJson(res, 200, '{khong phai json');
      if (mode === 'sai_dang') return guiJson(res, 200, { id: 1, title: 'khong phai mang' });
      if (mode === 'rong') return guiJson(res, 200, []);
      guiJson(res, 200, posts.slice(0, Math.max(0, Math.min(limit, 30))));
    };
    if (treBai > 0) setTimeout(traLoi, treBai);
    else traLoi();
    return;
  }

  const mUser = path.match(/^\/users\/(\d+)$/);
  if (mUser) {
    const id = Number(mUser[1]);
    log(`GET /users/${id}`, `mode=${mode}`, `treTacGia=${treTacGia}`);
    if (mode === 'ngat') {
      req.socket.destroy();
      return;
    }
    const traLoi = () => {
      if (mode === 'loi404') return guiJson(res, 404, { loi: 'khong tim thay' });
      if (mode === 'loi500') return guiJson(res, 500, { loi: 'may chu loi' });
      if (mode === 'loi403') return guiJson(res, 403, { loi: 'khong co quyen' });
      if (mode === 'json_hong') return guiJson(res, 200, '{khong phai json');
      const u = users.find((x) => x.id === id);
      if (!u) return guiJson(res, 404, { loi: 'khong tim thay' });
      guiJson(res, 200, u);
    };
    if (treTacGia > 0) setTimeout(traLoi, treTacGia);
    else traLoi();
    return;
  }

  log('GET', req.url, '-> 404');
  guiJson(res, 404, { loi: 'khong tim thay' });
});

server.listen(PORT, '0.0.0.0', () => {
  log(`Máy chủ thử nghiệm đang nghe cổng ${PORT}`);
});

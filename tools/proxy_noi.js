// tools/proxy_noi.js
//
// Proxy CONNECT cục bộ chỉ dùng cho môi trường máy ảo trên máy này.
// Lý do: QEMU trên máy hiện tại bị từ chối kết nối trực tiếp tới cổng 443
// (cổng 80 vẫn thông). Proxy nhận CONNECT từ máy ảo rồi mở kết nối TCP từ
// tiến trình Node trên máy thật tới đích; TLS vẫn do app và máy chủ tự bắt
// tay đầu-cuối, proxy chỉ chuyển byte. Không can thiệp gì vào APK hay mã app.
// 10.0.2.2 (cổng host của máy ảo) được ánh xạ về 127.0.0.1 để máy chủ thử
// nghiệm trên máy thật nhận được yêu cầu.
//
// Chạy: node tools/proxy_noi.js 8888
const http = require('http');
const net = require('net');

const PORT = Number(process.argv[2] || 8888);
// Độ trễ nhân tạo (ms) trước khi mở kết nối tới đích, đổi được lúc đang chạy
// qua http://127.0.0.1:8888/__tre?ms=2500 để chụp vòng xoay / thử Back.
let treMs = 0;

function log(...args) {
  console.log(new Date().toISOString(), ...args);
}

function guiJson(res, status, body) {
  const data = Buffer.from(JSON.stringify(body), 'utf8');
  res.writeHead(status, {
    'Content-Type': 'application/json',
    'Content-Length': data.length,
  });
  res.end(data);
}

function dichDen(host, port) {
  // 10.0.2.2 trong máy ảo là alias tới loopback của máy thật.
  const hostThat = host === '10.0.2.2' ? '127.0.0.1' : host;
  return { host: hostThat, port };
}

const server = http.createServer((req, res) => {
  if (req.url.startsWith('/__tre')) {
    const u = new URL(req.url, 'http://127.0.0.1');
    if (u.searchParams.has('ms')) {
      treMs = Math.max(0, Number(u.searchParams.get('ms')) || 0);
    }
    log('TRE', treMs);
    guiJson(res, 200, { treMs });
    return;
  }
  // Dự phòng cho yêu cầu HTTP thường (không qua CONNECT).
  let dich;
  try {
    const u = new URL(req.url);
    dich = dichDen(u.hostname, Number(u.port || 80));
  } catch (e) {
    res.writeHead(400);
    res.end('URL khong hop le');
    return;
  }
  log('HTTP', req.method, req.url, '->', `${dich.host}:${dich.port}`);
  const upstream = http.request(
    {
      host: dich.host,
      port: dich.port,
      method: req.method,
      path: new URL(req.url).pathname + new URL(req.url).search,
      headers: req.headers,
    },
    (up) => {
      res.writeHead(up.statusCode || 502, up.headers);
      up.pipe(res);
    },
  );
  upstream.on('error', (err) => {
    log('HTTP LOI', req.url, err.message);
    if (!res.headersSent) res.writeHead(502);
    res.end('Loi proxy: ' + err.message);
  });
  req.pipe(upstream);
});

server.on('connect', (req, clientSocket, head) => {
  const tmp = req.url;
  const idx = tmp.lastIndexOf(':');
  const host = idx > 0 ? tmp.slice(0, idx) : tmp;
  const port = idx > 0 ? Number(tmp.slice(idx + 1)) : 443;
  const dich = dichDen(host, port);
  log('CONNECT', tmp, '->', `${dich.host}:${dich.port}`);

  const batDau = () => {
    const upstream = net.connect(dich.port, dich.host, () => {
      clientSocket.write('HTTP/1.1 200 Connection Established\r\n\r\n');
      if (head && head.length) upstream.write(head);
      upstream.pipe(clientSocket);
      clientSocket.pipe(upstream);
    });
    upstream.on('error', (err) => {
      log('CONNECT LOI', tmp, err.message);
      clientSocket.end('HTTP/1.1 502 Bad Gateway\r\n\r\n');
    });
    clientSocket.on('error', () => upstream.destroy());
  };
  if (treMs > 0) setTimeout(batDau, treMs);
  else batDau();
});

server.listen(PORT, '127.0.0.1', () => {
  log(`Proxy CONNECT cục bộ nghe 127.0.0.1:${PORT}`);
});

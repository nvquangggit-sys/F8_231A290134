// tools/do_thoi_luong_mp4.js — đọc thời lượng video MP4 không cần ffprobe.
// Dùng: node tools/do_thoi_luong_mp4.js docs/F8_231A290134_demo.mp4
const fs = require('fs');
const path = process.argv[2];
if (!path) { console.error('Thieu duong dan mp4'); process.exit(1); }
const buf = fs.readFileSync(path);
function timMvhd(start, end) {
  let i = start;
  while (i + 8 <= end) {
    let size = buf.readUInt32BE(i);
    const type = buf.toString('ascii', i + 4, i + 8);
    let header = 8;
    if (size === 1) { size = Number(buf.readBigUInt64BE(i + 8)); header = 16; }
    if (size === 0) size = end - i;
    if (size < header) break;
    if (type === 'moov' || type === 'trak' || type === 'mdia') {
      const kq = timMvhd(i + header, i + size);
      if (kq) return kq;
    }
    if (type === 'mvhd') {
      const version = buf[i + header];
      let timescale, duration;
      if (version === 1) {
        timescale = buf.readUInt32BE(i + header + 4 + 16);
        duration = Number(buf.readBigUInt64BE(i + header + 4 + 20));
      } else {
        timescale = buf.readUInt32BE(i + header + 4 + 8);
        duration = buf.readUInt32BE(i + header + 4 + 12);
      }
      return { timescale, duration };
    }
    if (type === 'tkhd') {
      const version = buf[i + header];
      const base = i + header + (version === 1 ? 0 : 4);
      const w = buf.readUInt32BE(i + header + (version === 1 ? 76 : 72)) / 65536;
      const h = buf.readUInt32BE(i + header + (version === 1 ? 80 : 76)) / 65536;
      if (!globalThis.__res) globalThis.__res = `${w}x${h}`;
    }
    i += size;
  }
  return null;
}
const kq = timMvhd(0, buf.length);
if (!kq) { console.error('Khong tim thay mvhd'); process.exit(2); }
const giay = kq.duration / kq.timescale;
console.log(JSON.stringify({
  file: path,
  bytes: buf.length,
  timescale: kq.timescale,
  durationTicks: kq.duration,
  durationSeconds: Number(giay.toFixed(3)),
  durationText: `${Math.floor(giay / 60)}:${String(Math.floor(giay % 60)).padStart(2, '0')}`,
  resolution: globalThis.__res || 'khong ro',
  duoi2Phut: giay < 120,
}, null, 2));

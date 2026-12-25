# tools/quay_video.ps1
# Kịch bản quay video demo Lab F8 (APK release, dữ liệu thật jsonplaceholder).
# Chạy trên máy ảo đã cài apk/F8_231A290134_release.apk và proxy cục bộ
# (tools/proxy_noi.js) đang chạy. Thời lượng mục tiêu ~75 giây (< 2 phút).
param(
  [string]$Adb = "C:\Users\nvqua\AppData\Local\Android\Sdk\platform-tools\adb.exe",
  [string]$OutFile = "E:\LTDiDong\F8_231A290134\docs\F8_231A290134_demo.mp4",
  [string]$LogFile = "E:\LTDiDong\F8_231A290134\docs\logs\video_timeline.txt"
)

$pkg = "vn.edu.vhu.ltdd.f8_231a290134"
$activity = "$pkg/.MainActivity"
$proxyTre = "http://127.0.0.1:8888/__tre?ms="
$ErrorActionPreference = "Continue"

function Tre([int]$ms) {
  try { Invoke-WebRequest -Uri "$proxyTre$ms" -UseBasicParsing -TimeoutSec 5 | Out-Null } catch {}
}

function A {
  param([Parameter(ValueFromRemainingArguments = $true)]$Args2)
  & $Adb @Args2 2>$null | Out-Null
}

if (Test-Path $LogFile) { Remove-Item $LogFile -Force }
$sw = [System.Diagnostics.Stopwatch]::new()

function Mark([string]$s) {
  $line = "{0,6:N1}s  {1}" -f $sw.Elapsed.TotalSeconds, $s
  $line | Tee-Object -FilePath $LogFile -Append
}

# ---- Chuẩn bị trước khi bấm quay ----
Tre 0
A shell cmd connectivity airplane-mode disable
Start-Sleep -Seconds 7
A shell pm clear $pkg
Start-Sleep -Milliseconds 500
A shell am start -n $activity
Start-Sleep -Seconds 9
# Đặt độ trễ 2,5 giây cho kết nối mới để thấy rõ trạng thái "đang tải" ở màn chi tiết.
Tre 2500

A shell input keyevent KEYCODE_WAKEUP
$rec = Start-Process -FilePath $Adb -ArgumentList @(
  "shell", "screenrecord", "--size", "720x1600", "--bit-rate", "2500000",
  "--time-limit", "115", "/sdcard/f8_demo.mp4"
) -PassThru -WindowStyle Hidden

$sw.Start()
Start-Sleep -Milliseconds 2000
Mark "bat dau quay - danh sach 30 bai tu jsonplaceholder"

# 1) Cuộn danh sách
A shell input swipe 540 1900 540 800 450
Start-Sleep -Milliseconds 1500
Mark "cuon danh sach"

# 2) Mở chi tiết bài #2 -> đang tải tác giả -> hiện tác giả
A shell input tap 540 950
Start-Sleep -Milliseconds 1350
Mark "chi tiet bai #2 - dang lay thong tin tac gia"
Start-Sleep -Milliseconds 3250
Mark "chi tiet da hien ten + email tac gia"
Start-Sleep -Milliseconds 1500
A shell input keyevent 4
Tre 0
Start-Sleep -Milliseconds 1500
Mark "quay lai danh sach"

# 3) Lọc tại máy
A shell input tap 540 345
Start-Sleep -Milliseconds 600
A shell input text "qui%sest"
Start-Sleep -Milliseconds 1500
Mark "loc tai may: qui est -> 1 / 30 bai"
Start-Sleep -Milliseconds 1200
for ($i = 0; $i -lt 7; $i++) { A shell input keyevent KEYCODE_DEL }
Start-Sleep -Milliseconds 800
A shell input keyevent 4
Start-Sleep -Milliseconds 500
Mark "xoa tu khoa, hien lai 30 bai"

# 4) Kéo làm mới thành công
Tre 1500
A shell input swipe 540 700 540 1750 500
Start-Sleep -Milliseconds 2600
Tre 0
Start-Sleep -Milliseconds 800
Mark "keo lam moi thanh cong"

# 5) Bật máy bay khi đã có danh sách -> kéo làm mới thất bại, giữ danh sách cũ
A shell cmd connectivity airplane-mode enable
Start-Sleep -Milliseconds 2000
Mark "bat che do may bay"
A shell input swipe 540 700 540 1750 500
Start-Sleep -Milliseconds 3500
Mark "SnackBar loi mat mang + giu nguyen danh sach cu"

# 6) Mở lại app khi mất mạng -> đọc cache SQLite
A shell am force-stop $pkg
Start-Sleep -Milliseconds 300
A shell am start -n $activity
Start-Sleep -Milliseconds 4800
Mark "mo lai app khi may bay: doc cache SQLite + banner"
Start-Sleep -Milliseconds 3500

# 7) Tắt máy bay -> kéo làm mới -> banner cache biến mất
A shell cmd connectivity airplane-mode disable
Start-Sleep -Milliseconds 8000
Mark "tat may bay, mang tro lai"
A shell input swipe 540 700 540 1750 500
Start-Sleep -Milliseconds 3200
Mark "keo lam moi thanh cong, banner cache tat"
Start-Sleep -Milliseconds 1000

# 8) Xóa dữ liệu, mở lần đầu khi máy bay -> màn hình lỗi mất mạng -> tắt máy bay -> Thử lại
A shell cmd connectivity airplane-mode enable
Start-Sleep -Milliseconds 2000
Mark "bat lai may bay, xoa du lieu de thu lan dau"
A shell pm clear $pkg
Start-Sleep -Milliseconds 500
A shell am start -n $activity
Start-Sleep -Milliseconds 5200
Mark "man hinh loi: Khong co ket noi mang + nut Thu lai"
Start-Sleep -Milliseconds 3000
A shell cmd connectivity airplane-mode disable
Start-Sleep -Milliseconds 8000
Mark "tat may bay, co mang tro lai"
A shell input tap 540 1482
Start-Sleep -Milliseconds 4300
Mark "bam Thu lai thanh cong -> danh sach 30 bai"
Start-Sleep -Milliseconds 2500

# ---- Kết thúc ----
A shell "pkill -INT screenrecord"
Start-Sleep -Milliseconds 2500
Mark "ket thuc quay"
$sw.Stop()
& $Adb shell ls -l /sdcard/f8_demo.mp4 2>&1 | ForEach-Object { $_.ToString() }
if (Test-Path $OutFile) { Remove-Item $OutFile -Force }
& $Adb pull /sdcard/f8_demo.mp4 $OutFile 2>&1 | Out-Null
if (Test-Path $OutFile) {
  "Da keo video: $OutFile ($((Get-Item $OutFile).Length) bytes)" | Tee-Object -FilePath $LogFile -Append
}

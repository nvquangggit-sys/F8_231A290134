# tools/quay_video.ps1
# Kich ban quay video demo Lab F8 (APK release, API that jsonplaceholder).
#
# Chay tren may ao da cai apk/F8_231A290134_release.apk, proxy tools/proxy_noi.js
# dang chay o cong 8888 va may ao khoi dong voi -http-proxy http://127.0.0.1:8888.
# Toan bo script la ASCII (PowerShell 5.1 doc .ps1 khong BOM theo ANSI); noi dung
# man hinh duoc doc tu XML cua uiautomator (UTF-8) qua file tam.
#
# Nguyen tac: moi thao tac deu CHO GIAO DIEN THAT qua uiautomator (khong ngu co
# dinh sau pm clear), nen may chay cham luc nao cung khong bi lech canh.
param(
  [string]$AdbPath = "C:\Users\nvqua\AppData\Local\Android\Sdk\platform-tools\adb.exe",
  [string]$Pkg = "vn.edu.vhu.ltdd.f8_231a290134",
  [string]$OutFile = "E:\LTDiDong\F8_231A290134\docs\F8_231A290134_demo.mp4",
  [string]$LogFile = "E:\LTDiDong\F8_231A290134\docs\logs\video_moc_quay.txt",
  [string]$TempDir = "$env:TEMP\f8_quay",
  [int]$TimeLimit = 124,
  [string]$ProxyTre = "http://127.0.0.1:8888/__tre?ms=",
  [string]$ProxyLog = "C:\Users\nvqua\AppData\Local\Temp\opencode\lab_f8\video_proxy.log"
)

$ErrorActionPreference = "Continue"
$activity = "$Pkg/.MainActivity"
$recDeviceFile = "/sdcard/f8_demo_take.mp4"
$uiFile = Join-Path $TempDir "ui.xml"
$script:marks = New-Object System.Collections.Generic.List[string]
$script:sw = [System.Diagnostics.Stopwatch]::new()

# ---- Cac cau chu tren giao dien, viet duoi dang \uXXXX de script thuan ASCII ----
$pList = "sunt aut facere"
$pTong30 = "T\u1ed5ng 30 b\u00e0i vi\u1ebft"
$pLoc1 = "Kh\u1edbp 1 / 30 b\u00e0i vi\u1ebft"
$pRong = "Kh\u00f4ng c\u00f3 b\u00e0i vi\u1ebft n\u00e0o kh\u1edbp t\u1eeb kh\u00f3a\."
$pLoi = "Kh\u00f4ng c\u00f3 k\u1ebft n\u1ed1i m\u1ea1ng\. Ki\u1ec3m tra Wi-Fi ho\u1eb7c 4G\."
$pBanner = "\u0110ang xem d\u1eef li\u1ec7u \u0111\u00e3 l\u01b0u l\u00fac \d{2}/\d{2}/\d{4} \d{2}:\d{2}:\d{2} \(kh\u00f4ng c\u00f3 m\u1ea1ng\)\."

function Mark([string]$s) {
  $line = "{0,6:N1}s  {1}" -f $script:sw.Elapsed.TotalSeconds, $s
  $script:marks.Add($line)
  Write-Output $line
}

function LuuMoc {
  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add("# Moc thoi gian thuc (giay, tu luc bat dau screenrecord) - tools/quay_video.ps1")
  $lines.Add("# Day la dong ho luc quay, khong phai thoi luong MP4; moi truong thoi gian tren video xem video_timeline.txt")
  foreach ($m in $script:marks) { $lines.Add($m) }
  [System.IO.File]::WriteAllLines($LogFile, $lines.ToArray(), (New-Object System.Text.UTF8Encoding($false)))
}

function Adb {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$a)
  & $AdbPath @a 2>$null | Out-Null
}

function Tre([int]$ms) {
  try {
    Invoke-WebRequest -Uri "$ProxyTre$ms" -UseBasicParsing -TimeoutSec 5 | Out-Null
  } catch {
    Mark "CANH BAO: khong dieu khien duoc proxy /__tre?ms=$ms"
  }
}

# Doc cay giao dien hien tai (UTF-8) qua uiautomator dump + adb pull.
# Xoa file cu truoc khi dump de khong bao gio doc nham ban cu.
function UiRaw {
  Remove-Item -LiteralPath $uiFile -Force -ErrorAction SilentlyContinue
  & $AdbPath shell "rm -f /sdcard/f8_ui.xml; uiautomator dump /sdcard/f8_ui.xml >/dev/null 2>&1" 2>$null | Out-Null
  & $AdbPath pull /sdcard/f8_ui.xml $uiFile 2>$null | Out-Null
  if (Test-Path -LiteralPath $uiFile) {
    return [System.IO.File]::ReadAllText($uiFile, [System.Text.Encoding]::UTF8)
  }
  return ""
}

# Lap lai dump cho toi khi dieu kien tren cay giao dien dung (hoac het gio).
function ChoUi {
  param([scriptblock]$DieuKien, [double]$ToiDa = 40)
  $batDau = $script:sw.Elapsed.TotalSeconds
  while (($script:sw.Elapsed.TotalSeconds - $batDau) -lt $ToiDa) {
    $raw = UiRaw
    if ($raw -and (& $DieuKien $raw)) { return $true }
  }
  return $false
}

# Mang that su san sang: co default network dang hoat dong, agent da VALIDATED
# va may ao ping duoc host 10.0.2.2 (luc bat may bay: "Active default network:
# none", khong co NetworkAgentInfo, ping bao Network is unreachable).
# KHONG dung "grep -c IS_VALIDATED": cac dong NetworkOffer van chua chu do.
function DangOnline {
  $c = (& $AdbPath shell dumpsys connectivity 2>$null | Out-String)
  if ($c -notmatch 'Active default network: \d+') { return $false }
  if ($c -notmatch 'NetworkAgentInfo\{[^\r\n]*IS_VALIDATED') { return $false }
  $p = & $AdbPath shell "ping -c 1 -W 2 10.0.2.2 >/dev/null 2>&1 && echo F8PING" 2>$null
  return (($p | Out-String) -match 'F8PING')
}

function SoDongLog {
  if (Test-Path -LiteralPath $ProxyLog) {
    return ((Get-Content -LiteralPath $ProxyLog -ErrorAction SilentlyContinue) | Measure-Object -Line).Lines
  }
  return -1
}

function ChoOnline {
  param([double]$ToiDa = 35)
  $batDau = $script:sw.Elapsed.TotalSeconds
  while (($script:sw.Elapsed.TotalSeconds - $batDau) -lt $ToiDa) {
    if (DangOnline) { return $true }
    Start-Sleep -Milliseconds 450
  }
  return $false
}

# =====================================================================
# 0) Chuan bi truoc khi bat dau quay
# =====================================================================
if (Test-Path -LiteralPath $TempDir) { Remove-Item -LiteralPath $TempDir -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Path $TempDir -Force | Out-Null
if (Test-Path -LiteralPath $LogFile) { Remove-Item -LiteralPath $LogFile -Force }

Tre 0
Adb shell cmd connectivity airplane-mode disable
if (-not (ChoOnline 30)) { Write-Output "CANH BAO: mang chua VALIDATED truoc khi quay" }
Adb shell svc power stayon true
Adb shell input keyevent KEYCODE_WAKEUP
Adb shell am force-stop $Pkg
Adb shell pm clear $Pkg
Start-Sleep -Milliseconds 400
Adb shell am start -n $activity
if (-not (ChoUi { param($r) $r -match $pList } 45)) {
  Write-Output "LOI: khong thay danh sach truoc khi quay"
  exit 1
}
Start-Sleep -Milliseconds 900

# =====================================================================
# 1) Bat dau quay: man hinh dang la danh sach 30 bai that
# =====================================================================
$recOut = Join-Path $TempDir "screenrecord.out.txt"
$recErr = Join-Path $TempDir "screenrecord.err.txt"
$recArgs = @("shell", "screenrecord", "--size", "720x1600", "--bit-rate", "3000000", "--time-limit", "$TimeLimit", $recDeviceFile)
Start-Process -FilePath $AdbPath -ArgumentList $recArgs -PassThru -WindowStyle Hidden -RedirectStandardOutput $recOut -RedirectStandardError $recErr | Out-Null
$script:sw.Start()
Start-Sleep -Milliseconds 1500
Mark "mo dau: danh sach 30 bai that tu jsonplaceholder (APK release)"

# Cuon xuong roi cuon lai ve dau danh sach
Adb shell input swipe 540 1900 540 1100 400
Start-Sleep -Milliseconds 1000
Mark "cuon danh sach xuong duoi"
Adb shell input swipe 540 1100 540 1900 400
Start-Sleep -Milliseconds 900
Mark "cuon ve dau danh sach"
Start-Sleep -Milliseconds 300

# =====================================================================
# 2) Loc tai may: 'qui est' -> 1/30, them 'zzz' -> rong, xoa -> 30 bai
# =====================================================================
Adb shell input tap 540 345
Start-Sleep -Milliseconds 650
Mark "cham o loc de go tu khoa"
Adb shell input text "qui%sest"
Start-Sleep -Milliseconds 650
if (ChoUi { param($r) ($r -match $pLoc1) -and ($r -match 'qui est esse') -and ($r -notmatch $pList) } 10) {
  Mark "loc tai may: 'qui est' -> khop 1 / 30 bai viet (khong goi API)"
} else {
  Mark "CB: khong thay ket qua loc 1 / 30"
}
Start-Sleep -Milliseconds 500

Adb shell input text "zzz"
Start-Sleep -Milliseconds 650
if (ChoUi { param($r) $r -match $pRong } 10) {
  Mark "them 'zzz' -> khong co bai viet nao khop tu khoa"
} else {
  Mark "CB: khong thay trang thai rong theo tu khoa"
}
Start-Sleep -Milliseconds 500

# Xoa 10 ky tu cua 'qui estzzz' bang mot lan gui 11 phim Delete
Adb shell input keyevent 67 67 67 67 67 67 67 67 67 67 67
Start-Sleep -Milliseconds 500
if (ChoUi { param($r) ($r -match $pList) -and ($r -match $pTong30) -and ($r -notmatch 'qui estzzz') } 10) {
  Mark "xoa tu khoa -> danh sach 30 bai tro lai"
} else {
  Mark "CB: khong thay danh sach 30 bai sau khi xoa tu khoa"
}
Start-Sleep -Milliseconds 500
Adb shell input keyevent 4
Start-Sleep -Milliseconds 700

# =====================================================================
# 3) Chi tiet bai #2: doi ket noi keep-alive cu het han (idleTimeout 15s
#    cua HttpClient) de /users/2 phai mo ket noi moi; proxy tre 3,5s.
# =====================================================================
$conThieu = 16.5 - $script:sw.Elapsed.TotalSeconds
if ($conThieu -gt 0) {
  Mark ("cho {0:N1}s de ket noi keep-alive cu dong han" -f $conThieu)
  Start-Sleep -Milliseconds ([int]($conThieu * 1000))
}
Tre 3500
Start-Sleep -Milliseconds 150
$logTruocTap = SoDongLog
Adb shell input tap 540 916
# Trong luc proxy giu ket noi 3,5 giay, man hinh chi tiet dang o trang thai
# "Dang lay thong tin tac gia...". (Khong goi uiautomator dump luc nay: no cho
# giao dien "idle" nen bi vong xoay lam treo ~5 giay va bo lo trang thai.)
Start-Sleep -Milliseconds 800
$logSauTap = SoDongLog
if (($logTruocTap -ge 0) -and ($logSauTap -gt $logTruocTap)) {
  Mark "chi tiet Bai #2: co CONNECT moi -> proxy tre 3,5 giay (man hinh dang lay thong tin tac gia)"
} else {
  Mark "CB: khong thay CONNECT moi trong log proxy - chi tiet co the da tai ngay"
}
if (ChoUi { param($r) ($r -match 'Leanne Graham') -and ($r -match 'Sincere@april\.biz') } 25) {
  Mark "chi tiet da hien tac gia: Leanne Graham + Sincere@april.biz"
} else {
  Mark "CB: khong thay ten/email tac gia"
}
Start-Sleep -Milliseconds 1300
Tre 0
Start-Sleep -Milliseconds 200
Adb shell input keyevent 4
Start-Sleep -Milliseconds 700
if (ChoUi { param($r) ($r -match $pList) -and ($r -notmatch 'Leanne Graham') } 12) {
  Mark "bam Back -> ve danh sach 30 bai"
} else {
  Mark "CB: khong ve duoc danh sach sau khi Back"
}

# =====================================================================
# 4) Keo lam moi khi dang co mang: vong xoay tren danh sach cu -> xong
# =====================================================================
Tre 0
Start-Sleep -Milliseconds 300
Adb shell input swipe 540 700 540 1750 500
Start-Sleep -Milliseconds 2600
$raw = UiRaw
if (($raw -match $pList) -and ($raw -match $pTong30) -and ($raw -notmatch $pLoi) -and ($raw -notmatch 'Connection')) {
  Mark "keo lam moi thanh cong, danh sach 30 bai giu nguyen"
} else {
  Mark "CB: khong xac nhan duoc lam moi thanh cong"
}
Start-Sleep -Milliseconds 700

# =====================================================================
# 5) Bat che do may bay -> keo lam moi that bai -> SnackBar + giu danh sach
# =====================================================================
Adb shell cmd connectivity airplane-mode enable
Start-Sleep -Milliseconds 2600
Mark "bat che do may bay (bieu tuong may bay tren thanh trang thai)"
Adb shell input swipe 540 700 540 1750 500
Start-Sleep -Milliseconds 950
$raw = UiRaw
if (($raw -match $pLoi) -and ($raw -match $pList)) {
  Mark "keo lam moi khi may bay that bai: SnackBar bao mat mang + danh sach cu con nguyen"
} elseif ($raw -match 'Connection') {
  Mark "CB: SnackBar bao Loi ket noi (ClientException) thay vi mat mang"
} else {
  Mark "CB: khong thay SnackBar mat mang tren man hinh"
}
Start-Sleep -Milliseconds 1200

# =====================================================================
# 6) Force-stop roi mo lai app khi van bat may bay -> doc cache SQLite + banner
# =====================================================================
Adb shell am force-stop $Pkg
Start-Sleep -Milliseconds 350
Mark "force-stop app, chuan bi mo lai khi van bat may bay"
Adb shell am start -n $activity
if (ChoUi { param($r) ($r -match $pBanner) -and ($r -match $pList) } 40) {
  Mark "mo lai app khi may bay: doc cache SQLite + banner 'dang xem du lieu da luu luc ...'"
} else {
  Mark "CB: khong thay banner cache ngoai tuyen"
}
Start-Sleep -Milliseconds 3400

# =====================================================================
# 7) Tat may bay -> cho mang tro lai -> keo lam moi -> banner cache bien mat
# =====================================================================
Adb shell cmd connectivity airplane-mode disable
if (ChoOnline 35) {
  Mark "tat may bay, mang tro lai (Wi-Fi da VALIDATED)"
} else {
  Mark "CB: mang chua tro lai sau khi tat may bay"
}
Start-Sleep -Milliseconds 900
Tre 1200
Adb shell input swipe 540 700 540 1750 500
Start-Sleep -Milliseconds 450
if (ChoUi { param($r) ($r -match $pList) -and ($r -match $pTong30) -and ($r -notmatch $pBanner) } 18) {
  Tre 0
  Mark "keo lam moi thanh cong -> banner cache bien mat, danh sach 30 bai"
} else {
  Tre 0
  Mark "CB: banner cache chua bien mat sau khi lam moi"
}
Start-Sleep -Milliseconds 1300

# =====================================================================
# 8) Bat lai may bay + xoa du lieu + mo app lan dau -> man hinh loi ->
#    tat may bay -> bam Thu lai -> danh sach 30 bai
# =====================================================================
Adb shell cmd connectivity airplane-mode enable
Start-Sleep -Milliseconds 2400
Mark "bat lai may bay"
Adb shell pm clear $Pkg
Start-Sleep -Milliseconds 450
Adb shell am start -n $activity
if (ChoUi { param($r) ($r -match $pLoi) -and ($r -notmatch $pList) } 45) {
  Mark "mo app lan dau khi may bay + da xoa du lieu: man hinh loi mat mang + nut Thu lai"
} else {
  Mark "CB: khong thay man hinh loi mat mang"
}
Start-Sleep -Milliseconds 1600

Adb shell cmd connectivity airplane-mode disable
if (ChoOnline 35) {
  Mark "tat may bay, mang tro lai"
} else {
  Mark "CB: mang chua tro lai sau khi tat may bay"
}
Start-Sleep -Milliseconds 1100
Adb shell input tap 540 1500
Start-Sleep -Milliseconds 500
Mark "bam nut Thu lai"
if (ChoUi { param($r) ($r -match $pList) -and ($r -match $pTong30) -and ($r -match 'qui est esse') } 25) {
  Mark "Thu lai thanh cong -> danh sach 30 bai hien ra"
} else {
  Mark "CB: khong thay danh sach sau khi bam Thu lai"
}
# Giu man hinh danh sach du lau o cuoi video (dong ho may ao cham hon dong ho that
# luc quay nen thoi gian hien thi tren video ngan hon khoang sleep nay).
Start-Sleep -Milliseconds 4200

# =====================================================================
# 9) Ket thuc quay
# =====================================================================
Adb shell "pkill -INT screenrecord"
Start-Sleep -Milliseconds 3000
Mark "ket thuc quay (pkill -INT screenrecord)"
LuuMoc
Adb shell svc power stayon false

$ls = & $AdbPath shell "ls -l $recDeviceFile" 2>$null
Write-Output ("Tren may ao: " + ($ls | Out-String).Trim())
if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
& $AdbPath pull $recDeviceFile $OutFile 2>&1 | ForEach-Object { Write-Output $_ }
if (Test-Path -LiteralPath $OutFile) {
  Write-Output ("Da keo video: {0} ({1} bytes)" -f $OutFile, (Get-Item -LiteralPath $OutFile).Length)
} else {
  Write-Output "LOI: khong keo duoc video"
}

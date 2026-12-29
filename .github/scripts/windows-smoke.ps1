# Дымовой тест vnxMATRIX для Windows на чистой машине GitHub (Windows Server 2025).
#
# Что проверяет:
#   1. Установщик ставит vnxMATRIX под своим AppId, в свою папку, со своими
#      именами exe и службы.
#   2. Установщик и удаление НЕ трогают FlClashX на том же компьютере: его
#      запущенную программу, его службу FlClashXHelperService и его данные
#      %APPDATA%\com.follow\clashx. Здесь их изображают подставные копии.
#   3. Системный прокси: висящий 127.0.0.1:<порт> (порт никто не слушает)
#      установщик и `vnxMATRIX.exe --clear-stale-proxy` возвращают в «напрямую»,
#      а живой прокси (порт слушается) не трогают. Это случай «Wi-Fi есть,
#      интернета нет» из vnxCLEANER/docs/network-incidents.md.
#   4. Приложение запускается, пишет данные в %APPDATA%\vnxAPPS\vnxMATRIX,
#      второй запуск не открывает второе окно. Скриншоты окна — в артефактах.
#   5. Тихое удаление убирает программу и её службу и оставляет данные.
#
# Запуск: pwsh .github/scripts/windows-smoke.ps1 <установщик> <папка отчёта>
param(
  [Parameter(Mandatory)] [string] $Setup,
  [string] $Out = 'smoke'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$report = Join-Path $Out 'report.txt'
$failures = [System.Collections.Generic.List[string]]::new()

function Log([string] $text) {
  $line = "[{0:HH:mm:ss}] {1}" -f (Get-Date), $text
  Write-Host $line
  Add-Content -Path $report -Value $line -Encoding utf8
}
function Check([bool] $ok, [string] $what) {
  if ($ok) { Log "OK   $what" } else { Log "FAIL $what"; $failures.Add($what) }
}

# ── WinINET: системный прокси так же, как его ставит приложение ─────────────
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class VnxProxy {
  [StructLayout(LayoutKind.Explicit, Size = 16)]
  struct Option { [FieldOffset(0)] public int Id; [FieldOffset(8)] public IntPtr Value; }
  [StructLayout(LayoutKind.Sequential)]
  struct OptionList { public int Size; public IntPtr Connection; public int Count; public int Error; public IntPtr Options; }
  [DllImport("wininet.dll", SetLastError = true, CharSet = CharSet.Unicode)]
  static extern bool InternetSetOption(IntPtr h, int option, IntPtr buffer, int length);
  [DllImport("wininet.dll", SetLastError = true, CharSet = CharSet.Unicode)]
  static extern bool InternetQueryOption(IntPtr h, int option, IntPtr buffer, ref int length);
  const int PerConnection = 75, Flags = 1, Server = 2, Direct = 1, Proxy = 2;

  static bool Apply(Option[] options) {
    int optionSize = Marshal.SizeOf(typeof(Option));
    IntPtr array = Marshal.AllocHGlobal(optionSize * options.Length);
    IntPtr list = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(OptionList)));
    try {
      for (int i = 0; i < options.Length; i++)
        Marshal.StructureToPtr(options[i], array + i * optionSize, false);
      var header = new OptionList { Size = Marshal.SizeOf(typeof(OptionList)), Connection = IntPtr.Zero,
                                    Count = options.Length, Options = array };
      Marshal.StructureToPtr(header, list, false);
      bool ok = InternetSetOption(IntPtr.Zero, PerConnection, list, header.Size);
      InternetSetOption(IntPtr.Zero, 39, IntPtr.Zero, 0);
      InternetSetOption(IntPtr.Zero, 37, IntPtr.Zero, 0);
      return ok;
    } finally { Marshal.FreeHGlobal(array); Marshal.FreeHGlobal(list); }
  }

  public static bool Set(string server) {
    IntPtr text = Marshal.StringToHGlobalUni(server);
    try {
      return Apply(new[] { new Option { Id = Flags, Value = (IntPtr)(Direct | Proxy) },
                           new Option { Id = Server, Value = text } });
    } finally { Marshal.FreeHGlobal(text); }
  }

  public static bool Clear() {
    return Apply(new[] { new Option { Id = Flags, Value = (IntPtr)Direct } });
  }

  // "on <server>" или "off"
  public static string State() {
    int optionSize = Marshal.SizeOf(typeof(Option));
    IntPtr array = Marshal.AllocHGlobal(optionSize * 2);
    IntPtr list = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(OptionList)));
    try {
      Marshal.StructureToPtr(new Option { Id = Flags }, array, false);
      Marshal.StructureToPtr(new Option { Id = Server }, array + optionSize, false);
      var header = new OptionList { Size = Marshal.SizeOf(typeof(OptionList)), Count = 2, Options = array };
      Marshal.StructureToPtr(header, list, false);
      int size = header.Size;
      if (!InternetQueryOption(IntPtr.Zero, PerConnection, list, ref size)) return "query failed";
      var flags = (Option)Marshal.PtrToStructure(array, typeof(Option));
      var server = (Option)Marshal.PtrToStructure(array + optionSize, typeof(Option));
      string name = server.Value == IntPtr.Zero ? "" : Marshal.PtrToStringUni(server.Value);
      return (((int)flags.Value & Proxy) != 0) ? "on " + name : "off";
    } finally { Marshal.FreeHGlobal(array); Marshal.FreeHGlobal(list); }
  }
}
'@

function Free-Port {
  $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
  $listener.Start(); $port = $listener.LocalEndpoint.Port; $listener.Stop(); $port
}

$programFiles = Join-Path $env:ProgramFiles 'vnxMATRIX'
$app = Join-Path $programFiles 'vnxMATRIX.exe'
$ourData = Join-Path $env:APPDATA 'vnxAPPS\vnxMATRIX'
$foreignData = Join-Path $env:APPDATA 'com.follow\clashx'
$uninstallKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\1E89F706-1B37-4D56-A036-6CB998291BC3_is1'

Log "Windows: $([Environment]::OSVersion.VersionString); user: $env:USERNAME"
Log "installer: $Setup ($([math]::Round((Get-Item $Setup).Length / 1MB, 1)) MB)"

# ── Подставной FlClashX: программа, служба и данные, которые трогать нельзя ──
$fakeDir = Join-Path $env:RUNNER_TEMP 'FlClashX'
New-Item -ItemType Directory -Force -Path $fakeDir | Out-Null
Copy-Item "$env:WINDIR\System32\PING.EXE" (Join-Path $fakeDir 'FlClashX.exe')
$fake = Start-Process (Join-Path $fakeDir 'FlClashX.exe') -ArgumentList '-n', '3600', '127.0.0.1' `
  -WindowStyle Hidden -PassThru
New-Item -ItemType Directory -Force -Path $foreignData | Out-Null
Set-Content -Path (Join-Path $foreignData 'keep.txt') -Value 'FlClashX data' -Encoding utf8
sc.exe create FlClashXHelperService binPath= "$env:WINDIR\System32\PING.EXE" start= demand | Out-Null
Log "foreign FlClashX: process $($fake.Id), service FlClashXHelperService, data $foreignData"

# ── Установка с висящим прокси ─────────────────────────────────────────────
$stalePort = Free-Port
[VnxProxy]::Set("127.0.0.1:$stalePort") | Out-Null
Log "before install: proxy $([VnxProxy]::State())"
$install = Start-Process $Setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', `
  "/LOG=`"$Out\install.log`"" -Wait -PassThru
Check ($install.ExitCode -eq 0) "installer exit code 0 (got $($install.ExitCode))"
Check (Test-Path $app) 'vnxMATRIX.exe in Program Files\vnxMATRIX'
Check (Test-Path (Join-Path $programFiles 'vnxMATRIXHelperService.exe')) 'vnxMATRIXHelperService.exe installed'
Check (Test-Path (Join-Path $programFiles 'FlClashCore.exe')) 'FlClashCore.exe installed'
Check (-not (Test-Path (Join-Path $programFiles 'FlClashX.exe'))) 'no FlClashX.exe in our folder'
Check (-not (Test-Path (Join-Path $programFiles 'FlClashXHelperService.exe'))) 'no FlClashXHelperService.exe in our folder'
$entry = Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue
Check ($entry.DisplayName -like 'vnxMATRIX*') "uninstall entry under our AppId ($($entry.DisplayName) $($entry.DisplayVersion), $($entry.Publisher))"
$shortcut = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\vnxMATRIX.lnk'
Check (Test-Path $shortcut) 'Start menu shortcut vnxMATRIX'
$info = (Get-Item $app).VersionInfo
Log "exe: $($info.ProductName) $($info.FileVersion), $($info.CompanyName)"
Check ($info.CompanyName -eq 'vnxAPPS' -and $info.ProductName -eq 'vnxMATRIX') 'exe resources name vnxAPPS\vnxMATRIX'
Check ([VnxProxy]::State() -eq 'off') "installer cleared the stale proxy (now: $([VnxProxy]::State()))"

$fake.Refresh()
Check (-not $fake.HasExited) 'foreign FlClashX.exe still running after install'
Check ((Get-Service FlClashXHelperService).StartType -eq 'Manual') 'foreign FlClashXHelperService untouched by install'

# ── --clear-stale-proxy: висящий убирает, живой оставляет ──────────────────
$stalePort = Free-Port
[VnxProxy]::Set("127.0.0.1:$stalePort") | Out-Null
$run = Start-Process $app -ArgumentList '--clear-stale-proxy' -Wait -PassThru
Check ($run.ExitCode -eq 0 -and [VnxProxy]::State() -eq 'off') "--clear-stale-proxy clears a dead 127.0.0.1:$stalePort"

$live = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$live.Start(); $livePort = $live.LocalEndpoint.Port
[VnxProxy]::Set("127.0.0.1:$livePort") | Out-Null
Start-Process $app -ArgumentList '--clear-stale-proxy' -Wait | Out-Null
Check ([VnxProxy]::State() -eq "on 127.0.0.1:$livePort") "--clear-stale-proxy keeps a live 127.0.0.1:$livePort"
$live.Stop()
[VnxProxy]::Clear() | Out-Null

# ── Запуск приложения и скриншоты ──────────────────────────────────────────
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace Vnx -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint flags, int dx, int dy, uint data, UIntPtr extra);
[DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int attribute, out RECT r, int size);
public struct RECT { public int Left, Top, Right, Bottom; }
'@
function Click-At([int] $x, [int] $y) {
  [Vnx.Win]::SetCursorPos($x, $y) | Out-Null
  [Vnx.Win]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)   # LEFTDOWN
  Start-Sleep -Milliseconds 80
  [Vnx.Win]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)   # LEFTUP
  Log "click at $x,$y"
}
# Скриншот экрана или только окна (-WindowOnly, по видимой рамке DWM); если у
# машины нет рабочего стола — PrintWindow.
function Shot([string] $name, [IntPtr] $window, [switch] $WindowOnly) {
  $path = Join-Path $Out "$name.png"
  try {
    $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    if ($WindowOnly) {
      $frame = [Vnx.Win+RECT]::new()
      if ([Vnx.Win]::DwmGetWindowAttribute($window, 9, [ref] $frame, 16) -eq 0) {   # DWMWA_EXTENDED_FRAME_BOUNDS
        $bounds = [System.Drawing.Rectangle]::FromLTRB($frame.Left, $frame.Top, $frame.Right, $frame.Bottom)
      }
    }
    $bitmap = [System.Drawing.Bitmap]::new($bounds.Width, $bounds.Height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
    $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose(); $bitmap.Dispose()
    Log "screenshot $name.png ($($bounds.Width)x$($bounds.Height))"
  } catch {
    Log "screen capture failed: $($_.Exception.Message); trying the window"
    try {
      $rect = [Vnx.Win+RECT]::new()
      [Vnx.Win]::GetWindowRect($window, [ref] $rect) | Out-Null
      $width = [Math]::Max(1, $rect.Right - $rect.Left); $height = [Math]::Max(1, $rect.Bottom - $rect.Top)
      $bitmap = [System.Drawing.Bitmap]::new($width, $height)
      $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
      $dc = $graphics.GetHdc()
      [Vnx.Win]::PrintWindow($window, $dc, 2) | Out-Null   # PW_RENDERFULLCONTENT
      $graphics.ReleaseHdc($dc)
      $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
      $graphics.Dispose(); $bitmap.Dispose()
      Log "window screenshot $name.png (${width}x$height)"
    } catch { Log "window capture failed: $($_.Exception.Message)" }
  }
}

# Запуск с ожиданием окна; окно — во весь экран, на передний план.
function Start-App([string] $label, [switch] $Maximize) {
  $started = Start-Process $app -PassThru
  $deadline = (Get-Date).AddSeconds(90)
  do { Start-Sleep -Seconds 2; $started.Refresh() } until ($started.HasExited -or $started.MainWindowHandle -ne 0 -or (Get-Date) -gt $deadline)
  Check (-not $started.HasExited) "${label}: vnxMATRIX is running (pid $($started.Id))"
  Check ($started.MainWindowHandle -ne 0) "${label}: vnxMATRIX opened a window ('$($started.MainWindowTitle)')"
  if ($started.MainWindowHandle -ne 0) {
    if ($Maximize) { [Vnx.Win]::ShowWindow($started.MainWindowHandle, 3) | Out-Null }   # SW_MAXIMIZE
    [Vnx.Win]::SetForegroundWindow($started.MainWindowHandle) | Out-Null
  }
  $started
}

# Первый запуск: светлая тема, как у машины по умолчанию; первый экран — согласие.
# Согласие нажимается в окне во весь экран (там кнопка на известном месте),
# главный экран снимается в окне обычного размера, как его увидит человек.
$proc = Start-App 'first launch' -Maximize
Start-Sleep -Seconds 12
Shot 'vnx-win-1-disclaimer' $proc.MainWindowHandle
# «Я согласен»: правая кнопка под текстом шириной 720 px по центру окна во весь экран.
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
Click-At ([int]($area.Left + $area.Width / 2 + 313)) ([int]($area.Bottom - 28))
Start-Sleep -Seconds 6
[Vnx.Win]::ShowWindow($proc.MainWindowHandle, 9) | Out-Null   # SW_RESTORE
Start-Sleep -Seconds 8
Shot 'vnx-win-2-home-light' $proc.MainWindowHandle -WindowOnly

Check (Test-Path $ourData) "data in $ourData"
Get-ChildItem $ourData -ErrorAction SilentlyContinue | ForEach-Object { Log "  data: $($_.Name)" }
$foreignNow = @(Get-ChildItem $foreignData -Force | ForEach-Object Name)
Check (($foreignNow -join ',') -eq 'keep.txt') "FlClashX data folder untouched ($($foreignNow -join ', '))"
Get-Process | Where-Object { $_.Path -like "$programFiles\*" } | ForEach-Object { Log "  process: $($_.Name) $($_.Id)" }

# Обрыв: программу закрывают без выхода. Следующий запуск — в тёмной теме.
Stop-Process -Name vnxMATRIX -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
$personalize = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
New-Item -Path $personalize -Force -ErrorAction SilentlyContinue | Out-Null
Set-ItemProperty -Path $personalize -Name AppsUseLightTheme -Value 0 -Type DWord
$proc = Start-App 'after a crash, dark'
Start-Sleep -Seconds 15
Shot 'vnx-win-3-home-dark' $proc.MainWindowHandle -WindowOnly
[Vnx.Win]::ShowWindow($proc.MainWindowHandle, 3) | Out-Null   # SW_MAXIMIZE
Start-Sleep -Seconds 6
Shot 'vnx-win-4-wide-dark' $proc.MainWindowHandle
[Vnx.Win]::ShowWindow($proc.MainWindowHandle, 9) | Out-Null   # SW_RESTORE

# Второй запуск поднимает первое окно, а не открывает второе.
Start-Process $app | Out-Null
Start-Sleep -Seconds 8
$windows = @(Get-Process vnxMATRIX -ErrorAction SilentlyContinue)
Check ($windows.Count -eq 1) "second launch keeps one vnxMATRIX process (found $($windows.Count))"
Shot 'vnx-win-5-second-launch' $proc.MainWindowHandle -WindowOnly

# Логи приложения — в отчёт.
$logs = Join-Path $ourData 'logs'
if (Test-Path $logs) { Copy-Item $logs (Join-Path $Out 'app-logs') -Recurse }

Stop-Process -Name vnxMATRIX -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

# ── Тихое удаление ─────────────────────────────────────────────────────────
$uninstaller = Join-Path $programFiles 'unins000.exe'
$uninstall = Start-Process $uninstaller -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', `
  "/LOG=`"$Out\uninstall.log`"" -Wait -PassThru
# Деинсталлятор Inno копирует себя во временную папку и сразу выходит.
$deadline = (Get-Date).AddSeconds(120)
while ((Test-Path $uninstallKey) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }
Check ($uninstall.ExitCode -eq 0) "uninstaller exit code 0 (got $($uninstall.ExitCode))"
Check (-not (Test-Path $uninstallKey)) 'uninstall entry removed'
Check (-not (Test-Path $app)) 'vnxMATRIX.exe removed'
Check ($null -eq (Get-Service vnxMATRIXHelperService -ErrorAction SilentlyContinue)) 'no vnxMATRIXHelperService left'
Check (Test-Path $ourData) 'silent uninstall keeps the user data'

$fake.Refresh()
Check (-not $fake.HasExited) 'foreign FlClashX.exe still running after uninstall'
Check ((Get-Service FlClashXHelperService -ErrorAction SilentlyContinue).StartType -eq 'Manual') 'foreign FlClashXHelperService untouched by uninstall'
Check (Test-Path (Join-Path $foreignData 'keep.txt')) 'FlClashX data kept after uninstall'
Check ([VnxProxy]::State() -eq 'off') "proxy is off at the end ($([VnxProxy]::State()))"

# ── Уборка ─────────────────────────────────────────────────────────────────
Stop-Process -Id $fake.Id -Force -ErrorAction SilentlyContinue
sc.exe delete FlClashXHelperService | Out-Null

if ($failures.Count) {
  Log "FAILED: $($failures.Count) check(s)"
  $failures | ForEach-Object { Write-Host "::error::$_" }
  exit 1
}
Log 'all checks passed'

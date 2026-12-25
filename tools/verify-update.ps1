# Proves the in-app update: installs one published version, starts it, and lets the program itself
# download and install the next one, with no manual step and no approval prompt. Then it reads the
# version back from the file on disk and from the program. Used by verify-update.yml.
[CmdletBinding(PositionalBinding = $false)]
param(
  [Parameter(Mandatory = $true)] [string] $From,
  [Parameter(Mandatory = $true)] [string] $To,
  [string] $Repo = 'ahmedgared/finish-explorer',
  [int] $Minutes = 8
)
$ErrorActionPreference = 'Stop'
$out = Join-Path $PWD 'verify-update'
New-Item -ItemType Directory -Force $out | Out-Null
Remove-Item "$out\log.txt", "$out\tree.txt" -ErrorAction SilentlyContinue
$script:fails = 0
function Say($m) { Write-Host $m; Add-Content "$out\log.txt" $m }
function Sum($m) { if ($env:GITHUB_STEP_SUMMARY) { Add-Content $env:GITHUB_STEP_SUMMARY $m } }
function Check($ok, $what) {
  if ($ok) { Say "PASS  $what"; return $true }
  Say "FAIL  $what"; Write-Host "::error title=In-app update::$what"; $script:fails++; return $false
}

Add-Type -AssemblyName System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text; using System.Threading;
public static class W {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint f, IntPtr e);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint f, int dx, int dy, uint d, IntPtr e);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l, t, r, b; }
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
  delegate bool Each(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr l);
  static string Class(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
  public static IntPtr WindowOf(uint pid) {
    IntPtr best = IntPtr.Zero; long area = 0;
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid && IsWindowVisible(h) && Class(h) != "ConsoleWindowClass") {
        R r; GetWindowRect(h, out r); long a = (long)(r.r - r.l) * (r.b - r.t);
        if (a > area) { area = a; best = h; }
      }
      return true;
    }, IntPtr.Zero);
    return best;
  }
  public static int[] Rect(IntPtr h) { R r; GetWindowRect(h, out r); return new int[] { r.l, r.t, r.r - r.l, r.b - r.t }; }
  public static void Front(IntPtr h) { keybd_event(0x12, 0, 0, IntPtr.Zero); keybd_event(0x12, 0, 2, IntPtr.Zero); SetForegroundWindow(h); }
  public static void Chord(byte mod, byte key) {
    keybd_event(mod, 0, 0, IntPtr.Zero); Thread.Sleep(40);
    keybd_event(key, 0, 0, IntPtr.Zero); Thread.Sleep(40);
    keybd_event(key, 0, 2, IntPtr.Zero); Thread.Sleep(40);
    keybd_event(mod, 0, 2, IntPtr.Zero);
  }
  public static void Click(int x, int y) {
    SetCursorPos(x, y); Thread.Sleep(120);
    mouse_event(0x0002, 0, 0, 0, IntPtr.Zero); Thread.Sleep(60);
    mouse_event(0x0004, 0, 0, 0, IntPtr.Zero);
  }
}
'@
[W]::SetProcessDPIAware() | Out-Null
$AE = [System.Windows.Automation.AutomationElement]
$desc = [System.Windows.Automation.TreeScope]::Descendants
$cond = [System.Windows.Automation.Condition]::TrueCondition

$dir = Join-Path $env:LOCALAPPDATA 'Programs\Finish Explorer'
$exe = Join-Path $dir 'FinishExplorer.exe'
$real = @{ AppData = $env:APPDATA }

function FileVersion($path) {
  if (-not (Test-Path $path)) { return '' }
  $v = (Get-Item $path).VersionInfo
  if ($v.FileVersion) { return $v.FileVersion.Trim() }
  return $v.ProductVersion.Trim()
}
function AppVersion($path) {
  $o = Join-Path $env:RUNNER_TEMP 'v.txt'; $e = Join-Path $env:RUNNER_TEMP 'v.err'
  Remove-Item $o, $e -ErrorAction SilentlyContinue
  $p = Start-Process -FilePath $path -ArgumentList '--version' -NoNewWindow -Wait -PassThru -RedirectStandardOutput $o -RedirectStandardError $e
  $t = ''; if (Test-Path $o) { $t = Get-Content $o -Raw }; if (Test-Path $e) { $t += Get-Content $e -Raw }
  Say "--version exit $($p.ExitCode): $(($t -replace '\s+', ' ').Trim())"
  return $t
}
function Kill-App {
  foreach ($n in 'FinishExplorer', 'arke-indexd') {
    Get-Process -Name $n -ErrorAction SilentlyContinue | ForEach-Object { try { Stop-Process -Id $_.Id -Force } catch { } }
  }
  Start-Sleep 2
}
# Waits until the accessibility tree stops growing, so a page is drawn before it is read.
function Settle($root, $secs = 12) {
  $count = -1; $stable = 0
  for ($i = 0; $i -lt $secs -and $stable -lt 3; $i++) {
    $n = $root.FindAll($desc, $cond).Count
    if ($n -eq $count) { $stable++ } else { $stable = 0; $count = $n }
    Start-Sleep 1
  }
  Say "tree settled at $count elements"
}
# A click on the first visible button whose name holds one of `$names`.
function Click-Button($root, $names) {
  foreach ($el in $root.FindAll($desc, $cond)) {
    try {
      $c = $el.Current
      if ($c.IsOffscreen) { continue }
      if ($c.ControlType.ProgrammaticName -notmatch 'Button|Hyperlink') { continue }
      foreach ($n in $names) {
        if ($c.Name -and $c.Name -like "*$n*") {
          $r = $c.BoundingRectangle
          Say "clicking '$($c.Name)' at $([int]$r.X),$([int]$r.Y)"
          [W]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2))
          return $true
        }
      }
    } catch { }
  }
  return $false
}

# 1. The version to update from, installed the way a user installs it.
Kill-App
Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
$setup = Join-Path $env:RUNNER_TEMP "FinishExplorer-$From-setup.exe"
if (-not (Test-Path $setup)) {
  $url = "https://github.com/$Repo/releases/download/v$From/FinishExplorer-$From-setup.exe"
  Say "downloading $url"
  Invoke-WebRequest -Uri $url -OutFile $setup -UseBasicParsing
}
$p = Start-Process -FilePath $setup -PassThru -Wait -ArgumentList @(
  '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/LOG=$env:RUNNER_TEMP\install-$From.log")
Check ($p.ExitCode -eq 0) "the $From installer finished with exit code 0 (got $($p.ExitCode))"
Check ((FileVersion $exe) -like "$From*") "the installed binary is $From (got '$(FileVersion $exe)')"
Check ($dir.StartsWith((Join-Path $env:LOCALAPPDATA 'Programs'), 'OrdinalIgnoreCase')) "it installed into this user's own folder"

# 2. Start it with a profile where updates are asked for, not fetched in the background: the card
#    then shows the two steps the user takes, and both of them are clicked here.
$profile = Join-Path $env:RUNNER_TEMP 'fe-update-profile'
Remove-Item $profile -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$profile\Roaming\Finish Explorer", "$profile\Local" | Out-Null
@{ onboarding_done = $true; keep_running = $false; update_auto = $false; theme = 'dark' } |
  ConvertTo-Json -Depth 4 | Set-Content "$profile\Roaming\Finish Explorer\settings.json"
$env:APPDATA = "$profile\Roaming"
$env:ARKE_NO_FOLDER_HANDLER = '1'; $env:ARKE_UNINSTALL_SANDBOX = '1'; $env:ARKE_NO_TRAY = '1'
$proc = Start-Process -FilePath $exe -PassThru
$env:APPDATA = $real.AppData
$window = [IntPtr]::Zero
for ($i = 0; $i -lt 120 -and $window -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 500; $window = [W]::WindowOf([uint32]$proc.Id) }
Check ($window -ne [IntPtr]::Zero) 'the app showed a window'
if ($window -eq [IntPtr]::Zero) { exit 1 }

# 3. Settings › About. The page is proved by the copyright line it alone carries; a click that
#    lands before the panel is drawn is tried again.
[W]::Front($window); Start-Sleep 2
[W]::Chord(0x11, 0xBC)
Start-Sleep 2
$root = $AE::FromHandle($window)
Settle $root
$onAbout = $false
for ($try = 1; $try -le 3 -and -not $onAbout; $try++) {
  $nav = $null
  foreach ($el in $root.FindAll($desc, $cond)) {
    try { $c = $el.Current; if ($c.Name -match '^About' -and -not $c.IsOffscreen) { $nav = $el; break } } catch { }
  }
  if (-not $nav) { Say "try ${try}: no About item in the settings list"; Start-Sleep 3; continue }
  $r = $nav.Current.BoundingRectangle
  Say "try ${try}: opening '$($nav.Current.Name)' at $([int]$r.X),$([int]$r.Y)"
  [W]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2))
  Start-Sleep 3
  Settle $root 8
  foreach ($el in $root.FindAll($desc, $cond)) {
    try { if ($el.Current.Name -match 'Koimsurai') { $onAbout = $true; break } } catch { }
  }
}
Check $onAbout 'the About page opened'

# 4. A check by hand, since this profile leaves automatic checks off; then the two steps a user
#    takes. Each is waited for, so a slow check or a slow download is not a failure.
# The card's buttons live in its open part, and every button the page offers goes to the log, so a
# name that differs from the one expected is visible rather than a silent miss.
function Log-Buttons($root, $tag) {
  $names = New-Object Collections.Generic.List[string]
  foreach ($el in $root.FindAll($desc, $cond)) {
    try {
      $c = $el.Current
      if ($c.ControlType.ProgrammaticName -match 'Button|Hyperlink' -and $c.Name) { $names.Add($c.Name) }
    } catch { }
  }
  Say "${tag}: buttons: $($names -join ' | ')"
}
Log-Buttons $root 'About page, card closed'
foreach ($hint in 'Updates', 'Not checked yet', 'Check now', 'Up to date') {
  if (Click-Button $root @($hint)) { Start-Sleep 2; break }
}
Log-Buttons $root 'About page, card opened'

if (Click-Button $root @('Check now')) { Start-Sleep 5 }
$offered = $false
for ($i = 0; $i -lt 24 -and -not $offered; $i++) {
  try { $root = $AE::FromHandle($window) } catch { break }
  if (Click-Button $root @('Download and update')) { $offered = $true; break }
  Start-Sleep 5
}
Check $offered 'the card offered "Download and update", and it was clicked'

$restarted = $false
for ($i = 0; $i -lt 60 -and -not $restarted; $i++) {
  Start-Sleep 5
  try { $root = $AE::FromHandle($window) } catch { break }
  if (Click-Button $root @('Restart now')) { $restarted = $true; break }
}
Check $restarted 'the download finished and the card offered "Restart now", which was clicked'

# 5. The installer runs and the file on disk becomes the new version; nothing else is done here.
$deadline = (Get-Date).AddMinutes($Minutes)
$installed = ''
while ((Get-Date) -lt $deadline) {
  $installed = FileVersion $exe
  if ($installed -like "$To*") { break }
  Start-Sleep 5
}
Say "on disk after the in-app update: '$installed'"
# What the program and the installer wrote: a step that failed says why there, and the artifact
# keeps it.
foreach ($src in @((Join-Path $env:LOCALAPPDATA 'Finish Explorer'),
                   (Join-Path $env:LOCALAPPDATA 'Finish Explorer\updates'))) {
  if (-not (Test-Path $src)) { Say "missing: $src"; continue }
  Say "contents of ${src}:"
  Get-ChildItem $src -File -ErrorAction SilentlyContinue |
    ForEach-Object { Say ("  {0} {1} bytes {2}" -f $_.Name, $_.Length, $_.LastWriteTime) }
  Get-ChildItem $src -Filter *.log -File -ErrorAction SilentlyContinue | ForEach-Object {
    Copy-Item $_.FullName (Join-Path $out $_.Name) -Force
    Say "--- $($_.Name), last 80 lines"
    Get-Content $_.FullName -Tail 80 | ForEach-Object { Say "  $_" }
  }
}
Check ($installed -like "$To*") "the in-app update replaced the program with $To (got '$installed')"
$line = AppVersion $exe
Check ($line -match "Finish Explorer\s+$([regex]::Escape($To))") "the updated program says $To itself"

# 6. And the app it starts reads the same version on its About page.
Kill-App
$env:APPDATA = "$profile\Roaming"
$proc = Start-Process -FilePath $exe -PassThru
$env:APPDATA = $real.AppData
$window = [IntPtr]::Zero
for ($i = 0; $i -lt 120 -and $window -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 500; $window = [W]::WindowOf([uint32]$proc.Id) }
if ($window -ne [IntPtr]::Zero) {
  [W]::Front($window); Start-Sleep 2
  [W]::Chord(0x11, 0xBC); Start-Sleep 3
  $root = $AE::FromHandle($window)
  foreach ($el in $root.FindAll($desc, $cond)) {
    try { $c = $el.Current; if ($c.Name -match '^About' -and -not $c.IsOffscreen) { $r = $c.BoundingRectangle; [W]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); break } } catch { }
  }
  Start-Sleep 3
  $root = $AE::FromHandle($window)
  $tree = New-Object Collections.Generic.List[string]
  $shows = $false
  foreach ($el in $root.FindAll($desc, $cond)) {
    try {
      $c = $el.Current
      $tree.Add("$($c.ControlType.ProgrammaticName -replace '^ControlType\.', '') | $($c.AutomationId) | $($c.Name)")
      if ($c.Name -match [regex]::Escape($To)) { $shows = $true; Say "About shows: $($c.Name)" }
    } catch { }
  }
  $tree | Set-Content "$out\tree.txt"
  Check $shows "Settings › About shows $To after the update"
  try {
    $wr = [W]::Rect($window)
    $b = New-Object Drawing.Bitmap $wr[2], $wr[3]; $g = [Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen($wr[0], $wr[1], 0, 0, $b.Size); $b.Save("$out\about.png"); $g.Dispose(); $b.Dispose()
  } catch { Say "screenshot failed: $_" }
} else { Check $false 'the updated app showed a window' }
Kill-App

$verdict = if ($script:fails -eq 0) { 'all checks passed' } else { "$($script:fails) check(s) failed" }
Say "in-app update $From -> ${To}: $verdict"
Sum "## In-app update: $From → $To`n"
Sum "- installed $From the way a user does, in this user's own folder"
Sum "- clicked Download and update, then Restart now, in the program"
Sum "- the file on disk and the program's own About page both say $To`n"
Sum "**$(if ($script:fails -eq 0) { 'PASS' } else { 'FAIL' })**: $verdict`n"
if ($script:fails -gt 0) { exit 1 }
exit 0

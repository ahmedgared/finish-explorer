# The release gate, run on a Windows runner against the files a release publishes:
#   1. the installer stops a running copy and replaces it, and the binary on disk carries the
#      release's own version resource;
#   2. the installed version is proved from the app itself: `FinishExplorer.exe --version`, and
#      Settings › About read through UI Automation (never the installer's log);
#   3. no process of the old build is left running after the install.
# Used by verify-install.yml. Exits 1 when any check fails.
[CmdletBinding(PositionalBinding = $false)]
param(
  [Parameter(Mandatory = $true)] [string] $Version,
  [Parameter(Mandatory = $true)] [string] $Previous,
  [string] $Repo = 'ahmedgared/finish-explorer'
)
$ErrorActionPreference = 'Stop'
$out = Join-Path $PWD 'verify-install'
New-Item -ItemType Directory -Force $out | Out-Null
Remove-Item "$out\log.txt", "$out\tree.txt" -ErrorAction SilentlyContinue
$script:fails = 0

function Say($m) { Write-Host $m; Add-Content "$out\log.txt" $m }
function Sum($m) { if ($env:GITHUB_STEP_SUMMARY) { Add-Content $env:GITHUB_STEP_SUMMARY $m } }
function Check($ok, $what) {
  if ($ok) { Say "PASS  $what"; return $true }
  Say "FAIL  $what"; Write-Host "::error title=Release gate::$what"; $script:fails++; return $false
}

Add-Type -AssemblyName System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text; using System.Threading;
public static class W {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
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
  // The largest visible top-level window of process `pid` that is not a console.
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
  // SetForegroundWindow is refused unless the process just had input: a tap on Alt counts.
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
# Where the installer puts it by itself: this user's own folder, no approval asked for. Nothing
# here passes /DIR, so the gate tests the default a user gets.
$dir = Join-Path $env:LOCALAPPDATA 'Programs\Finish Explorer'
$exe = Join-Path $dir 'FinishExplorer.exe'

function Get-Setup($v) {
  $f = Join-Path $env:RUNNER_TEMP "FinishExplorer-$v-setup.exe"
  if (-not (Test-Path $f)) {
    $url = "https://github.com/$Repo/releases/download/v$v/FinishExplorer-$v-setup.exe"
    Say "downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $f -UseBasicParsing
  }
  Say "setup for ${v}: $f ($((Get-Item $f).Length) bytes)"
  return $f
}

function Install-It($setup) {
  $started = Get-Date
  $log = Join-Path $env:RUNNER_TEMP ("setup-" + [IO.Path]::GetFileNameWithoutExtension($setup) + ".log")
  $p = Start-Process -FilePath $setup -PassThru -Wait -ArgumentList @(
    '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/LOG=$log")
  Say "setup exit code: $($p.ExitCode)"
  return @{ Code = $p.ExitCode; Started = $started }
}

function FileVersion($path) {
  if (-not (Test-Path $path)) { return '' }
  $v = (Get-Item $path).VersionInfo
  if ($v.FileVersion) { return $v.FileVersion.Trim() }
  return $v.ProductVersion.Trim()
}

# What the program itself says about the copy on disk.
function AppVersion($path) {
  $o = Join-Path $env:RUNNER_TEMP 'app-version.txt'
  $e = Join-Path $env:RUNNER_TEMP 'app-version.err'
  Remove-Item $o, $e -ErrorAction SilentlyContinue
  $p = Start-Process -FilePath $path -ArgumentList '--version' -NoNewWindow -Wait -PassThru `
    -RedirectStandardOutput $o -RedirectStandardError $e
  $text = ''
  if (Test-Path $o) { $text = (Get-Content $o -Raw) }
  if (Test-Path $e) { $text += (Get-Content $e -Raw) }
  Say "--version exit $($p.ExitCode): $(($text -replace '\s+', ' ').Trim())"
  return $text
}

function Kill-App {
  foreach ($n in 'FinishExplorer', 'arke-indexd') {
    Get-Process -Name $n -ErrorAction SilentlyContinue | ForEach-Object {
      try { Stop-Process -Id $_.Id -Force -ErrorAction Stop } catch { }
    }
  }
  Start-Sleep 2
}

function Pids($name) { @(Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object { $_.Id }) }

function ThrowawayProfile($tag) {
  $p = Join-Path $env:RUNNER_TEMP "fe-profile-$tag"
  Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force "$p\Roaming\Finish Explorer", "$p\Local" | Out-Null
  # Only settings the app knows: no welcome page, nothing left running, the dark theme.
  $settings = @{ onboarding_done = $true; keep_running = $false; update_auto = $false
    theme = 'dark'; theme_preset = 'carbon' }
  [IO.File]::WriteAllText("$p\Roaming\Finish Explorer\settings.json", ($settings | ConvertTo-Json -Depth 4))
  return $p
}

function Start-App($profile) {
  # The profile is for the app only: the child copies these when it starts, so they are put back
  # at once and an install that follows still goes where a user's would.
  $real = @{ AppData = $env:APPDATA; LocalAppData = $env:LOCALAPPDATA }
  $env:APPDATA = "$profile\Roaming"
  $env:LOCALAPPDATA = "$profile\Local"
  $env:ARKE_NO_FOLDER_HANDLER = '1'
  $env:ARKE_UNINSTALL_SANDBOX = '1'
  $env:ARKE_NO_TRAY = '1'
  $proc = Start-Process -FilePath $exe -PassThru
  $env:APPDATA = $real.AppData
  $env:LOCALAPPDATA = $real.LocalAppData
  $h = [IntPtr]::Zero
  for ($i = 0; $i -lt 120 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 500; $h = [W]::WindowOf([uint32]$proc.Id) }
  Say "app started: pid $($proc.Id), window $h"
  return @{ Proc = $proc; Window = $h }
}

# ---------------------------------------------------------------- 1. the previous build, installed
$setupPrev = Get-Setup $Previous
Kill-App
Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
$r = Install-It $setupPrev
Check ($r.Code -eq 0) "the $Previous installer finished with exit code 0 (got $($r.Code))"
Check (Test-Path $exe) "the $Previous install put FinishExplorer.exe in $dir"
Check ($dir.StartsWith((Join-Path $env:LOCALAPPDATA 'Programs'), 'OrdinalIgnoreCase')) "it installed into this user's own folder, which needs no approval to write"
Check ((FileVersion $exe) -like "$Previous*") "the installed binary's version resource is $Previous (got '$(FileVersion $exe)')"
$prevLine = AppVersion $exe
Check ($prevLine -match "Finish Explorer\s+$([regex]::Escape($Previous))") "FinishExplorer.exe --version says Finish Explorer $Previous"
Check ($prevLine -match [regex]::Escape($dir)) "FinishExplorer.exe --version prints the path it runs from, under $dir"

# ------------------------------------------------- 2. the previous build running, then replaced
$app = Start-App (ThrowawayProfile 'prev')
$oldApp = @($app.Proc.Id)
Start-Sleep 4
$oldIndexd = Pids 'arke-indexd'
Say "before the upgrade: app pids $($oldApp -join ','), indexd pids $($oldIndexd -join ',')"
Check ($null -ne (Get-Process -Id $app.Proc.Id -ErrorAction SilentlyContinue)) "the $Previous copy is running when the $Version installer starts"

$setupNew = Get-Setup $Version
$r = Install-It $setupNew
Check ($r.Code -eq 0) "the $Version installer finished with exit code 0 (got $($r.Code))"

$alive = @($oldApp | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue })
Check ($alive.Count -eq 0) "the installer stopped the running $Previous copy (pids left: $($alive -join ','))"
$aliveIndexd = @($oldIndexd | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue })
Check ($aliveIndexd.Count -eq 0) "the installer stopped the $Previous indexer (pids left: $($aliveIndexd -join ','))"

# ------------------------------------------------------------ 3. what is on disk, from the app
Check ((FileVersion $exe) -like "$Version*") "the binary on disk carries the release's version resource: $Version (got '$(FileVersion $exe)')"
$indexd = Join-Path $dir 'arke-indexd.exe'
$video = Join-Path $dir 'arke-video-host.exe'
Check (Test-Path $indexd) 'arke-indexd.exe is in the install folder'
Check (Test-Path $video) 'arke-video-host.exe is in the install folder'
# Inno keeps each file's own timestamp, so the timestamps say nothing about the install. What
# proves the install wrote this release's files is the bytes: the installed exe against the
# digest the release publishes for the same binary.
$rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/tags/v$Version" -UseBasicParsing
$want = ($rel.assets | Where-Object { $_.name -eq "FinishExplorer-$Version.exe" }).digest
$got = 'sha256:' + (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()
Say "installed exe sha256: $got"
Say "release's FinishExplorer-$Version.exe: $want"
Check ($want -and $got -eq $want) 'the installed FinishExplorer.exe is byte for byte the binary the release publishes'
$line = AppVersion $exe
Check ($line -match "Finish Explorer\s+$([regex]::Escape($Version))") "FinishExplorer.exe --version says Finish Explorer $Version"
Check ($line -match [regex]::Escape($dir)) "FinishExplorer.exe --version prints the installed path"

# ------------------------------------------- 4. Settings › About, read from the running program
Kill-App
$app = Start-App (ThrowawayProfile 'new')
if ($app.Window -eq [IntPtr]::Zero) {
  Check $false 'the installed app showed a window'
} else {
  [W]::Front($app.Window)
  Start-Sleep 2
  [W]::Chord(0x11, 0xBC)   # Ctrl+,
  Start-Sleep 3
  $root = $AE::FromHandle($app.Window)
  $nav = $null
  foreach ($el in $root.FindAll($desc, $cond)) {
    try {
      $c = $el.Current
      if ($c.Name -match '^About' -and -not $c.IsOffscreen) { $nav = $el; break }
    } catch { }
  }
  Check ($null -ne $nav) 'Settings opened and lists the About page'
  if ($nav) {
    $rect = $nav.Current.BoundingRectangle
    [W]::Click([int]($rect.X + $rect.Width / 2), [int]($rect.Y + $rect.Height / 2))
    Start-Sleep 3
  }
  # The page, its version line, and the copyright that only About carries.
  $lines = New-Object Collections.Generic.List[string]
  $tree = New-Object Collections.Generic.List[string]
  $onAbout = $false
  $showsVersion = $false
  foreach ($el in $root.FindAll($desc, $cond)) {
    try {
      $c = $el.Current
      $t = "$($c.Name)"
      $tree.Add("$($c.ControlType.ProgrammaticName -replace '^ControlType\.', '') | $($c.AutomationId) | $t")
      if (-not $t) { continue }
      $lines.Add($t)
      if ($t -match 'Koimsurai') { $onAbout = $true }
      if ($t -match [regex]::Escape($Version)) { $showsVersion = $true; Say "About shows: $t" }
    } catch { }
  }
  $tree | Set-Content "$out\tree.txt"
  ($lines -join "`n") | Set-Content "$out\about-text.txt"
  Check $onAbout 'the About page is showing (its Koimsurai copyright line is in the tree)'
  Check $showsVersion "Settings › About shows $Version"
  try {
    $wr = [W]::Rect($app.Window)
    $b = New-Object Drawing.Bitmap $wr[2], $wr[3]
    $g = [Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen($wr[0], $wr[1], 0, 0, $b.Size)
    $b.Save("$out\about.png"); $g.Dispose(); $b.Dispose()
    Say "screenshot: $out\about.png"
  } catch { Say "screenshot failed: $_" }
  Kill-App
}

# ---------------------------------------------------------------------------- 5. the summary
$verdict = if ($script:fails -eq 0) { 'all checks passed' } else { "$($script:fails) check(s) failed" }
Say "release gate for $Version (upgraded from $Previous): $verdict"
Sum "## Release gate: $Version`n"
Sum "- installer stops a running copy, replaces it, and the binary on disk is $Version"
Sum "- the installed version proved from the app itself: ``--version`` and Settings › About"
Sum "- no process of $Previous left running`n"
Sum "**$(if ($script:fails -eq 0) { 'PASS' } else { 'FAIL' })**: $verdict`n"
if (Test-Path "$out\about-text.txt") { Sum '<details><summary>What About showed</summary>'; Sum ''; Sum '```'; Get-Content "$out\about-text.txt" | Select-Object -First 40 | ForEach-Object { Sum $_ }; Sum '```'; Sum '</details>' }
if ($script:fails -gt 0) { exit 1 }
exit 0

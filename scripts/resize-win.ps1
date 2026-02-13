param(
  [switch]$ListMonitors,

  # Optional: helps match window titles / processes for VS Code forks (e.g. "Antigravity")
  [string]$AppHint = "",

  [int]$Width = 0,
  [int]$Height = 0,
  [int]$X = 0,
  [int]$Y = 0,

  [ValidateSet("none","primary","current","index")]
  [string]$CenterOn = "none",

  [int]$MonitorIndex = 0
)

# Monitor enumeration / work areas
Add-Type -AssemblyName System.Windows.Forms | Out-Null

# Compile a full C# type (ok to include 'using' etc.)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;

namespace Win32 {
  public static class NativeMethods {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Auto)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);
    [DllImport("user32.dll", SetLastError=true)]
    public static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll", CharSet=CharSet.Auto)]
    public static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll", SetLastError=true)]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
  }
}
"@ -Language CSharp

function Get-WindowInfo([IntPtr]$hWnd) {
  $len = [Win32.NativeMethods]::GetWindowTextLength($hWnd)
  $sb  = New-Object System.Text.StringBuilder ($len + 1)
  [void][Win32.NativeMethods]::GetWindowText($hWnd, $sb, $sb.Capacity)

  $cls = New-Object System.Text.StringBuilder 256
  [void][Win32.NativeMethods]::GetClassName($hWnd, $cls, $cls.Capacity)

  $pid = 0
  [void][Win32.NativeMethods]::GetWindowThreadProcessId($hWnd, [ref]$pid)

  return @{ Handle=$hWnd; Title=$sb.ToString(); Class=$cls.ToString(); Pid=$pid }
}

function Get-CodeWindowHandle {
  $hint = $AppHint
  if ($null -eq $hint) { $hint = "" }
  $hint = $hint.Trim()

  # Candidate process patterns (cover VS Code + common forks)
  $procPatterns = @("Code*", "Antigravity*")

  # If user passed a hint, also try a sanitized process-name prefix (spaces/punct removed)
  if ($hint) {
    $san = ($hint -replace '[^A-Za-z0-9]', '')
    if ($san) { $procPatterns += "$san*" }
  }

  $editorProcs = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $pn = $_.ProcessName
    foreach ($pat in $procPatterns) {
      if ($pn -like $pat) { return $true }
    }
    return $false
  }

  $script:target = [IntPtr]::Zero
  $callback = [Win32.NativeMethods+EnumWindowsProc]{
    param([IntPtr]$hWnd, [IntPtr]$lParam)
    if (-not [Win32.NativeMethods]::IsWindowVisible($hWnd)) { return $true }
    $len = [Win32.NativeMethods]::GetWindowTextLength($hWnd)
    if ($len -le 0) { return $true }

    $info = Get-WindowInfo $hWnd

    $isEditorPid = $false
    foreach ($p in $editorProcs) { if ($p.Id -eq $info.Pid) { $isEditorPid = $true; break } }

    $looksElectron = $info.Class -like "Chrome_WidgetWin_*"

    $looksTitle = ($info.Title -like "*Visual Studio Code*") `
              -or ($info.Title -like "*Extension Development Host*") `
              -or ($info.Title -like "*Antigravity*")

    if ($hint) {
      # Remove wildcard chars from hint so -like doesn't behave unexpectedly
      $safeHint = $hint -replace '\*', '' -replace '\?', ''
      if ($safeHint) { $looksTitle = $looksTitle -or ($info.Title -like "*$safeHint*") }
    }

    if ($isEditorPid -or ($looksElectron -and $looksTitle)) {
      $script:target = $hWnd
      return $false
    }
    return $true
  }

  [void][Win32.NativeMethods]::EnumWindows($callback, [IntPtr]::Zero)
  return $target
}

# List monitors for the picker
if ($ListMonitors) {
  $arr = @()
  $screens = [System.Windows.Forms.Screen]::AllScreens
  for ($i=0; $i -lt $screens.Length; $i++) {
    $s = $screens[$i]
    $arr += [pscustomobject]@{
      Index     = $i
      Device    = $s.DeviceName
      Primary   = $s.Primary
      Bounds    = @{ X=$s.Bounds.X; Y=$s.Bounds.Y; Width=$s.Bounds.Width; Height=$s.Bounds.Height }
      WorkArea  = @{ X=$s.WorkingArea.X; Y=$s.WorkingArea.Y; Width=$s.WorkingArea.Width; Height=$s.WorkingArea.Height }
    }
  }
  $arr | ConvertTo-Json -Compress
  return
}

$hWnd = Get-CodeWindowHandle
if ($hWnd -eq [IntPtr]::Zero) {
  throw ("Could not find a visible editor window to resize. Hint: '{0}'" -f $AppHint)
}

# Restore if maximized, bring to front
$SW_RESTORE = 9
$SW_SHOWNORMAL = 1
[void][Win32.NativeMethods]::ShowWindow($hWnd, $SW_RESTORE)
[void][Win32.NativeMethods]::ShowWindow($hWnd, $SW_SHOWNORMAL)
[void][Win32.NativeMethods]::SetForegroundWindow($hWnd)

# Compute center if requested
if ($CenterOn -ne "none") {
  $screen = $null
  switch ($CenterOn) {
    "primary" { $screen = [System.Windows.Forms.Screen]::PrimaryScreen }
    "current" { $screen = [System.Windows.Forms.Screen]::FromHandle($hWnd) }
    "index"   { $all = [System.Windows.Forms.Screen]::AllScreens; if ($MonitorIndex -lt 0 -or $MonitorIndex -ge $all.Length) { throw "MonitorIndex out of range." }; $screen = $all[$MonitorIndex] }
  }
  $wa = $screen.WorkingArea
  if ($Width  -gt $wa.Width)  { $Width  = $wa.Width }
  if ($Height -gt $wa.Height) { $Height = $wa.Height }
  $X = [Math]::Floor($wa.X + ($wa.Width  - $Width ) / 2)
  $Y = [Math]::Floor($wa.Y + ($wa.Height - $Height) / 2)
}

# Apply position & size
$SWP_NOZORDER = 0x0004
$SWP_SHOWWINDOW = 0x0040
$ok = [Win32.NativeMethods]::SetWindowPos($hWnd, [IntPtr]::Zero, $X, $Y, $Width, $Height, ($SWP_NOZORDER -bor $SWP_SHOWWINDOW))
if (-not $ok) { throw "SetWindowPos failed." }

Write-Output ("Resized to {0}x{1} at {2},{3}" -f $Width, $Height, $X, $Y)

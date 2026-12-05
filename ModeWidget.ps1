param([switch]$Diag, [switch]$Snapshot, [string]$Out = 'C:\Users\cwy\Documents\deepseek-harness\default-workspace\onemode\preview3.png')

$ErrorActionPreference = 'Stop'
$ScriptLog = ''
try { if ($PSCommandPath) { $ScriptLog = Join-Path (Split-Path $PSCommandPath -Parent) 'glass.log' } } catch { }
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Drawing;
using System.Windows.Forms;
using System.Runtime.InteropServices;

public class Native {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool ReleaseCapture();
  [DllImport("user32.dll")] public static extern IntPtr SetCapture(IntPtr h);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string win);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int idx);
  [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int idx, int val);
  [DllImport("user32.dll")] public static extern bool SetLayeredWindowAttributes(IntPtr h, int crKey, byte alpha, int flags);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  public static void ToDesktopLayer(IntPtr h) {
    SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x08000000);   // WS_EX_NOACTIVATE
  }
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int m, int w, int l);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }

  [StructLayout(LayoutKind.Sequential)]
  public struct AccentPolicy { public int AccentState; public int AccentFlags; public int GradientColor; public int AnimationId; }
  [StructLayout(LayoutKind.Sequential)]
  public struct WCAD { public int Attribute; public IntPtr Data; public int SizeOfData; }
  [StructLayout(LayoutKind.Sequential)]
  public struct MARGINS { public int Left; public int Right; public int Top; public int Bottom; }

  [DllImport("user32.dll")] public static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WCAD data);
  [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int val, int size);
  [DllImport("dwmapi.dll")] public static extern int DwmExtendFrameIntoClientArea(IntPtr hwnd, ref MARGINS m);

  public static int GlassMode = 1;
  public static int CornerPref = 2;
  public static string LastGlass = "";
  public static bool GlassOkNow = false;
  public static string Glass(IntPtr hwnd, int tint) {
    if (GlassMode == 1) {
      // 方式 1：Win11 系统材质（模糊最真，但圆角只能交给系统，Region 裁不住）
      int bd = 3;
      int hr3 = DwmSetWindowAttribute(hwnd, 38, ref bd, 4);
      int pref2 = CornerPref;           // 2=ROUND 1=DONOTROUND
      int hr1b = DwmSetWindowAttribute(hwnd, 33, ref pref2, 4);
      var m2 = new MARGINS(); m2.Left = 0; m2.Right = 0; m2.Top = 0; m2.Bottom = 0;
      int hrf2 = DwmExtendFrameIntoClientArea(hwnd, ref m2);
      string res2 = "mode=sys bd3=" + hr3 + " corner=" + hr1b + " frame=" + hrf2;
      LastGlass = res2;
      GlassOkNow = (hr3 == 0);
      return res2;
    }

    // 方式 0：accent 亚克力 —— 能被窗口 Region 裁切，所以圆角是真的
    int pref = 1;                       // DWMWCP_DONOTROUND
    int hr1 = DwmSetWindowAttribute(hwnd, 33, ref pref, 4);
    var m = new MARGINS(); m.Left = 0; m.Right = 0; m.Top = 0; m.Bottom = 0;
    int hrf = DwmExtendFrameIntoClientArea(hwnd, ref m);

    var ap = new AccentPolicy();
    ap.AccentState = 4;                 // ACCENT_ENABLE_ACRYLICBLURBEHIND
    ap.AccentFlags = 2;
    ap.GradientColor = tint;            // 0xAABBGGRR
    int size = Marshal.SizeOf(ap);
    IntPtr p = Marshal.AllocHGlobal(size);
    Marshal.StructureToPtr(ap, p, false);
    var d = new WCAD();
    d.Attribute = 19;
    d.Data = p;
    d.SizeOfData = size;
    int ok = SetWindowCompositionAttribute(hwnd, ref d);
    Marshal.FreeHGlobal(p);

    string res = "mode=accent accent=" + ok + " corner=" + hr1 + " frame=" + hrf;
    LastGlass = res;
    GlassOkNow = (ok == 1);
    return res;
  }

  public static long Find() {
    long found = 0;
    EnumWindows(delegate(IntPtr h, IntPtr l) {
      var c = new StringBuilder(256); GetClassNameW(h, c, 256);
      if (c.ToString() != "ApplicationFrameWindow") return true;
      var t = new StringBuilder(512); GetWindowTextW(h, t, 512);
      if (t.ToString().Contains("\u673a\u68b0\u9769\u547d")) { found = h.ToInt64(); return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static string RectStr(long h) {
    RECT r;
    if (!GetWindowRect(new IntPtr(h), out r)) return "0,0,0,0";
    return r.L + "," + r.T + "," + (r.R-r.L) + "," + (r.B-r.T);
  }
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(140);
    mouse_event(0x0002, 0, 0, 0, IntPtr.Zero);
    System.Threading.Thread.Sleep(70);
    mouse_event(0x0004, 0, 0, 0, IntPtr.Zero);
  }
}

// 真玻璃窗口：背景交给 DWM，自己只画前景，双缓冲避免闪烁
public class GlassForm : Form {
  public int Tint = unchecked((int)0x50F7EDE2);
  public bool GlassOk = false;
  public GlassForm() {
    SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint |
             ControlStyles.AllPaintingInWmPaint | ControlStyles.ResizeRedraw, true);
    FormBorderStyle = FormBorderStyle.None;
    BackColor = Color.Black;
    DoubleBuffered = true;
  }
  protected override void OnPaintBackground(PaintEventArgs e) { }
  protected override void OnHandleCreated(EventArgs e) {
    base.OnHandleCreated(e);
    Native.Glass(Handle, Tint);
    Native.ToDesktopLayer(Handle);
    GlassOk = Native.GlassOkNow;
  }
  public void RefreshGlass() { if (IsHandleCreated) { Native.Glass(Handle, Tint); GlassOk = Native.GlassOkNow; } }
}
"@ -ReferencedAssemblies System.Windows.Forms, System.Drawing
[void][Native]::SetProcessDPIAware()

$LABELS   = @{ office = '办公模式'; balanced = '均衡模式'; turbo = '狂暴模式' }
$ORDER    = @('office','balanced','turbo-quiet','turbo-perf')
$RADIOLBL = @{ 'turbo-quiet' = '静音狂暴'; 'turbo-perf' = '高能狂暴' }
$AID_RADIO = @{ 'turbo-quiet' = 'SilentPerformanceModeSwitch'; 'turbo-perf' = 'OverClockingSwitch' }

# 一次遍历同时拿到：所有模式文字 + 两个狂飙单选（省掉 3~4 次 FindAll）
function Get-UiSnapshot($win) {
  $texts = @()
  $quiet = $null
  $perf = $null
  try { $all = $win.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition) } catch { return @{ Texts = $texts; Quiet = $null; Perf = $null } }
  foreach ($e in $all) {
    try {
      $n = $e.Current.Name
      if ($n -and $LABELS.Values -contains $n) {
        $b = $e.Current.BoundingRectangle
        if ($b.Width -gt 5 -and $b.Height -gt 5) {
          $texts += [pscustomobject]@{ Name = $n; X = $b.X; Y = $b.Y; W = $b.Width; H = $b.Height }
        }
        continue
      }
      $aid = $e.Current.AutomationId
      if ($aid -eq 'SilentPerformanceModeSwitch') { $quiet = $e; continue }
      if ($aid -eq 'OverClockingSwitch') { $perf = $e }
    } catch { }
  }
  return @{ Texts = $texts; Quiet = $quiet; Perf = $perf }
}

function Get-ModeTexts($win) { return (Get-UiSnapshot $win).Texts }

function Get-CurrentMode($win) {
  $t = (Get-UiSnapshot $win).Texts
  if ($t.Count -eq 0) { return $null }
  $top = ($t | Sort-Object Y | Select-Object -First 1).Name
  return $top
}

function Find-TextLike($win, [string]$pattern) {
  $t = (Get-UiSnapshot $win).Texts
  return ($t | Where-Object { $_.Name -like $pattern } | Select-Object -First 1)
}

# 窗口是否可用（没被最小化到 -32000）
function Test-WindowUsable([long]$hwnd) {
  $parts = [Native]::RectStr($hwnd) -split ','
  return ([int]$parts[0] -gt -10000 -and [int]$parts[2] -gt 200)
}

function Wait-Usable([long]$hwnd, [int]$ms) {
  $deadline = (Get-Date).AddMilliseconds($ms)
  while ((Get-Date) -lt $deadline) {
    if (Test-WindowUsable $hwnd) { return $true }
    Start-Sleep -Milliseconds 40
  }
  return (Test-WindowUsable $hwnd)
}

# 切换期间把控制中心临时变透明（不闪屏）
function Set-Invisible([long]$hwnd, [bool]$on) {
  try {
    $p = [IntPtr]$hwnd
    if ($on) {
      $ex = [Native]::GetWindowLong($p, -20)
      [void][Native]::SetWindowLong($p, -20, ($ex -bor 0x80000))      # WS_EX_LAYERED
      [void][Native]::SetLayeredWindowAttributes($p, 0, 1, 0x2)       # 几乎全透明
    } else {
      [void][Native]::SetLayeredWindowAttributes($p, 0, 255, 0x2)
      $ex = [Native]::GetWindowLong($p, -20)
      [void][Native]::SetWindowLong($p, -20, ($ex -band (-bnot 0x80000)))
    }
  } catch { }
}

function Switch-Mode([string]$mode) {
  if ($ORDER -notcontains $mode) { return 'bad-mode' }
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  $isTurbo = $mode -like 'turbo-*'
  $label = if ($isTurbo) { $LABELS['turbo'] } else { $LABELS[$mode] }
  $restored = $false
  $hwnd = [Native]::Find()

  # 1) 应用没开 -> 启动（最慢的情况）
  if ($hwnd -eq 0) {
    Start-Process 'ms-controlcenter:'
    $deadline = (Get-Date).AddSeconds(8)
    while ((Get-Date) -lt $deadline -and $hwnd -eq 0) { Start-Sleep -Milliseconds 120; $hwnd = [Native]::Find() }
    if ($hwnd -eq 0) { return 'no-window' }
    [void](Wait-Usable $hwnd 2000)
  }

  # 2) 被最小化才还原，且只还原这一次
  if (-not (Test-WindowUsable $hwnd)) {
    [void][Native]::ShowWindow([IntPtr]$hwnd, 9)
    [void](Wait-Usable $hwnd 900)
    $restored = $true
  }

  $win = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$hwnd)
  if (-not $win) { return 'no-window' }

  $snap = Get-UiSnapshot $win
  # 3) 不在“模式选择”页 -> 点导航（只在需要时）
  if ($snap.Texts.Count -eq 0) {
    try {
      $nav = $win.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::AutomationIdProperty, 'ModeSelectings_NavViewItem')))
      if ($nav) {
        [void][Native]::SetForegroundWindow([IntPtr]$hwnd)
        $b = $nav.Current.BoundingRectangle
        [Native]::Click([int]($b.X + $b.Width/2), [int]($b.Y + $b.Height/2))
        Start-Sleep -Milliseconds 350
        $snap = Get-UiSnapshot $win
      }
    } catch { }
  }

  # 4) 已经是目标模式 -> 直接返回
  $header = $null
  if ($snap.Texts.Count -gt 0) { $header = ($snap.Texts | Sort-Object Y | Select-Object -First 1).Name }
  if (-not $isTurbo -and $header -eq $label) {
    if ($restored) { [void][Native]::ShowWindow([IntPtr]$hwnd, 6) }
    return 'ok'
  }

  # 5) 点目标行（先让窗口到最前，这样点击落点才准）
  $row = $snap.Texts | Where-Object { $_.Name -eq $label } | Sort-Object Y | Select-Object -Last 1
  if (-not $row) { Start-Sleep -Milliseconds 120; $snap = Get-UiSnapshot $win; $row = $snap.Texts | Where-Object { $_.Name -eq $label } | Sort-Object Y | Select-Object -Last 1 }
  if (-not $row) { return 'fail' }

  if ($script:SILENT -eq 1) { Set-Invisible $hwnd $true }
  [void][Native]::SetForegroundWindow([IntPtr]$hwnd)
  Start-Sleep -Milliseconds 60
  [Native]::Click([int]($row.X + $row.W/2), [int]($row.Y + $row.H/2))

  # 6) 轮询标题变化（一般 100~200ms 就变）
  $ok = $false
  if (-not $isTurbo) {
    $deadline = (Get-Date).AddMilliseconds(700)
    while ((Get-Date) -lt $deadline) {
      Start-Sleep -Milliseconds 50
      if ((Get-CurrentMode $win) -eq $label) { $ok = $true; break }
    }
  }

  # 7) 狂飙档：等单选出现，直接用 SelectionItemPattern 选中（不点）
  if ($isTurbo) {
    $rb = $null
    $deadline = (Get-Date).AddMilliseconds(900)
    while ((Get-Date) -lt $deadline -and -not $rb) {
      $snap2 = Get-UiSnapshot $win
      $rb = if ($mode -eq 'turbo-quiet') { $snap2.Quiet } else { $snap2.Perf }
      if (-not $rb) { Start-Sleep -Milliseconds 60 }
    }
    if ($rb) {
      try {
        $pat = $rb.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern)
        if (-not $pat.Current.IsSelected) { $pat.Select() }
        Start-Sleep -Milliseconds 120
        $ok = $pat.Current.IsSelected
      } catch {
        try {
          $b = $rb.Current.BoundingRectangle
          [Native]::Click([int]($b.X + $b.Width/2), [int]($b.Y + $b.Height/2))
          Start-Sleep -Milliseconds 200
          $ok = $true
        } catch { }
      }
    }
    if (-not $ok) {
      $t2 = Find-TextLike $win ('*' + $RADIOLBL[$mode] + '*')
      if ($t2) {
        [Native]::Click([int]($t2.X + $t2.W/2), [int]($t2.Y + $t2.H/2))
        Start-Sleep -Milliseconds 200
        $ok = $true
      }
    }
  }

  if ($script:SILENT -eq 1) { Set-Invisible $hwnd $false }
  if ($restored) { [void][Native]::ShowWindow([IntPtr]$hwnd, 6) }

  $sw.Stop()
  if ($script:LogPath) {
    try {
      ('{0} switch {1} -> {2} in {3} ms (restored={4} silent={5})' -f (Get-Date -Format 'HH:mm:ss'), $mode, $(if ($ok) { 'ok' } else { 'fail' }), $sw.ElapsedMilliseconds, $restored, $script:SILENT) |
        Out-File -FilePath $script:LogPath -Encoding UTF8 -Append
    } catch { }
  }
  if ($ok) { return 'ok' }
  return 'fail'
}

$PW = 304; $PH = 150
$MINW = 236; $MINH = 120; $MAXW = 640; $MAXH = 420

# ---- 可调参数（滑块单位是整数，绘制时再换算）----
$SET = [ordered]@{
  CDMAX = 118     # 圆直径上限 40..140
  FS    = 100     # 字号缩放 70..170 → FS/100
  OL    = 14      # 轮廓粗细 5..40   → OL/10 (px)
  SEG   = 14      # 分隔线粗细 5..40 → SEG/10
  ROUND = 1       # 1 = 圆角 0 = 直角
  WASH  = 60      # 背景亮度 0..255（255 = 纯白面板）
  TALIGN = 0      # 1 = 标题居中
  SILENT = 1      # 1 = 切换时控制中心临时透明（不闪屏）
  TDIST = 14      # 标题与圆之间的额外间距
  GAP   = 14      # 圆之间间距 4..30
  BOLD  = 1       # 1 加粗 0 常规
  TXT   = 'FFFFFF'  # 文字颜色
  ACC   = '34D09E'  # 强调色
  FILL  = 20        # 圆内填充 0..80
  TSIZE = 100       # 标题字号缩放 60..200
  TBOLD = 1         # 标题加粗
  TTXT  = 'FFFFFF'  # 标题颜色
  TSX   = 16        # 标题左边距
  TSY   = 8         # 标题上边距
}

function Get-SetColor([string]$hex, [int]$alpha = 255) {
  try {
    $c = [System.Drawing.ColorTranslator]::FromHtml('#' + $hex)
    return [System.Drawing.Color]::FromArgb($alpha, $c.R, $c.G, $c.B)
  } catch {
    return [System.Drawing.Color]::FromArgb($alpha, 255, 255, 255)
  }
}

function New-RoundPath([int]$w, [int]$h, [int]$r) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = $r * 2
  if ($r -le 0) { $p.AddRectangle((New-Object System.Drawing.Rectangle 0,0,$w,$h)); return $p }
  $p.AddArc(0, 0, $d, $d, 180, 90)
  $p.AddArc(($w-$d), 0, $d, $d, 270, 90)
  $p.AddArc(($w-$d), ($h-$d), $d, $d, 0, 90)
  $p.AddArc(0, ($h-$d), $d, $d, 90, 90)
  $p.CloseFigure()
  return $p
}

function Update-Region {
  if (-not $script:ui) { return }
  try {
    if ($false) {
      $script:ui.Region = $null
    } else {
      $script:ui.Region = $null
    }
  } catch { }
}
function Get-Layout([int]$W, [int]$H) {
  $padX = 16; $gap = [int]$SET.GAP; $titleBand = [int](14 + 11.5 * ([double]$SET.TSIZE / 100) * 1.7 + [int]$SET.TDIST); $bottomPad = 14
  $availW = $W - 2 * $padX
  $availH = $H - $titleBand - $bottomPad
  if ($availH -lt 26) { $availH = 26 }
  $dByW = ($availW - 2 * $gap) / 3
  $d = [int][Math]::Min([Math]::Min($dByW, $availH), [int]$SET.CDMAX)
  if ($d -lt 26) { $d = 26 }
  $cy = [int]($titleBand + ($availH / 2))
  $totalW = 3 * $d + 2 * $gap
  $left = [int](($W - $totalW) / 2)
  $xs = @()
  for ($i = 0; $i -lt 3; $i++) { $xs += [int]($left + ($d / 2) + $i * ($d + $gap)) }
  return [pscustomobject]@{ D = $d; R = [int]($d / 2); CY = $cy; XS = $xs }
}

function Draw-Panel([System.Drawing.Graphics]$g, [int]$W, [int]$H, [string]$activeMode, [int]$hoverIdx) {
  $g.SmoothingMode = 'AntiAlias'
  $g.TextRenderingHint = 'AntiAliasGridFit'
  $L = Get-Layout $W $H

  $txtCol = Get-SetColor $SET.TXT 246
  $midCol = Get-SetColor $SET.TXT 236
  $acc    = Get-SetColor $SET.ACC 255
  $olW    = [double]$SET.OL / 10
  $segW   = [double]$SET.SEG / 10
  $boldF  = if ($SET.BOLD -eq 1) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
  $fsScale = [double]$SET.FS / 100

  # 先压暗再提亮：这样“背景亮度”拉满就是纯白

  # 白雾（透明度拉满 = 纯白面板）
  $wAlpha = [Math]::Min(255, [int]$SET.WASH)
  $wash = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Point 0,0), (New-Object System.Drawing.Point 0,$H),
    [System.Drawing.Color]::FromArgb($wAlpha,255,255,255),
    [System.Drawing.Color]::FromArgb([Math]::Min(255,[int]($wAlpha * 0.86)),255,255,255))
  $g.FillRectangle($wash, 0, 0, $W, $H)

  $topGlow = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Point 0,0), (New-Object System.Drawing.Point 0,24),
    [System.Drawing.Color]::FromArgb(30,255,255,255), [System.Drawing.Color]::FromArgb(0,255,255,255))
  $g.FillRectangle($topGlow, 0, 0, $W, 24)

  $border = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Point 0,0), (New-Object System.Drawing.Point 0,$H),
    [System.Drawing.Color]::FromArgb(96,255,255,255), [System.Drawing.Color]::FromArgb(18,255,255,255))
  $pen = New-Object System.Drawing.Pen $border, 1
  $pen.Alignment = 'Inset'
  $g.DrawPath($pen, (New-RoundPath $W $H $(if ([int]$SET.ROUND -eq 1) { 8 } else { 0 })))

  $white  = New-Object System.Drawing.SolidBrush $txtCol
  $mid    = New-Object System.Drawing.SolidBrush $midCol
  $shadow = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(120,0,0,0))
  $tSize = [double](11.5 * ([double]$SET.TSIZE / 100))
  $tBold = if ($SET.TBOLD -eq 1) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
  $tCol = Get-SetColor $SET.TTXT 246
  $fTitle = New-Object System.Drawing.Font('Microsoft YaHei UI', $tSize, $tBold)

  $sfC = New-Object System.Drawing.StringFormat
  $sfC.Alignment = 'Center'
  $sfC.LineAlignment = 'Center'
  $sfC.FormatFlags = 'NoWrap'

  $titleTxt = '性能模式'
  if ([int]$SET.TALIGN -eq 1) {
    $tw = $g.MeasureString($titleTxt, $fTitle).Width
    $tx = [int](($W - $tw) / 2)
    if ($tx -lt 4) { $tx = 4 }
  } else { $tx = [int]$SET.TSX }
  $g.DrawString($titleTxt, $fTitle, $shadow, ($tx + 1), ([int]$SET.TSY + 1))
  $g.DrawString($titleTxt, $fTitle, (New-Object System.Drawing.SolidBrush $tCol), $tx, [int]$SET.TSY)

  $cxBtn = $W - 24; $cyBtn = 19
  $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(60,0,0,0))), ($cxBtn-10), ($cyBtn-10), 20, 20)
  $g.DrawEllipse((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(70,255,255,255)), 1), ($cxBtn-10), ($cyBtn-10), 20, 20)
  $penX = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(210,255,255,255)), 1.3
  $penX.StartCap = 'Round'; $penX.EndCap = 'Round'
  $g.DrawLine($penX, ($cxBtn-4), ($cyBtn-4), ($cxBtn+4), ($cyBtn+4))
  $g.DrawLine($penX, ($cxBtn+4), ($cyBtn-4), ($cxBtn-4), ($cyBtn+4))

  $baseFs = if ($L.D -ge 100) { 15 } elseif ($L.D -ge 88) { 13.5 } elseif ($L.D -ge 74) { 12 } elseif ($L.D -ge 60) { 11 } elseif ($L.D -ge 48) { 10 } else { 8.5 }
  $baseFs = $baseFs * $fsScale
  $fillBase = [int]$SET.FILL

  # ---- 前两个整圆 ----
  $names = @('office', 'balanced')
  for ($i = 0; $i -lt 2; $i++) {
    $key = $names[$i]
    $x = $L.XS[$i]
    $isActive = ($activeMode -eq $key)
    $isHover = ($hoverIdx -eq $i)
    $left = $x - $L.R; $top = $L.CY - $L.R
    $rect = New-Object System.Drawing.Rectangle $left, $top, $L.D, $L.D

    if ($isActive) {
      $layers = @(@(14,58), @(8,41), @(3,23))
      foreach ($ly in $layers) {
        $pad = $ly[0]
        $gb2 = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($ly[1],$acc.R,$acc.G,$acc.B))
        $g.FillEllipse($gb2, ($left-$pad), ($top-$pad), ($L.D+2*$pad), ($L.D+2*$pad))
        $gb2.Dispose()
      }
    }

    $fill = if ($isActive) { [Math]::Min(80, $fillBase + 40) } elseif ($isHover) { [Math]::Min(80, $fillBase + 22) } else { $fillBase }
    $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($fill,255,255,255))), $rect)

    if ($isActive) {
      $g.DrawEllipse((New-Object System.Drawing.Pen ($acc), ($olW + 1)), $rect)
    } else {
      $a = if ($isHover) { 150 } else { 96 }
      $g.DrawEllipse((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb($a,255,255,255)), $olW), $rect)
    }
    $inner = New-Object System.Drawing.Rectangle ($left+1), ($top+1), ($L.D-2), ($L.D-2)
    $g.DrawEllipse((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(28,0,0,0)), 1), $inner)

    $txt = if ($key -eq 'office') { '办公' } else { '均衡' }
    $fTxt = New-Object System.Drawing.Font('Microsoft YaHei UI', $baseFs, $boldF)
    $brush = if ($isActive -or $isHover) { $white } else { $mid }
    $g.DrawString($txt, $fTxt, $shadow, (New-Object System.Drawing.RectangleF $left, ($top+1.5), $L.D, $L.D), $sfC)
    $g.DrawString($txt, $fTxt, $brush, (New-Object System.Drawing.RectangleF $left, $top, $L.D, $L.D), $sfC)
  }

  # ---- 狂暴：上下半圆 ----
  $x = $L.XS[2]
  $left = $x - $L.R; $top = $L.CY - $L.R
  $rect = New-Object System.Drawing.Rectangle $left, $top, $L.D, $L.D

  $topActive = ($activeMode -eq 'turbo-quiet')
  $botActive = ($activeMode -eq 'turbo-perf')
  $topHover = ($hoverIdx -eq 2)
  $botHover = ($hoverIdx -eq 3)

  if ($topActive -or $botActive) {
    $layers = @(@(14,48), @(8,34), @(3,19))
    foreach ($ly in $layers) {
      $pad = $ly[0]
      $gb2 = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($ly[1],$acc.R,$acc.G,$acc.B))
      $g.FillEllipse($gb2, ($left-$pad), ($top-$pad), ($L.D+2*$pad), ($L.D+2*$pad))
      $gb2.Dispose()
    }
  }

  # 选中的半圆：用强调色填充 + 加粗描边，一眼能看出来
  $fillTop = if ($topActive) { $null } elseif ($topHover) { 40 } else { [int]$SET.FILL }
  $fillBot = if ($botActive) { $null } elseif ($botHover) { 40 } else { [Math]::Min(80, [int]$SET.FILL + 8) }

  $pTop = New-Object System.Drawing.Drawing2D.GraphicsPath
  $pTop.AddArc($rect, 180, 180); $pTop.AddLine(($left+$L.D), ($top+$L.R), $left, ($top+$L.R)); $pTop.CloseFigure()
  $pBot = New-Object System.Drawing.Drawing2D.GraphicsPath
  $pBot.AddArc($rect, 0, 180); $pBot.AddLine($left, ($top+$L.R), ($left+$L.D), ($top+$L.R)); $pBot.CloseFigure()

  if ($topActive) {
    $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(96,$acc.R,$acc.G,$acc.B))), $pTop)
  } else {
    $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($fillTop,255,255,255))), $pTop)
  }
  if ($botActive) {
    $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(110,$acc.R,$acc.G,$acc.B))), $pBot)
  } else {
    $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($fillBot,255,255,255))), $pBot)
  }

  $arcW = [Math]::Max(3.0, $olW + 1.5)
  if ($topActive) { $g.DrawArc((New-Object System.Drawing.Pen ($acc), $arcW), $rect, 180, 180) }
  else { $g.DrawArc((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb($(if ($topHover) { 170 } else { 96 }),255,255,255)), $olW), $rect, 180, 180) }
  if ($botActive) { $g.DrawArc((New-Object System.Drawing.Pen ($acc), $arcW), $rect, 0, 180) }
  else { $g.DrawArc((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb($(if ($botHover) { 170 } else { 96 }),255,255,255)), $olW), $rect, 0, 180) }

  $sx1 = [int]($x - $L.R * 0.93); $sx2 = [int]($x + $L.R * 0.93)
  $g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(120,0,0,0)), ($segW + 1)), $sx1, ($L.CY-1), $sx2, ($L.CY-1))
  $g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(160,255,255,255)), $segW), $sx1, $L.CY, $sx2, $L.CY)

  $fsHalf = [Math]::Max(7.5, $baseFs - 2.5)
  $fHalf = New-Object System.Drawing.Font('Microsoft YaHei UI', $fsHalf, $boldF)
  $segH = [int]($L.D * 0.5)
  $bTop = if ($topActive -or $topHover) { $white } else { $mid }
  $bBot = if ($botActive -or $botHover) { $white } else { $mid }
  $rt = New-Object System.Drawing.RectangleF $left, ($L.CY - $segH), $L.D, $segH
  $rb = New-Object System.Drawing.RectangleF $left, $L.CY, $L.D, $segH
  $g.DrawString('静音', $fHalf, $shadow, (New-Object System.Drawing.RectangleF $left, ($L.CY - $segH + 1.5), $L.D, $segH), $sfC)
  $g.DrawString('静音', $fHalf, $bTop, $rt, $sfC)
  $g.DrawString('高能', $fHalf, $shadow, (New-Object System.Drawing.RectangleF $left, ($L.CY + 1.5), $L.D, $segH), $sfC)
  $g.DrawString('高能', $fHalf, $bBot, $rb, $sfC)
}

# ---- 配置读写 ----
$CfgPath = ''
$CfgW = $PW; $CfgH = $PH; $CfgX = -1; $CfgY = -1
if (-not $Diag -and -not $Snapshot) {
  try {
    if ($PSCommandPath) { $CfgPath = Join-Path (Split-Path $PSCommandPath -Parent) 'panel.cfg' }
    if ($CfgPath -and (Test-Path $CfgPath)) {
      foreach ($line in (Get-Content $CfgPath -Encoding UTF8)) {
        if ($line -match '^\s*W\s*=\s*(\d+)') { $CfgW = [int]$Matches[1] }
        if ($line -match '^\s*H\s*=\s*(\d+)') { $CfgH = [int]$Matches[1] }
        if ($line -match '^\s*X\s*=\s*(-?\d+)') { $CfgX = [int]$Matches[1] }
        if ($line -match '^\s*Y\s*=\s*(-?\d+)') { $CfgY = [int]$Matches[1] }
        if ($line -match '^\s*([A-Z]+)\s*=\s*([^\s]+)') {
          $k = $Matches[1]; $v = $Matches[2]
          if ($SET.Contains($k)) {
            if ($k -eq 'TXT' -or $k -eq 'ACC') { $SET[$k] = $v }
            else { $SET[$k] = [int]$v }
          }
        }
      }
    }
  } catch { }
  if ($CfgW -ge $MINW -and $CfgW -le $MAXW) { $PW = $CfgW }
  if ($CfgH -ge $MINH -and $CfgH -le $MAXH) { $PH = $CfgH }
}

function Save-PanelCfg([int]$w, [int]$h, [int]$x, [int]$y) {
  if (-not $CfgPath) { return }
  try {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("W=$w")
    [void]$sb.AppendLine("H=$h")
    [void]$sb.AppendLine("X=$x")
    [void]$sb.AppendLine("Y=$y")
    foreach ($k in $SET.Keys) { [void]$sb.AppendLine("$k=$($SET[$k])") }
    [System.IO.File]::WriteAllText($CfgPath, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
  } catch { }
}

# ---------------- 设置窗口（表格布局，DPI 变化也不会挤）----------------
function Update-SetValueLabel($lbl, $key) {
  $v = $SET[$key]
  switch ($key) {
    'DIM'   { $lbl.Text = ('{0}%' -f $v) }
    'FS'    { $lbl.Text = ('{0}%' -f $v) }
    'OL'    { $lbl.Text = ('{0:0.0}px' -f ($v / 10)) }
    'SEG'   { $lbl.Text = ('{0:0.0}px' -f ($v / 10)) }
    'TSIZE' { $lbl.Text = ('{0}%' -f $v) }
    default { $lbl.Text = ('' + $v) }
  }
}

function Apply-AndRepaint {
  try { Save-PanelCfg $script:ui.Width $script:ui.Height $script:ui.Location.X $script:ui.Location.Y } catch { }
  try { [Native]::CornerPref = if ([int]$SET.ROUND -eq 1) { 2 } else { 1 } } catch { }
  try { $script:ui.RefreshGlass() } catch { }
  try { $script:ui.Invalidate() } catch { }
}

function New-FlatButton([string]$caption, [int]$w, [int]$h) {
  $b = New-Object System.Windows.Forms.Button
  $b.Text = $caption
  $b.Size = New-Object System.Drawing.Size($w, $h)
  $b.FlatStyle = 'Flat'
  $b.BackColor = [System.Drawing.Color]::FromArgb(44,48,58)
  $b.ForeColor = [System.Drawing.Color]::FromArgb(232,236,242)
  return $b
}

function Show-Settings {
  $s = New-Object System.Windows.Forms.Form
  $s.Text = '性能模式 · 设置'
  $s.FormBorderStyle = 'FixedDialog'
  $s.MaximizeBox = $false
  $s.MinimizeBox = $false
  $s.StartPosition = 'CenterScreen'
  $s.BackColor = [System.Drawing.Color]::FromArgb(26,28,34)
  $s.ForeColor = [System.Drawing.Color]::FromArgb(232,236,242)
  $s.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
  $s.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::None
  $s.TopMost = $true

  $rows = @(
    @{ k='WASH';  t='背景亮度';     min=0;   max=255 },
    @{ k='CDMAX'; t='圆直径上限';   min=40;  max=140 },
    @{ k='FS';    t='字号缩放';     min=70;  max=170 },
    @{ k='OL';    t='轮廓粗细';     min=5;   max=40  },
    @{ k='SEG';   t='分隔线粗细';   min=5;   max=40  },
    @{ k='GAP';   t='圆间距';       min=4;   max=30  },
    @{ k='FILL';  t='圆内填充';     min=0;   max=80  },
    @{ k='TSIZE'; t='标题字号';     min=60;  max=200 },
    @{ k='TSX';   t='标题左边距';   min=0;   max=200 },
    @{ k='TSY';   t='标题上边距';   min=0;   max=40  },
    @{ k='TDIST'; t='标题下边距';   min=0;   max=60  }
  )

  $sliderCount = $rows.Count
  $toggleCount = 5
  $rowHeights = @()
  for ($i = 0; $i -lt $sliderCount; $i++) { $rowHeights += 34 }
  for ($i = 0; $i -lt $toggleCount; $i++) { $rowHeights += 38 }
  $rowHeights += 42
  $rowHeights += 62
  $totalH = 20
  foreach ($h in $rowHeights) { $totalH += $h }
  $s.ClientSize = New-Object System.Drawing.Size(430, $totalH)

  $tlp = New-Object System.Windows.Forms.TableLayoutPanel
  $tlp.Dock = 'Fill'
  $tlp.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 8)
  $tlp.ColumnCount = 3
  $tlp.RowCount = $rowHeights.Count
  [void]$tlp.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Absolute, 96)))
  [void]$tlp.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
  [void]$tlp.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Absolute, 62)))
  foreach ($h in $rowHeights) {
    [void]$tlp.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, $h)))
  }
  $s.Controls.Add($tlp)

  $ri = 0
  foreach ($r in $rows) {
    $lb = New-Object System.Windows.Forms.Label
    $lb.Text = $r.t
    $lb.Dock = 'Fill'
    $lb.TextAlign = 'MiddleLeft'
    $tlp.Controls.Add($lb, 0, $ri)

    $tb = New-Object System.Windows.Forms.TrackBar
    $tb.Minimum = $r.min; $tb.Maximum = $r.max
    $tb.TickStyle = 'None'
    $tb.SmallChange = 1; $tb.LargeChange = 5
    $tb.Dock = 'Fill'
    $tb.Value = [Math]::Max($r.min, [Math]::Min($r.max, [int]$SET[$r.k]))
    $tlp.Controls.Add($tb, 1, $ri)

    $vl = New-Object System.Windows.Forms.Label
    $vl.Dock = 'Fill'
    $vl.TextAlign = 'MiddleRight'
    Update-SetValueLabel $vl $r.k
    $tlp.Controls.Add($vl, 2, $ri)

    $key = $r.k
    $tb.Add_ValueChanged({
      param($src, $ev)
      $SET[$key] = $src.Value
      Update-SetValueLabel $vl $key
      Apply-AndRepaint
    }.GetNewClosure())
    $ri++
  }

  $btRound = New-FlatButton '面板圆角' 380 32
  $btRound.Text = if ([int]$SET.ROUND -eq 1) { '面板圆角：圆角' } else { '面板圆角：直角' }
  $btRound.Dock = 'Fill'
  $btRound.Add_Click({
    $SET.ROUND = if ([int]$SET.ROUND -eq 1) { 0 } else { 1 }
    $btRound.Text = if ([int]$SET.ROUND -eq 1) { '面板圆角：圆角' } else { '面板圆角：直角' }
    Apply-AndRepaint
  }.GetNewClosure())
  $tlp.Controls.Add($btRound, 0, $ri); $tlp.SetColumnSpan($btRound, 3); $ri++

  $btAlign = New-FlatButton '标题对齐' 380 32
  $btAlign.Text = if ([int]$SET.TALIGN -eq 1) { '标题：居中' } else { '标题：靠左（用左边距）' }
  $btAlign.Dock = 'Fill'
  $btAlign.Add_Click({
    $SET.TALIGN = if ([int]$SET.TALIGN -eq 1) { 0 } else { 1 }
    $btAlign.Text = if ([int]$SET.TALIGN -eq 1) { '标题：居中' } else { '标题：靠左（用左边距）' }
    Apply-AndRepaint
  }.GetNewClosure())
  $tlp.Controls.Add($btAlign, 0, $ri); $tlp.SetColumnSpan($btAlign, 3); $ri++

  $btBold = New-FlatButton '字重' 380 32
  $btBold.Text = if ([int]$SET.BOLD -eq 1) { '圆内文字：加粗' } else { '圆内文字：常规' }
  $btBold.Dock = 'Fill'
  $btBold.Add_Click({
    $SET.BOLD = if ([int]$SET.BOLD -eq 1) { 0 } else { 1 }
    $btBold.Text = if ([int]$SET.BOLD -eq 1) { '圆内文字：加粗' } else { '圆内文字：常规' }
    Apply-AndRepaint
  }.GetNewClosure())
  $tlp.Controls.Add($btBold, 0, $ri); $tlp.SetColumnSpan($btBold, 3); $ri++

  $btTB = New-FlatButton '标题字重' 380 32
  $btTB.Text = if ([int]$SET.TBOLD -eq 1) { '标题：加粗' } else { '标题：常规' }
  $btTB.Dock = 'Fill'
  $btTB.Add_Click({
    $SET.TBOLD = if ([int]$SET.TBOLD -eq 1) { 0 } else { 1 }
    $btTB.Text = if ([int]$SET.TBOLD -eq 1) { '标题：加粗' } else { '标题：常规' }
    Apply-AndRepaint
  }.GetNewClosure())
  $tlp.Controls.Add($btTB, 0, $ri); $tlp.SetColumnSpan($btTB, 3); $ri++

  $btSilent = New-FlatButton '静默切换' 380 32
  $btSilent.Text = if ([int]$SET.SILENT -eq 1) { '静默切换：开（切换时控制中心临时透明）' } else { '静默切换：关' }
  $btSilent.Dock = 'Fill'
  $btSilent.Add_Click({
    $SET.SILENT = if ([int]$SET.SILENT -eq 1) { 0 } else { 1 }
    $script:SILENT = [int]$SET.SILENT
    $btSilent.Text = if ([int]$SET.SILENT -eq 1) { '静默切换：开（切换时控制中心临时透明）' } else { '静默切换：关' }
    Apply-AndRepaint
  }.GetNewClosure())
  $tlp.Controls.Add($btSilent, 0, $ri); $tlp.SetColumnSpan($btSilent, 3); $ri++
  # 颜色行
  $pnl = New-Object System.Windows.Forms.FlowLayoutPanel
  $pnl.Dock = 'Fill'
  $pnl.FlowDirection = 'LeftToRight'
  $tlp.Controls.Add($pnl, 0, $ri); $tlp.SetColumnSpan($pnl, 3)

  $btTxt = New-FlatButton '文字颜色' 118 32
  $btTxt.Add_Click({
    $cd = New-Object System.Windows.Forms.ColorDialog
    $cd.Color = Get-SetColor $SET.TXT
    if ($cd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
      $SET.TXT = ('{0:X2}{1:X2}{2:X2}' -f $cd.Color.R, $cd.Color.G, $cd.Color.B)
      Apply-AndRepaint
    }
  }.GetNewClosure())
  $pnl.Controls.Add($btTxt)

  $btAcc = New-FlatButton '强调色' 118 32
  $btAcc.Add_Click({
    $cd = New-Object System.Windows.Forms.ColorDialog
    $cd.Color = Get-SetColor $SET.ACC
    if ($cd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
      $SET.ACC = ('{0:X2}{1:X2}{2:X2}' -f $cd.Color.R, $cd.Color.G, $cd.Color.B)
      Apply-AndRepaint
    }
  }.GetNewClosure())
  $pnl.Controls.Add($btAcc)

  $btTC = New-FlatButton '标题颜色' 118 32
  $btTC.Add_Click({
    $cd = New-Object System.Windows.Forms.ColorDialog
    $cd.Color = Get-SetColor $SET.TTXT
    if ($cd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
      $SET.TTXT = ('{0:X2}{1:X2}{2:X2}' -f $cd.Color.R, $cd.Color.G, $cd.Color.B)
      Apply-AndRepaint
    }
  }.GetNewClosure())
  $pnl.Controls.Add($btTC)
  $ri++

  # 底部
  $pnl2 = New-Object System.Windows.Forms.FlowLayoutPanel
  $pnl2.Dock = 'Fill'
  $pnl2.FlowDirection = 'LeftToRight'
  $tlp.Controls.Add($pnl2, 0, $ri); $tlp.SetColumnSpan($pnl2, 3)

  $btReset = New-FlatButton '恢复默认' 110 40
  $btReset.Add_Click({
    $d = @{ TDIST=14; SILENT=1; WASH=60; CDMAX=118; FS=100; OL=14; SEG=14; GAP=14; BOLD=1; FILL=20; TSIZE=100; TBOLD=1; TSX=16; TSY=8; TALIGN=0; ROUND=1; TXT='FFFFFF'; TTXT='FFFFFF'; ACC='34D09E' }
    foreach ($k in $d.Keys) { $SET[$k] = $d[$k] }
    Apply-AndRepaint
    $s.Close()
    Show-Settings
  }.GetNewClosure())
  $pnl2.Controls.Add($btReset)

  $btOk = New-FlatButton '完成' 110 40
  $btOk.BackColor = [System.Drawing.Color]::FromArgb(52,208,158)
  $btOk.ForeColor = [System.Drawing.Color]::FromArgb(16,20,24)
  $btOk.Add_Click({ Apply-AndRepaint; $s.Close() })
  $pnl2.Controls.Add($btOk)

  $hint = New-Object System.Windows.Forms.Label
  $hint.Text = '改动即时生效，写入 panel.cfg'
  $hint.ForeColor = [System.Drawing.Color]::FromArgb(150,158,170)
  $hint.AutoSize = $true
  $hint.Margin = New-Object System.Windows.Forms.Padding(10, 12, 0, 0)
  $pnl2.Controls.Add($hint)

  [void]$s.ShowDialog()
}


if ($Snapshot) {
  # 用真实桌面做底 + 模糊，模拟亚克力的观感，检查版式
  $bd = New-Object System.Drawing.Bitmap $PW, $PH
  $g0 = [System.Drawing.Graphics]::FromImage($bd)
  $g0.CopyFromScreen(2200, 1090, 0, 0, (New-Object System.Drawing.Size $PW, $PH))
  $g0.Dispose()
  $sw = [Math]::Max(4, [int]($PW/16)); $sh = [Math]::Max(4, [int]($PH/16))
  $sm = New-Object System.Drawing.Bitmap $sw, $sh
  $gs = [System.Drawing.Graphics]::FromImage($sm)
  $gs.InterpolationMode = 'HighQualityBicubic'
  $gs.DrawImage($bd, (New-Object System.Drawing.Rectangle 0,0,$sw,$sh))
  $gs.Dispose()
  $canvas = New-Object System.Drawing.Bitmap $PW, $PH
  $gc2 = [System.Drawing.Graphics]::FromImage($canvas)
  $gc2.InterpolationMode = 'HighQualityBicubic'
  $gc2.DrawImage($sm, (New-Object System.Drawing.Rectangle 0,0,$PW,$PH))
  Draw-Panel $gc2 $PW $PH 'turbo-quiet' 2
  $canvas.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  Write-Output ('saved ' + $Out)
  exit 0
}

if ($Diag) {
  $t = [GlassForm]::new()
  $t.Size = New-Object System.Drawing.Size($PW, $PH)
  $h = $t.Handle
  Write-Output ([Native]::Glass($h, $t.Tint))
  Write-Output ('hwnd=' + $h)
  $t.Dispose()
  exit 0
}


$f = New-Object GlassForm
$f.MinimumSize = New-Object System.Drawing.Size($MINW, $MINH)
$f.MaximumSize = New-Object System.Drawing.Size($MAXW, $MAXH)
$f.Size = New-Object System.Drawing.Size($PW, $PH)
$f.StartPosition = 'Manual'
$f.TopMost = $false
$f.KeyPreview = $true
$f.Text = '性能模式'
$f.ShowInTaskbar = $false
$sa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
if ($CfgX -ge 0 -and $CfgY -ge 0 -and $CfgX -lt ($sa.Right - 80) -and $CfgY -lt ($sa.Bottom - 60)) {
  $f.Location = New-Object System.Drawing.Point($CfgX, $CfgY)
} else {
  $f.Location = New-Object System.Drawing.Point(($sa.Right - $PW - 24), ($sa.Bottom - $PH - 24))
}

$GLASS_MODE = 1   # 1 = 系统材质（圆角由 DWM 真裁）  0 = accent 亚克力
[Native]::GlassMode = $GLASS_MODE
try { [Native]::CornerPref = if ([int]$SET.ROUND -eq 1) { 2 } else { 1 } } catch { }
$script:ui = $f
$script:SILENT = [int]$SET.SILENT
$script:LogPath = $ScriptLog
Update-Region
$script:activeMode = $null
$script:hoverIdx = -1
$script:busy = $false
$script:mode = ''
$script:rEdge = ''
$script:rScreen = New-Object System.Drawing.Point 0, 0
$script:rSize = $f.Size
$script:mScreen = New-Object System.Drawing.Point 0,0
$script:mLoc = $f.Location
$script:rLoc = $f.Location

$f.Add_Paint({
  param($s, $e)
  if (-not $f.GlassOk) {
    # 系统不支持时兜底：深色实心面板，至少不难看
    $e.Graphics.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(246,18,20,22))), (New-RoundPath $f.Width $f.Height $RAD))
  }
  Draw-Panel $e.Graphics $f.Width $f.Height $script:activeMode $script:hoverIdx
})

$f.Add_MouseMove({
  param($s, $e)
  if ($script:mode -eq 'move') {
    $p = $f.PointToScreen($e.Location)
    $nx = $script:mLoc.X + ($p.X - $script:mScreen.X)
    $ny = $script:mLoc.Y + ($p.Y - $script:mScreen.Y)
    try {
      $wa = [System.Windows.Forms.Screen]::FromPoint((New-Object System.Drawing.Point $p.X, $p.Y)).WorkingArea
      $T = 18
      if ([Math]::Abs($nx - $wa.Left) -le $T) { $nx = $wa.Left }
      if ([Math]::Abs(($nx + $f.Width) - $wa.Right) -le $T) { $nx = $wa.Right - $f.Width }
      if ([Math]::Abs($ny - $wa.Top) -le $T) { $ny = $wa.Top }
      if ([Math]::Abs(($ny + $f.Height) - $wa.Bottom) -le $T) { $ny = $wa.Bottom - $f.Height }
    } catch { }
    $f.Location = New-Object System.Drawing.Point([int]$nx, [int]$ny)
    return
  }
  if ($script:mode -eq 'resize') {
    $p = $f.PointToScreen($e.Location)
    $dx = $p.X - $script:rScreen.X
    $dy = $p.Y - $script:rScreen.Y
    $edge = $script:rEdge
    $nw = $script:rSize.Width; $nh = $script:rSize.Height
    $nx = $script:rLoc.X; $ny = $script:rLoc.Y
    if ($edge -match 'w') {
      $nw = $script:rSize.Width - $dx
      if ($nw -lt $MINW) { $nw = $MINW }
      if ($nw -gt $MAXW) { $nw = $MAXW }
      $nx = $script:rLoc.X + $script:rSize.Width - $nw
    } elseif ($edge -match 'e') {
      $nw = $script:rSize.Width + $dx
      if ($nw -lt $MINW) { $nw = $MINW }
      if ($nw -gt $MAXW) { $nw = $MAXW }
    }
    if ($edge -match 'n') {
      $nh = $script:rSize.Height - $dy
      if ($nh -lt $MINH) { $nh = $MINH }
      if ($nh -gt $MAXH) { $nh = $MAXH }
      $ny = $script:rLoc.Y + $script:rSize.Height - $nh
    } elseif ($edge -match 's') {
      $nh = $script:rSize.Height + $dy
      if ($nh -lt $MINH) { $nh = $MINH }
      if ($nh -gt $MAXH) { $nh = $MAXH }
    }
    if ($nx -ne $f.Left -or $ny -ne $f.Top -or $nw -ne $f.Width -or $nh -ne $f.Height) {
      $f.SetBounds([int]$nx, [int]$ny, [int]$nw, [int]$nh)
      Update-Region
      $f.Invalidate()
    }
    return
  }

  $m = 10
  $edge = ''
  $nearL = $e.X -le $m; $nearR = $e.X -ge ($f.Width - $m)
  $nearT = $e.Y -le $m; $nearB = $e.Y -ge ($f.Height - $m)
  if ($nearT -and $nearL) { $edge = 'nw' }
  elseif ($nearT -and $nearR) { $edge = 'ne' }
  elseif ($nearB -and $nearL) { $edge = 'sw' }
  elseif ($nearB -and $nearR) { $edge = 'se' }
  elseif ($nearL) { $edge = 'w' }
  elseif ($nearR) { $edge = 'e' }
  elseif ($nearT) { $edge = 'n' }
  elseif ($nearB) { $edge = 's' }

  $L = Get-Layout $f.Width $f.Height
  $idx = -1
  for ($i = 0; $i -lt 2; $i++) {
    $dx = $e.X - $L.XS[$i]; $dy = $e.Y - $L.CY
    if (($dx*$dx + $dy*$dy) -le (($L.R + 3) * ($L.R + 3))) { $idx = $i }
  }
  $dx3 = $e.X - $L.XS[2]; $dy3 = $e.Y - $L.CY
  if (($dx3*$dx3 + $dy3*$dy3) -le (($L.R + 3) * ($L.R + 3))) {
    if ($e.Y -lt $L.CY) { $idx = 2 } else { $idx = 3 }
  }

  switch ($edge) {
    'nw' { $f.Cursor = 'SizeNWSE' }
    'se' { $f.Cursor = 'SizeNWSE' }
    'ne' { $f.Cursor = 'SizeNESW' }
    'sw' { $f.Cursor = 'SizeNESW' }
    'w'  { $f.Cursor = 'SizeWE' }
    'e'  { $f.Cursor = 'SizeWE' }
    'n'  { $f.Cursor = 'SizeNS' }
    's'  { $f.Cursor = 'SizeNS' }
    default { if ($idx -ge 0) { $f.Cursor = 'Hand' } else { $f.Cursor = 'Default' } }
  }

  if ($idx -ne $script:hoverIdx) {
    $script:hoverIdx = $idx
    $f.Invalidate()
  }
})

$f.Add_MouseDown({
  param($s, $e)
  if ($e.Button -eq 'Right') { Show-Settings; return }
  if ($e.Button -ne 'Left') { return }

  $m = 10
  $edge = ''
  $nearL = $e.X -le $m; $nearR = $e.X -ge ($f.Width - $m)
  $nearT = $e.Y -le $m; $nearB = $e.Y -ge ($f.Height - $m)
  if ($nearT -and $nearL) { $edge = 'nw' }
  elseif ($nearT -and $nearR) { $edge = 'ne' }
  elseif ($nearB -and $nearL) { $edge = 'sw' }
  elseif ($nearB -and $nearR) { $edge = 'se' }
  elseif ($nearL) { $edge = 'w' }
  elseif ($nearR) { $edge = 'e' }
  elseif ($nearT) { $edge = 'n' }
  elseif ($nearB) { $edge = 's' }

  if ($edge -ne '') {
    $script:rEdge   = $edge
    $script:rScreen = $f.PointToScreen($e.Location)
    $script:rSize   = $f.Size
    $script:rLoc    = $f.Location
try { if (-not $script:mScreen) { $script:mScreen = New-Object System.Drawing.Point 0,0 } } catch { }
    $script:mode    = 'resize'
    [void][Native]::SetCapture($f.Handle)
    return
  }

  if ($e.X -ge ($f.Width-42) -and $e.Y -le 36) { $f.Close(); return }

  $L = Get-Layout $f.Width $f.Height
  $idx = -1
  for ($i = 0; $i -lt 2; $i++) {
    $dx = $e.X - $L.XS[$i]; $dy = $e.Y - $L.CY
    if (($dx*$dx + $dy*$dy) -le (($L.R + 3) * ($L.R + 3))) { $idx = $i }
  }
  $dx3 = $e.X - $L.XS[2]; $dy3 = $e.Y - $L.CY
  if (($dx3*$dx3 + $dy3*$dy3) -le (($L.R + 3) * ($L.R + 3))) {
    if ($e.Y -lt $L.CY) { $idx = 2 } else { $idx = 3 }
  }

  if ($idx -ge 0) {
    if ($script:busy) { return }
    $script:busy = $true
    $mode = $ORDER[$idx]
    $f.Cursor = 'WaitCursor'
    $r = Switch-Mode $mode
    if ($r -eq 'ok') { $script:activeMode = $mode }
    $script:busy = $false
    $f.Cursor = 'Hand'
    $script:hoverIdx = $idx
    $f.Invalidate()
    return
  }

  # 自己拖动，方便做屏幕边缘吸附
  $script:mode = 'move'
  $script:mScreen = $f.PointToScreen($e.Location)
  $script:mLoc = $f.Location
  [void][Native]::SetCapture($f.Handle)
  return
})

$f.Add_MouseUp({
  param($s, $e)
  if ($script:mode -eq 'move') {
    $script:mode = ''
    [void][Native]::ReleaseCapture()
    Save-PanelCfg $f.Width $f.Height $f.Location.X $f.Location.Y
    return
  }
  if ($script:mode -eq 'resize') {
    $script:mode = ''
    [void][Native]::ReleaseCapture()
    Save-PanelCfg $f.Width $f.Height $f.Location.X $f.Location.Y
    $f.Invalidate()
  }
})

$f.Add_FormClosing({
  param($s, $e)
  Save-PanelCfg $f.Width $f.Height $f.Location.X $f.Location.Y
  if (-not $script:realExit) {
    $e.Cancel = $true
    $f.Hide()
  } else {
    try { $notify.Visible = $false; $notify.Dispose() } catch { }
  }
})
$f.Add_KeyDown({
  param($s, $e)
  $i = -1
  switch ($e.KeyCode.ToString()) {
    'D1' { $i = 0 } 'D2' { $i = 1 } 'D3' { $i = 2 } 'D4' { $i = 3 }
    'Escape' { $f.Close(); return }
  }
  if ($i -lt 0 -or $script:busy) { return }
  $script:busy = $true
  $m = $ORDER[$i]
  $r = Switch-Mode $m
  if ($r -eq 'ok') { $script:activeMode = $m }
  $script:busy = $false
  $script:hoverIdx = $i
  $f.Invalidate()
  $f.Activate()
})

$f.Add_Shown({
  try { [Native]::ToDesktopLayer($f.Handle) } catch { }
  $h = [Native]::Find()
  if ($h -ne 0) {
    $w = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$h)
    if ($w) {
      $c = Get-CurrentMode $w
      if ($c) { $map = @{ "办公模式" = "office"; "均衡模式" = "balanced"; "狂暴模式" = "turbo-perf" }; if ($map.ContainsKey($c)) { $script:activeMode = $map[$c] } }
    }
  }
  $f.Invalidate()
  try {
    if ($ScriptLog) {
      ('time=' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' | glassOk=' + $f.GlassOk + ' | ' + [Native]::LastGlass + ' | os=' + [System.Environment]::OSVersion.VersionString) |
        Out-File -FilePath $ScriptLog -Encoding UTF8 -Append
    }
  } catch { }
})

# ---------------- 托盘图标 ----------------
$script:realExit = $false

function New-TrayIcon {
  # 32x32 图标：深色圆角底 + 三个点（第一个用强调色），和面板视觉一致
  $bmp = New-Object System.Drawing.Bitmap 32, 32
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'
  $g.Clear([System.Drawing.Color]::Transparent)

  $acc = Get-SetColor $SET.ACC 255
  $bgPath = New-RoundPath 32 32 8
  $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(235, 26, 28, 34))), $bgPath)
  $g.DrawPath((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(170, $acc.R, $acc.G, $acc.B)), 1.4), $bgPath)
  $g.FillEllipse((New-Object System.Drawing.SolidBrush $acc), 6, 13, 6, 6)
  $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(215, 255, 255, 255))), 13, 13, 6, 6)
  $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, 255, 255, 255))), 20, 13, 6, 6)
  $g.Dispose()

  $hicon = $bmp.GetHicon()
  $ico = [System.Drawing.Icon]::FromHandle($hicon)
  return @{ Icon = $ico; Bitmap = $bmp; Handle = $hicon }
}

$trayData = New-TrayIcon
$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon = $trayData.Icon
$notify.Text = '机械革命 性能模式'
$notify.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.Items.Add('显示 / 隐藏面板', $null, {
  if ($f.Visible) { $f.Hide() } else { $f.Show(); try { [Native]::ToDesktopLayer($f.Handle) } catch { } }
}) | Out-Null
$menu.Items.Add('设置…', $null, {
  if (-not $f.Visible) { $f.Show() }
  Show-Settings
}) | Out-Null
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$menu.Items.Add('退出', $null, {
  $script:realExit = $true
  try { $notify.Visible = $false } catch { }
  try { [System.Windows.Forms.Application]::Exit() } catch { }
  $f.Close()
}) | Out-Null
$notify.ContextMenuStrip = $menu
$notify.Add_MouseClick({
  param($s, $e)
  if ($e.Button -eq 'Left') {
    if ($f.Visible) { $f.Hide() } else { $f.Show(); try { [Native]::ToDesktopLayer($f.Handle) } catch { } }
  }
})


[void]$f.ShowDialog()

# 退出时清理托盘
try { $notify.Visible = $false; $notify.Dispose() } catch { }

# Opens Agent Reach's own Chrome window and keeps it minimized, so it does not get in the way.
# Reddit, X and the other sites with a login all use this one window.
# Reddit refuses hidden (headless) browsers. This is the normal window, with the login already saved in it.
# Run it before Reddit searches. It does nothing if the window is already open.
#   powershell -ExecutionPolicy Bypass -File reddit-window.ps1
param([switch]$Keep)

$ErrorActionPreference = 'Stop'
$env:AGENT_REACH_LANG = 'en'

# Chrome can still be closing, so its process says little. Agent Reach knows.
function Get-State { agent-reach browser status | Out-String }
# Agent Reach can lose track of its own browser and then refuses to close it. This closes that one, and only that one.
function Close-LostBrowser {
    $own = Get-CimInstance Win32_Process -Filter "Name='chrome.exe'" |
        Where-Object { $_.CommandLine -match '\.agent-reach[\\/]browser[\\/]profile' -and $_.CommandLine -notmatch '--type=' }
    if (-not $own) { return }
    $python = Join-Path (uv tool dir) 'agent-reach\Scripts\python.exe'
    # Asking Chrome to close lets it save the logins first.
    if (Test-Path $python) { & $python -c "from agent_reach.runtime import cdp; cdp.call('Browser.close')" 2>$null | Out-Null }
    $own | ForEach-Object { Wait-Process -Id $_.ProcessId -Timeout 15 -ErrorAction SilentlyContinue }
    $own | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}
function Test-Keeper { $m = $null; $on = [Threading.Mutex]::TryOpenExisting('Local\ReachWindowKeeper', [ref]$m); if ($m) { $m.Dispose() }; $on }

if ($Keep) {
    # The keeper: told by Windows when a window appears, so it does not have to look again and again.
    Add-Type @'
using System; using System.Collections.Generic; using System.Diagnostics; using System.Management; using System.Runtime.InteropServices; using System.Text; using System.Threading;
public static class Keeper {
    delegate void Hook(IntPtr hook, uint ev, IntPtr h, int obj, int child, uint thread, uint time);
    delegate bool Each(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public int x, y; }
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint a, uint b, IntPtr m, Hook f, uint pid, uint tid, uint flags);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr l);
    [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
    [DllImport("user32.dll")] static extern bool PostThreadMessage(uint t, uint m, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr h, int c);
    static readonly Dictionary<uint, bool> known = new Dictionary<uint, bool>();
    static uint loop;

    static bool Ours(uint pid) {
        bool yes;
        if (known.TryGetValue(pid, out yes)) return yes;
        try {
            using (var s = new ManagementObjectSearcher("SELECT CommandLine FROM Win32_Process WHERE ProcessId=" + pid))
                foreach (ManagementObject o in s.Get()) {
                    var c = (o["CommandLine"] as string ?? "").Replace('/', '\\');
                    yes = c.Contains("\\.agent-reach\\browser\\profile");
                }
            if (yes) {
                var p = Process.GetProcessById((int)pid);
                p.EnableRaisingEvents = true;
                p.Exited += (a, b) => PostThreadMessage(loop, 0x12, IntPtr.Zero, IntPtr.Zero);
                if (p.HasExited) PostThreadMessage(loop, 0x12, IntPtr.Zero, IntPtr.Zero);
            }
        } catch { }
        known[pid] = yes;
        return yes;
    }
    static void Look(IntPtr h) {
        if (h == IntPtr.Zero || GetAncestor(h, 2) != h || !IsWindowVisible(h) || IsIconic(h)) return;
        var s = new StringBuilder(64);
        GetClassName(h, s, 64);
        if (s.ToString() != "Chrome_WidgetWin_1") return;
        uint pid;
        GetWindowThreadProcessId(h, out pid);
        // 6 gives the keyboard back to the window before it, 7 leaves the keyboard where it is.
        if (Ours(pid)) ShowWindowAsync(h, GetForegroundWindow() == h ? 6 : 7);
    }
    public static void Run() {
        loop = GetCurrentThreadId();
        Hook f = (k, e, h, obj, child, t, m) => { if (obj == 0 && child == 0) Look(h); };
        SetWinEventHook(0x8002, 0x8002, IntPtr.Zero, f, 0, 0, 0);
        EnumWindows((h, l) => { Look(h); return true; }, IntPtr.Zero);
        // No browser after two minutes: it did not start, so there is nothing to keep.
        var late = new Timer(x => { bool any; lock (known) any = known.ContainsValue(true); if (!any) PostThreadMessage(loop, 0x12, IntPtr.Zero, IntPtr.Zero); }, null, 120000, Timeout.Infinite);
        MSG g;
        while (GetMessage(out g, IntPtr.Zero, 0, 0) > 0) { }
        GC.KeepAlive(f);
        GC.KeepAlive(late);
    }
}
'@ -ReferencedAssemblies System.Management
    $first = $false
    $mutex = New-Object Threading.Mutex($true, 'Local\ReachWindowKeeper', [ref]$first)
    if ($first) { [Keeper]::Run() }
    $mutex.Dispose()
    exit
}

if (-not (Get-Command agent-reach -ErrorAction SilentlyContinue)) { Write-Host 'agent-reach is not installed. Run the setup first.'; exit 1 }

if (-not (Test-Keeper)) {
    Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Keep"
    for ($i = 0; $i -lt 50 -and -not (Test-Keeper); $i++) { Start-Sleep -Milliseconds 200 }
}
$state = Get-State
if ($state -match '"running": true' -and $state -match '"headless": false' -and $state -match '"opencli_connected": true') { Write-Host 'The window is already open.'; exit 0 }

# A hidden one has to be gone first, or its port is still taken.
if ($state -match '"running": true' -and (agent-reach browser stop | Out-String) -notmatch '"result": true') { Close-LostBrowser }
foreach ($try in 1, 2) {
    Start-Sleep -Seconds 3
    $answer = agent-reach login reddit | Out-String
    if ($answer -match '"ok": true') { break }
}
if ($answer -notmatch '"ok": true') { Write-Host $answer; exit 1 }
for ($i = 0; $i -lt 30; $i++) {
    $state = Get-State
    if ($state -match '"headless": false' -and $state -match '"opencli_connected": true') { Write-Host 'The window is open and minimized.'; exit 0 }
    Start-Sleep -Milliseconds 500
}
Write-Host 'The window opened, but OpenCLI is not connected to it. Run: agent-reach browser status'
exit 1

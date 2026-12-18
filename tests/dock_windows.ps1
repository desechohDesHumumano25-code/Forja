#Requires -Version 7.4
param(
    [string]$Godot = 'godot.exe',
    [ValidateSet(100,125)][int]$Scale
)
$ErrorActionPreference = 'Stop'
if (!$IsWindows -or ![Environment]::UserInteractive) { throw 'Se requiere un escritorio Windows interactivo.' }
$exe = (Get-Command $Godot -CommandType Application).Source -replace '_console\.exe$', '.exe'
if (!(Test-Path -LiteralPath $exe)) { throw "Falta el ejecutable gráfico $exe" }

Add-Type -ReferencedAssemblies System.Drawing.Primitives,System.Threading.Thread -TypeDefinition @"
using System;
using System.Drawing;
using System.Runtime.InteropServices;
public static class ForjaDockInput {
    // No console writes, file polling or Godot frames between press and release.
    public static long ShortClick() {
        long start = Environment.TickCount64;
        mouse_event(2,0,0,0,UIntPtr.Zero);
        try { System.Threading.Thread.Sleep(150); }
        finally { mouse_event(4,0,0,0,UIntPtr.Zero); }
        return Environment.TickCount64 - start;
    }
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out Point pt);
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(Point pt);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr w, out int id);
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr w);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags,int x,int y,uint data,UIntPtr extra);
}
"@

$root = Split-Path $PSScriptRoot
$tmp = [IO.Directory]::CreateTempSubdirectory('ForjaDock-').FullName
$stdout = Join-Path $tmp 'stdout.txt'
$stderr = Join-Path $tmp 'stderr.txt'
$proc = $null
$down = $false
$previous = [ForjaDockInput]::SetThreadDpiAwarenessContext(-4)
$cursor = [Drawing.Point]::Empty
$restore = $false
try {
    foreach ($dir in 'editor','Temas','Idiomas','examples','art') {
        Copy-Item -LiteralPath (Join-Path $root $dir) -Destination $tmp -Recurse -Exclude '.godot'
    }
    Copy-Item -LiteralPath "$PSScriptRoot\dock_windows.gd" -Destination $tmp
    $profileDir = (New-Item -ItemType Directory -Path "$tmp\profile").FullName
    $launch = @{
        FilePath = $exe
        WorkingDirectory = $tmp
        Environment = @{ APPDATA=$profileDir; LOCALAPPDATA=$profileDir; FORJA_DRAW_TEST='1' }
        PassThru = $true
    }
    $proc = Start-Process @launch -ArgumentList '--headless --path editor --import' -WindowStyle Hidden -RedirectStandardError "$tmp\import.txt"
    if (!$proc.WaitForExit(90000) -or $proc.ExitCode -ne 0) {
        Get-Content "$tmp\import.txt"
        throw 'Falló la importación del proyecto.'
    }

    Write-Host 'Forja usará el mouse durante unos 30 segundos. Escape cancela la prueba.'
    $restore = [ForjaDockInput]::GetCursorPos([ref]$cursor)
    $proc = Start-Process @launch -ArgumentList '--path editor --rendering-method gl_compatibility -s ../dock_windows.gd' -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $n = 0
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!$proc.HasExited) {
        if ($timer.Elapsed.TotalSeconds -gt 75) { throw 'Tiempo agotado.' }
        if ([ForjaDockInput]::GetAsyncKeyState(27) -lt 0) { throw 'Prueba cancelada.' }
        Start-Sleep -Milliseconds 15
        $commands = @(Get-Content $stdout | Where-Object { $_ -match '^MOUSE ' })
        if ($n -ge $commands.Count) { continue }
        $line = $commands[$n++]
        if ($line -notmatch '^MOUSE (down|up|move|click|short) (-?\d+) (-?\d+)$') { throw $line }
        $action = $Matches[1]
        $pt = [Drawing.Point]::new([int]$Matches[2], [int]$Matches[3])
        if (![ForjaDockInput]::SetCursorPos($pt.X,$pt.Y)) { throw "Cursor fuera de alcance $pt" }
        if ($action -in 'down','click','short') {
            $actual = [Drawing.Point]::Empty
            if (![ForjaDockInput]::GetCursorPos([ref]$actual) -or $actual -ne $pt) { throw "Cursor desplazado $pt" }
            $window = [ForjaDockInput]::WindowFromPoint($actual)
            $owner = 0
            [void][ForjaDockInput]::GetWindowThreadProcessId($window,[ref]$owner)
            if ($owner -ne $proc.Id) { throw "Otra ventana cubre $pt (PID $owner, esperado $($proc.Id))" }
            $dpi = [ForjaDockInput]::GetDpiForWindow($window)
            if (!$dpi -or ($Scale -and $dpi -ne 96*$Scale/100)) { throw "Escala inesperada ($dpi DPI)" }
            if ($down -or [ForjaDockInput]::GetAsyncKeyState(1) -lt 0) { throw 'Botón izquierdo ocupado.' }
            if ($action -eq 'short') {
                $ms = [ForjaDockInput]::ShortClick()
                Write-Host "$line dpi=$dpi sent_ms=$ms"
                if ($ms -ge 650) { throw "Clic de prueba fuera de plazo ($ms ms)." }
                continue
            }
            $down = $true
            [ForjaDockInput]::mouse_event(2,0,0,0,0)
            Write-Host "$line dpi=$dpi"
        }
        # Windows blocks the title-bar event loop until the X is released.
        if ($action -eq 'click') { Start-Sleep -Milliseconds 70 }
        if ($action -in 'up','click') {
            if (!$down) { throw 'Suelta inesperada.' }
            [ForjaDockInput]::mouse_event(4,0,0,0,0)
            $down = $false
        }
    }
    $proc.WaitForExit()
    if ($proc.ExitCode -ne 0 -or !(Select-String -Path $stdout -Pattern '^DOCK_WINDOWS PASS ' -Quiet) -or
        (Select-String -Path $stderr -Pattern 'SCRIPT ERROR|DOCK_FAIL' -Quiet)) {
        throw "Falló la regresión de paneles (código $($proc.ExitCode))."
    }
} finally {
    if ($down) { [ForjaDockInput]::mouse_event(4,0,0,0,0) }
    if ($restore) { [void][ForjaDockInput]::SetCursorPos($cursor.X,$cursor.Y) }
    if ($previous) { [void][ForjaDockInput]::SetThreadDpiAwarenessContext($previous) }
    if ($proc -and !$proc.HasExited) { $proc.Kill(); $proc.WaitForExit() }
    foreach ($log in $stdout,$stderr) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log }
    }
    $actualPath = (Resolve-Path -LiteralPath $tmp).Path
    if ((Split-Path $actualPath) -eq [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetTempPath()) -and
        (Split-Path $actualPath -Leaf) -like 'ForjaDock-*' -and $actualPath -eq $tmp) {
        Remove-Item -LiteralPath $actualPath -Recurse -Force
    }
}



$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$setup = (Resolve-Path 'output/Luma-Island-Setup-1.8.1-x64.exe').Path
$app = Join-Path $env:LOCALAPPDATA 'Programs\Luma Island'
$exe = Join-Path $app 'Luma Island.exe'
$settingsDir = Join-Path $env:APPDATA 'Luma Island'
$settings = Join-Path $settingsDir 'settings.json'
$desktopShortcut = Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'Luma Island.lnk'
$startShortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Luma Island.lnk'
$record = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{4F636D6D-0D2C-47D9-86FC-3C2914CCB8AB}_is1'
if ((Test-Path $app) -or (Test-Path $settingsDir) -or (Test-Path $desktopShortcut) -or (Test-Path $startShortcut)) { throw 'This smoke test requires a fresh Windows user.' }
New-Item $settingsDir -ItemType Directory | Out-Null
Set-Content $settings '{"updateCheckOnLaunch":false, "startAtLogin":false}' -Encoding utf8NoBOM
$settingsHash = (Get-FileHash $settings).Hash
function Invoke-Setup($program) {
    $process = Start-Process -FilePath $program -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru -Wait
    if ($process.ExitCode -ne 0) { throw "$program exited with $($process.ExitCode)" }
}
function Test-Shortcut($file) {
    if (!(Test-Path $file)) { throw "Missing shortcut: $file" }
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($file)
    if (($shortcut.TargetPath -ne $exe) -or ($shortcut.WorkingDirectory -ne $app)) { throw "Incorrect shortcut target: $file" }
}
Invoke-Setup $setup
Test-Shortcut $desktopShortcut
Test-Shortcut $startShortcut
if ((Get-ItemProperty $record).DisplayVersion -ne '1.8.1') { throw 'Missing installed app registration' }
$payload = (Resolve-Path 'payload').Path
$files = @(Get-ChildItem $payload -Recurse -File)
foreach ($file in $files) {
    $installed = Join-Path $app ([IO.Path]::GetRelativePath($payload, $file.FullName))
    if ((Get-FileHash $file.FullName).Hash -ne (Get-FileHash $installed).Hash) { throw "Installed bytes differ: $file" }
}
Write-Host "Verified the desktop and Start shortcuts, HKCU registration, and all $($files.Count) release files."
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class IslandWindows {
    private delegate bool Visit(IntPtr hwnd, IntPtr param);
    [DllImport("user32.dll")] private static extern bool EnumWindows(Visit callback, IntPtr param);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetClassName(IntPtr hwnd, StringBuilder name, int capacity);
    public static bool IsVisible(int process) {
        bool found = false;
        EnumWindows((hwnd, unused) => {
            uint pid; GetWindowThreadProcessId(hwnd, out pid);
            if (pid != process || !IsWindowVisible(hwnd)) return true;
            var name = new StringBuilder(256); GetClassName(hwnd, name, name.Capacity);
            if (name.ToString() == "Chrome_WidgetWin_1") { found = true; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }
}
'@
Start-Process -FilePath $desktopShortcut
try {
    $deadline = (Get-Date).AddSeconds(50)
    do {
        Start-Sleep -Milliseconds 500
        $visible = @(Get-Process -Name 'Luma Island' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe -and [IslandWindows]::IsVisible($_.Id) })
    } until ($visible.Count -or (Get-Date) -ge $deadline)
    if (!$visible.Count) { throw 'The desktop shortcut did not create a visible island window.' }
    Write-Host "The desktop shortcut opened the island window (PID $($visible[0].Id))."
} finally {
    if ($visible.Count) { & taskkill.exe /PID $visible[0].Id /T /F | Out-Host }
    Get-Process -Name 'Luma Island','Island.Native' -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$app\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
}
Invoke-Setup $setup
Test-Shortcut $desktopShortcut
if ($settingsHash -ne (Get-FileHash $settings).Hash) { throw 'Settings changed on reinstall' }
$uninstaller = (Get-ChildItem -LiteralPath $app -Filter 'unins*.exe' -File | Select-Object -First 1).FullName
Invoke-Setup $uninstaller
foreach ($path in @($desktopShortcut,$startShortcut,$exe,$record)) { if (Test-Path $path) { throw "Uninstall left $path" } }
if ($settingsHash -ne (Get-FileHash $settings).Hash) { throw 'Settings changed on uninstall' }
Write-Host 'Reinstall and uninstall passed. Existing settings survived both.'

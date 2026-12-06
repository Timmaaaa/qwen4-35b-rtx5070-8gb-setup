# Forces common Windows browsers onto Power Saving (Intel iGPU) via Windows Graphics Preferences
# Prevents browser hardware compositing / video decode from stealing 300-700 MiB of RTX 5070 VRAM.

$RegPath = "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences"
if (-not (Test-Path $RegPath)) {
    New-Item -Path $RegPath -Force | Out-Null
}

$BrowserCandidates = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
    "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe",
    "$env:ProgramFiles\Mozilla Firefox\firefox.exe"
)

$Updated = 0
foreach ($Exe in$BrowserCandidates) {
    if (Test-Path $Exe) {
        # GpuPreference=1 -> Power Saving (iGPU); GpuPreference=2 -> High Performance (dGPU)
        Set-ItemProperty -Path $RegPath -Name$Exe -Value "GpuPreference=1;" -Type String
        Write-Host "[Pinned to iGPU] $Exe" -ForegroundColor Green
        $Updated++
    }
}

if ($Updated -eq 0) {
    Write-Host "No standard browser executables found. Add custom paths manually in Windows Settings -> System -> Display -> Graphics." -ForegroundColor Yellow
} else {
    Write-Host "`nDone ($Updated browser(s) pinned to iGPU). Restart open browsers for changes to take effect." -ForegroundColor Cyan
}
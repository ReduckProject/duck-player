param(
    [switch]$SkipBuild,
    [switch]$SkipDeploy,
    [string]$MpvPath,
    [string]$LibMpvPath,
    [int]$StartupSeconds = 3
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$DeployDir = Join-Path $ProjectRoot "dist\duck-player"
$ExePath = Join-Path $DeployDir "duck-player.exe"

if (-not $SkipDeploy) {
    $deployArgs = @()
    if ($SkipBuild) {
        $deployArgs += "-SkipBuild"
    }
    if ($MpvPath) {
        $deployArgs += @("-MpvPath", $MpvPath)
    }
    if ($LibMpvPath) {
        $deployArgs += @("-LibMpvPath", $LibMpvPath)
    }

    & (Join-Path $PSScriptRoot "deploy.ps1") @deployArgs
}

if (-not (Test-Path $ExePath)) {
    throw "Portable executable not found: $ExePath"
}

$process = $null
try {
    $process = Start-Process `
        -FilePath $ExePath `
        -WorkingDirectory $DeployDir `
        -PassThru

    Start-Sleep -Seconds $StartupSeconds

    if ($process.HasExited) {
        throw "Portable app exited during smoke test with code $($process.ExitCode)."
    }

    $closed = $process.CloseMainWindow()
    if ($closed) {
        $process.WaitForExit(10000) | Out-Null
    }

    if (-not $closed -or -not $process.HasExited) {
        throw "Portable app did not close cleanly after smoke test."
    }

    Write-Host "Portable smoke test passed: $ExePath"
} finally {
    if ($process -and -not $process.HasExited) {
        $process.Kill()
        $process.WaitForExit()
    }
}

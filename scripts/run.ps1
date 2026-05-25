param(
    [switch]$SkipBuild,
    [switch]$NoWait
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$QtPrefix = "C:\Qt\6.11.1\mingw_64"
$MingwBin = "C:\Qt\Tools\mingw1310_64\bin"
$NinjaBin = "C:\Qt\Tools\Ninja"
$ExePath = Join-Path $ProjectRoot "build-mingw\duck-player.exe"

$env:Path = "$MingwBin;$NinjaBin;$QtPrefix\bin;$env:Path"

if (-not $SkipBuild) {
    & (Join-Path $PSScriptRoot "build.ps1")
}

if (-not (Test-Path $ExePath)) {
    throw "Executable not found: $ExePath"
}

$process = Start-Process -FilePath $ExePath -WorkingDirectory $ProjectRoot -PassThru

if (-not $NoWait) {
    $process.WaitForExit()
    exit $process.ExitCode
}

param(
    [switch]$SkipBuild,
    [switch]$SkipMpv,
    [string]$MpvPath,
    [string]$LibMpvPath
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$QtPrefix = "C:\Qt\6.11.1\mingw_64"
$MingwBin = "C:\Qt\Tools\mingw1310_64\bin"
$NinjaBin = "C:\Qt\Tools\Ninja"
$BuildDir = Join-Path $ProjectRoot "build-mingw"
$ExePath = Join-Path $BuildDir "duck-player.exe"
$DeployDir = Join-Path $ProjectRoot "dist\duck-player"
$DeployExe = Join-Path $DeployDir "duck-player.exe"
$WinDeployQt = Join-Path $QtPrefix "bin\windeployqt.exe"

$ProjectRootFull = [System.IO.Path]::GetFullPath($ProjectRoot)
$DeployDirFull = [System.IO.Path]::GetFullPath($DeployDir)

if (-not $DeployDirFull.StartsWith("$ProjectRootFull\", [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to deploy outside project root: $DeployDirFull"
}

if (-not (Test-Path $WinDeployQt)) {
    throw "windeployqt not found: $WinDeployQt"
}

$env:Path = "$MingwBin;$NinjaBin;$QtPrefix\bin;$env:Path"

if (-not $SkipBuild) {
    & (Join-Path $PSScriptRoot "build.ps1")
}

if (-not (Test-Path $ExePath)) {
    throw "Executable not found: $ExePath"
}

if (Test-Path $DeployDir) {
    Remove-Item -LiteralPath $DeployDir -Recurse -Force
}

New-Item -ItemType Directory -Path $DeployDir | Out-Null
Copy-Item -LiteralPath $ExePath -Destination $DeployExe

$NoticeFile = Join-Path $ProjectRoot "THIRD_PARTY_NOTICES.md"
if (Test-Path $NoticeFile) {
    Copy-Item -LiteralPath $NoticeFile -Destination $DeployDir
}

$LicenseFile = Join-Path $ProjectRoot "LICENSE.md"
if (Test-Path $LicenseFile) {
    Copy-Item -LiteralPath $LicenseFile -Destination $DeployDir
}

$previousErrorActionPreference = $ErrorActionPreference
$ErrorActionPreference = "Continue"
try {
    & $WinDeployQt `
        --qmldir (Join-Path $ProjectRoot "qml") `
        --compiler-runtime `
        $DeployExe
    $winDeployQtExitCode = $LASTEXITCODE
} finally {
    $ErrorActionPreference = $previousErrorActionPreference
}

if ($winDeployQtExitCode -ne 0) {
    throw "windeployqt failed with exit code $winDeployQtExitCode."
}

if (-not $SkipMpv) {
    & (Join-Path $PSScriptRoot "package-mpv.ps1") `
        -DestinationDir "dist\duck-player\mpv" `
        -MpvPath $MpvPath `
        -LibMpvPath $LibMpvPath
}

Write-Host "Deployed: $DeployExe"

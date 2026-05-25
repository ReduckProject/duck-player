param(
    [string]$AppDir = "dist\duck-player",
    [switch]$Strict,
    [switch]$Json
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$LicenseFile = Join-Path $ProjectRoot "LICENSE.md"
$NoticeFile = Join-Path $ProjectRoot "THIRD_PARTY_NOTICES.md"
$AppDirPath = if ([System.IO.Path]::IsPathRooted($AppDir)) {
    $AppDir
} else {
    Join-Path $ProjectRoot $AppDir
}
$AppDirFull = [System.IO.Path]::GetFullPath($AppDirPath)
$PackagedLicense = Join-Path $AppDirFull "LICENSE.md"
$PackagedNotice = Join-Path $AppDirFull "THIRD_PARTY_NOTICES.md"

function Find-LicenseFiles {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        return @()
    }

    $patterns = @(
        "COPYING*",
        "LICENSE*",
        "LGPL*",
        "GPL*",
        "Copyright*",
        "NOTICE*",
        "THIRD_PARTY*",
        "README*"
    )

    $matches = @()
    foreach ($pattern in $patterns) {
        $matches += Get-ChildItem -LiteralPath $Path -Filter $pattern -File -ErrorAction SilentlyContinue
    }

    return $matches | Sort-Object FullName -Unique
}

$appExists = Test-Path -LiteralPath $AppDirFull -PathType Container
$qtDlls = if ($appExists) {
    @(Get-ChildItem -LiteralPath $AppDirFull -Filter "Qt6*.dll" -File -ErrorAction SilentlyContinue)
} else {
    @()
}

$runtimeDirs = @()
if ($appExists) {
    $runtimeDirs += $AppDirFull
    $runtimeDirs += Join-Path $AppDirFull "mpv"
}

$mpvFiles = @()
foreach ($runtimeDir in $runtimeDirs) {
    if (Test-Path -LiteralPath $runtimeDir -PathType Container) {
        $mpvFiles += Get-ChildItem -LiteralPath $runtimeDir -File -ErrorAction SilentlyContinue |
            Where-Object {
                $_.Name -eq "mpv.exe" `
                    -or $_.Name -eq "mpv-2.dll" `
                    -or $_.Name -eq "libmpv-2.dll" `
                    -or $_.Name -like "avcodec*.dll" `
                    -or $_.Name -like "avformat*.dll" `
                    -or $_.Name -like "avutil*.dll"
            }
    }
}
$mpvFiles = @($mpvFiles | Sort-Object FullName -Unique)

$runtimeLicenseFiles = @()
foreach ($runtimeDir in $runtimeDirs) {
    $runtimeLicenseFiles += Find-LicenseFiles -Path $runtimeDir
}
$runtimeLicenseFiles = @($runtimeLicenseFiles | Sort-Object FullName -Unique)

$issues = @()
if (-not (Test-Path -LiteralPath $LicenseFile -PathType Leaf)) {
    $issues += "Missing repository LICENSE.md."
}
if (-not (Test-Path -LiteralPath $NoticeFile -PathType Leaf)) {
    $issues += "Missing repository THIRD_PARTY_NOTICES.md."
}
if ($appExists -and -not (Test-Path -LiteralPath $PackagedLicense -PathType Leaf)) {
    $issues += "Portable output is missing LICENSE.md."
}
if ($appExists -and -not (Test-Path -LiteralPath $PackagedNotice -PathType Leaf)) {
    $issues += "Portable output is missing THIRD_PARTY_NOTICES.md."
}
if ($mpvFiles.Count -gt 0 -and $runtimeLicenseFiles.Count -eq 0) {
    $issues += "mpv/FFmpeg runtime files are present, but no license-like files were found beside the runtime."
}

$result = [ordered]@{
    appDir = $AppDirFull
    repositoryLicense = (Test-Path -LiteralPath $LicenseFile -PathType Leaf)
    repositoryNotice = (Test-Path -LiteralPath $NoticeFile -PathType Leaf)
    packagedLicense = (Test-Path -LiteralPath $PackagedLicense -PathType Leaf)
    packagedNotice = (Test-Path -LiteralPath $PackagedNotice -PathType Leaf)
    qtDllCount = $qtDlls.Count
    mpvRuntimeFiles = @($mpvFiles | ForEach-Object { $_.FullName })
    runtimeLicenseFiles = @($runtimeLicenseFiles | ForEach-Object { $_.FullName })
    issues = $issues
}

if ($Json) {
    $result | ConvertTo-Json -Depth 3
} else {
    Write-Host "App dir: $($result.appDir)"
    Write-Host "Repository license: $($result.repositoryLicense)"
    Write-Host "Repository notice: $($result.repositoryNotice)"
    Write-Host "Packaged license: $($result.packagedLicense)"
    Write-Host "Packaged notice: $($result.packagedNotice)"
    Write-Host "Qt DLL count: $($result.qtDllCount)"
    Write-Host "mpv runtime files: $($result.mpvRuntimeFiles.Count)"
    Write-Host "runtime license files: $($result.runtimeLicenseFiles.Count)"
    foreach ($issue in $issues) {
        Write-Warning $issue
    }
}

if ($Strict -and $issues.Count -gt 0) {
    throw "License packaging check failed."
}

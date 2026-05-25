param(
    [string[]]$ArtifactPath,
    [string]$OutputPath
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$DefaultOutputPath = Join-Path $ProjectRoot "dist\checksums\SHA256SUMS.txt"

function Get-ProjectVersion {
    $cmakeLists = Join-Path $ProjectRoot "CMakeLists.txt"
    $content = Get-Content -LiteralPath $cmakeLists -Raw
    $match = [regex]::Match($content, "project\s*\(\s*DuckPlayer[\s\S]*?\bVERSION\s+([0-9]+(?:\.[0-9]+){1,3})", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) {
        throw "Could not determine Duck Player version from CMakeLists.txt."
    }

    return $match.Groups[1].Value
}

function Get-RelativeProjectPath {
    param([string]$Path)

    $root = [System.IO.Path]::GetFullPath($ProjectRoot)
    if (-not $root.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $root = "$root$([System.IO.Path]::DirectorySeparatorChar)"
    }

    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $rootUri = [System.Uri]::new($root)
    $fileUri = [System.Uri]::new($fullPath)
    if (-not $rootUri.IsBaseOf($fileUri)) {
        return $fullPath
    }

    return [System.Uri]::UnescapeDataString($rootUri.MakeRelativeUri($fileUri).ToString()).Replace("/", "\")
}

function Resolve-ArtifactFile {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $null
    }

    if ([System.IO.Path]::IsPathRooted($Path)) {
        $resolved = [System.IO.Path]::GetFullPath($Path)
    } else {
        $resolved = [System.IO.Path]::GetFullPath((Join-Path $ProjectRoot $Path))
    }

    if (-not (Test-Path -LiteralPath $resolved -PathType Leaf)) {
        throw "Release artifact not found: $Path"
    }

    return $resolved
}

function Get-DefaultArtifactFiles {
    $version = Get-ProjectVersion
    $candidates = @(
        (Join-Path $ProjectRoot "dist\release\DuckPlayer-$version-portable.zip"),
        (Join-Path $ProjectRoot "dist\duck-player\duck-player.exe"),
        (Join-Path $ProjectRoot "dist\installer\DuckPlayer-$version-Setup.exe")
    )

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            [System.IO.Path]::GetFullPath($candidate)
        }
    }
}

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $OutputPath = $DefaultOutputPath
}

$artifactFiles = @()
if ($ArtifactPath.Count -gt 0) {
    foreach ($path in $ArtifactPath) {
        $resolved = Resolve-ArtifactFile -Path $path
        if ($resolved) {
            $artifactFiles += $resolved
        }
    }
} else {
    $artifactFiles = @(Get-DefaultArtifactFiles)
}

$artifactFiles = @($artifactFiles | Sort-Object -Unique)
if ($artifactFiles.Count -eq 0) {
    throw "No release artifacts found. Build the portable output or pass -ArtifactPath."
}

if ([System.IO.Path]::IsPathRooted($OutputPath)) {
    $outputFullPath = [System.IO.Path]::GetFullPath($OutputPath)
} else {
    $outputFullPath = [System.IO.Path]::GetFullPath((Join-Path $ProjectRoot $OutputPath))
}

$outputDir = Split-Path -Parent $outputFullPath
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

$lines = @(
    "# Duck Player SHA256 checksums",
    "# Version: $(Get-ProjectVersion)",
    "# Generated: $((Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ"))",
    ""
)

foreach ($artifact in $artifactFiles) {
    $hash = Get-FileHash -LiteralPath $artifact -Algorithm SHA256
    $relativePath = (Get-RelativeProjectPath -Path $artifact).Replace("\", "/")
    $lines += "$($hash.Hash.ToLowerInvariant())  $relativePath"
}

[System.IO.File]::WriteAllLines($outputFullPath, $lines, [System.Text.UTF8Encoding]::new($false))

Write-Host "Wrote SHA256 checksums: $outputFullPath"
foreach ($artifact in $artifactFiles) {
    Write-Host " - $((Get-RelativeProjectPath -Path $artifact).Replace("\", "/"))"
}

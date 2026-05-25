[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet("Major", "Minor", "Patch")]
    [string]$Bump,
    [string]$Version
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$CMakeLists = Join-Path $ProjectRoot "CMakeLists.txt"
$ReleaseVersionPattern = "^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$"

function Assert-ReleaseVersion {
    param(
        [string]$Candidate,
        [string]$Name
    )

    if (-not [regex]::IsMatch($Candidate, $ReleaseVersionPattern)) {
        throw "$Name must use major.minor.patch numeric release format with no leading zeroes: $Candidate"
    }
}

function Get-CMakeProjectVersion {
    param([string]$Content)

    $pattern = "project\s*\(\s*DuckPlayer\b[\s\S]*?\bVERSION\s+([0-9]+(?:\.[0-9]+){1,3})"
    $match = [regex]::Match($Content, $pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) {
        throw "Could not determine Duck Player version from CMakeLists.txt."
    }

    return [PSCustomObject]@{
        Version = $match.Groups[1].Value
        Index = $match.Groups[1].Index
        Length = $match.Groups[1].Length
    }
}

function Get-BumpedVersion {
    param(
        [string]$CurrentVersion,
        [string]$BumpKind
    )

    Assert-ReleaseVersion -Candidate $CurrentVersion -Name "Current project version"

    $match = [regex]::Match($CurrentVersion, $ReleaseVersionPattern)
    $major = [int]$match.Groups[1].Value
    $minor = [int]$match.Groups[2].Value
    $patch = [int]$match.Groups[3].Value

    switch ($BumpKind) {
        "Major" {
            $major += 1
            $minor = 0
            $patch = 0
        }
        "Minor" {
            $minor += 1
            $patch = 0
        }
        "Patch" {
            $patch += 1
        }
        default {
            throw "Unsupported bump kind: $BumpKind"
        }
    }

    return "$major.$minor.$patch"
}

$hasBump = -not [string]::IsNullOrWhiteSpace($Bump)
$hasVersion = -not [string]::IsNullOrWhiteSpace($Version)
if ($hasBump -eq $hasVersion) {
    throw "Pass exactly one of -Bump Major|Minor|Patch or -Version x.y.z."
}

if (-not (Test-Path -LiteralPath $CMakeLists -PathType Leaf)) {
    throw "CMakeLists.txt not found: $CMakeLists"
}

$content = Get-Content -LiteralPath $CMakeLists -Raw
$versionInfo = Get-CMakeProjectVersion -Content $content
$currentVersion = $versionInfo.Version

if ($hasVersion) {
    Assert-ReleaseVersion -Candidate $Version -Name "Version"
    $targetVersion = $Version
} else {
    $targetVersion = Get-BumpedVersion -CurrentVersion $currentVersion -BumpKind $Bump
}

if ($targetVersion -eq $currentVersion) {
    Write-Host "Duck Player version already $targetVersion."
    return
}

$updated = $content.Remove($versionInfo.Index, $versionInfo.Length).Insert($versionInfo.Index, $targetVersion)
$changed = $false
if ($PSCmdlet.ShouldProcess($CMakeLists, "Update Duck Player version from $currentVersion to $targetVersion")) {
    [System.IO.File]::WriteAllText($CMakeLists, $updated, [System.Text.UTF8Encoding]::new($false))
    $changed = $true
}

if ($changed) {
    Write-Host "Duck Player version: $currentVersion -> $targetVersion"
} else {
    Write-Host "Duck Player version would change: $currentVersion -> $targetVersion"
}

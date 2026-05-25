param(
    [switch]$SkipBuild,
    [switch]$SkipDeploy,
    [string]$Extension = ".duckplayersmoke",
    [int]$StartupSeconds = 4
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$DeployDir = Join-Path $ProjectRoot "dist\duck-player"
$ExePath = Join-Path $DeployDir "duck-player.exe"
$SmokeDir = Join-Path $ProjectRoot "build-mingw\smoke"
$ProgId = "DuckPlayer.Media"

function Normalize-Extension {
    param([string]$Value)

    $normalized = $Value.Trim().ToLowerInvariant()
    if ($normalized.Length -eq 0) {
        throw "Smoke extension cannot be empty."
    }
    if (-not $normalized.StartsWith(".")) {
        $normalized = ".$normalized"
    }

    return $normalized
}

function Write-Ascii {
    param(
        [System.IO.BinaryWriter]$Writer,
        [string]$Text
    )

    $Writer.Write([System.Text.Encoding]::ASCII.GetBytes($Text))
}

function New-SmokeWav {
    param([string]$Path)

    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null

    $sampleRate = 44100
    $durationSeconds = 2
    $channels = 1
    $bitsPerSample = 16
    $bytesPerSample = [int]($bitsPerSample / 8)
    $sampleCount = $sampleRate * $durationSeconds
    $dataLength = $sampleCount * $channels * $bytesPerSample
    $byteRate = $sampleRate * $channels * $bytesPerSample
    $blockAlign = $channels * $bytesPerSample

    $writer = [System.IO.BinaryWriter]::new([System.IO.File]::Create($Path))
    try {
        Write-Ascii -Writer $writer -Text "RIFF"
        $writer.Write([int](36 + $dataLength))
        Write-Ascii -Writer $writer -Text "WAVE"
        Write-Ascii -Writer $writer -Text "fmt "
        $writer.Write([int]16)
        $writer.Write([int16]1)
        $writer.Write([int16]$channels)
        $writer.Write([int]$sampleRate)
        $writer.Write([int]$byteRate)
        $writer.Write([int16]$blockAlign)
        $writer.Write([int16]$bitsPerSample)
        Write-Ascii -Writer $writer -Text "data"
        $writer.Write([int]$dataLength)

        for ($i = 0; $i -lt $sampleCount; ++$i) {
            $sample = [Math]::Sin(2.0 * [Math]::PI * 440.0 * $i / $sampleRate)
            $writer.Write([int16]($sample * 6000))
        }
    } finally {
        $writer.Dispose()
    }
}

function Get-NewDuckPlayerProcess {
    param(
        [int[]]$ExistingIds,
        [datetime]$StartedAfter
    )

    $existingIdSet = @{}
    foreach ($id in $ExistingIds) {
        $existingIdSet[$id] = $true
    }

    Get-Process -Name "duck-player" -ErrorAction SilentlyContinue |
        Where-Object {
            -not $existingIdSet.ContainsKey($_.Id) -and $_.StartTime -ge $StartedAfter
        } |
        Sort-Object StartTime -Descending |
        Select-Object -First 1
}

function Assert-AssociationRegistered {
    param(
        [string]$Extension,
        [string]$ExpectedAppPath
    )

    $extensionPath = "HKCU:\Software\Classes\$Extension"
    $progIdPath = "HKCU:\Software\Classes\$ProgId"
    $commandPath = Join-Path $progIdPath "shell\open\command"
    $openWithProgIdsPath = Join-Path $extensionPath "OpenWithProgids"

    if (-not (Test-Path -LiteralPath $extensionPath)) {
        throw "Missing extension registration: $extensionPath"
    }
    if (-not (Test-Path -LiteralPath $progIdPath)) {
        throw "Missing ProgID registration: $progIdPath"
    }
    if (-not (Test-Path -LiteralPath $openWithProgIdsPath)) {
        throw "Missing OpenWithProgids registration: $openWithProgIdsPath"
    }

    $extensionKey = Get-Item -LiteralPath $extensionPath
    if ($extensionKey.GetValue("") -ne $ProgId) {
        throw "Extension default is not $ProgId for $Extension."
    }

    $openWithKey = Get-Item -LiteralPath $openWithProgIdsPath
    if ($openWithKey.GetValueNames() -notcontains $ProgId) {
        throw "OpenWithProgids does not include $ProgId for $Extension."
    }

    $commandKey = Get-Item -LiteralPath $commandPath
    $expectedCommand = "`"$ExpectedAppPath`" `"%1`""
    if ($commandKey.GetValue("") -ne $expectedCommand) {
        throw "Open command mismatch. Expected: $expectedCommand"
    }
}

if (-not $SkipDeploy) {
    $deployArgs = @()
    if ($SkipBuild) {
        $deployArgs += "-SkipBuild"
    }

    & (Join-Path $PSScriptRoot "deploy.ps1") @deployArgs
}

if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
    throw "Portable executable not found: $ExePath"
}

$Extension = Normalize-Extension -Value $Extension
if ($Extension -in @(".mp4", ".mkv", ".mov", ".avi", ".webm", ".mp3", ".flac", ".wav", ".aac", ".ogg")) {
    throw "Use a temporary smoke-only extension, not a real media extension: $Extension"
}

$SmokeMediaPath = Join-Path $SmokeDir "duck-player-association$Extension"
$existingDuckPlayerIds = @(Get-Process -Name "duck-player" -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$process = $null

try {
    New-SmokeWav -Path $SmokeMediaPath
    & (Join-Path $PSScriptRoot "register-file-associations.ps1") `
        -AppPath $ExePath `
        -Extensions $Extension `
        -MakeDefault

    Assert-AssociationRegistered -Extension $Extension -ExpectedAppPath ([System.IO.Path]::GetFullPath($ExePath))

    $launchStartedAt = Get-Date
    Start-Process -FilePath $SmokeMediaPath
    Start-Sleep -Seconds $StartupSeconds

    $process = Get-NewDuckPlayerProcess -ExistingIds $existingDuckPlayerIds -StartedAfter $launchStartedAt
    if (-not $process) {
        throw "Shell launch did not start duck-player for $SmokeMediaPath."
    }
    if ($process.HasExited) {
        throw "duck-player exited early after shell launch with code $($process.ExitCode)."
    }

    $closed = $process.CloseMainWindow()
    if ($closed) {
        $process.WaitForExit(10000) | Out-Null
    }
    if (-not $closed -or -not $process.HasExited) {
        Write-Warning "duck-player stayed alive after close request; it will be cleaned up."
    }

    Write-Host "File association smoke test passed for $Extension using: $SmokeMediaPath"
} finally {
    if ($process -and -not $process.HasExited) {
        $process.Kill()
        $process.WaitForExit()
    }

    & (Join-Path $PSScriptRoot "unregister-file-associations.ps1") `
        -Extensions $Extension `
        -RemoveDefaults

    $extensionPath = "HKCU:\Software\Classes\$Extension"
    if (Test-Path -LiteralPath $extensionPath) {
        Remove-Item -LiteralPath $extensionPath -Recurse -Force
    }
}

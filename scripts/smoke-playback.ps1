param(
    [switch]$SkipBuild,
    [switch]$SkipDeploy,
    [string]$MediaPath,
    [int]$StartupSeconds = 4
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$DeployDir = Join-Path $ProjectRoot "dist\duck-player"
$ExePath = Join-Path $DeployDir "duck-player.exe"
$SmokeDir = Join-Path $ProjectRoot "build-mingw\smoke"
$SamplePath = Join-Path $SmokeDir "duck-player-smoke.wav"
$MediaExtensions = @(".mp4", ".mkv", ".mov", ".avi", ".webm", ".mp3", ".flac", ".wav", ".aac", ".ogg")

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

function Resolve-SmokeMedia {
    param([string]$Path)

    if (-not $Path) {
        New-SmokeWav -Path $SamplePath
        return $SamplePath
    }

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        return (Get-Item -LiteralPath $Path).FullName
    }

    if (Test-Path -LiteralPath $Path -PathType Container) {
        $mediaFile = Get-ChildItem -LiteralPath $Path -File -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $MediaExtensions -contains $_.Extension.ToLowerInvariant() } |
            Sort-Object Length -Descending |
            Select-Object -First 1

        if ($mediaFile) {
            return $mediaFile.FullName
        }

        throw "No supported media files found under: $Path"
    }

    return $Path
}

if (-not $SkipDeploy) {
    $deployArgs = @()
    if ($SkipBuild) {
        $deployArgs += "-SkipBuild"
    }

    & (Join-Path $PSScriptRoot "deploy.ps1") @deployArgs
}

if (-not (Test-Path $ExePath)) {
    throw "Portable executable not found: $ExePath"
}

$runtimeJson = & (Join-Path $PSScriptRoot "check-mpv-runtime.ps1") -Json
$runtime = $runtimeJson | ConvertFrom-Json
if (-not $runtime.realPlaybackAvailable) {
    throw "No real playback runtime is available for smoke playback."
}

$SmokeMediaPath = Resolve-SmokeMedia -Path $MediaPath

$process = $null
try {
    $process = Start-Process `
        -FilePath $ExePath `
        -ArgumentList @("`"$SmokeMediaPath`"") `
        -WorkingDirectory $DeployDir `
        -PassThru

    Start-Sleep -Seconds $StartupSeconds

    if ($process.HasExited) {
        throw "Playback smoke app exited early with code $($process.ExitCode)."
    }

    $closed = $process.CloseMainWindow()
    if ($closed) {
        $process.WaitForExit(10000) | Out-Null
    }

    if (-not $closed -or -not $process.HasExited) {
        Write-Warning "Playback smoke app stayed alive after close request; it will be cleaned up."
    }

    Write-Host "Playback smoke test passed with $($runtime.selectedBackend): $SmokeMediaPath"
} finally {
    if ($process -and -not $process.HasExited) {
        $process.Kill()
        $process.WaitForExit()
    }
}

param(
    [string]$BuildDir = "build-mingw"
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$QtPrefix = "C:\Qt\6.11.1\mingw_64"
$MingwBin = "C:\Qt\Tools\mingw1310_64\bin"
$NinjaBin = "C:\Qt\Tools\Ninja"
$BuildPath = Join-Path $ProjectRoot $BuildDir

$env:Path = "$MingwBin;$NinjaBin;$QtPrefix\bin;$env:Path"

cmake `
    -S $ProjectRoot `
    -B $BuildPath `
    -G Ninja `
    -DCMAKE_PREFIX_PATH=$QtPrefix `
    -DCMAKE_CXX_COMPILER="$MingwBin\g++.exe"

cmake --build $BuildPath

#Requires -Version 5.1
<#
.SYNOPSIS
    Downloads and verifies the Lua 5.4 runtime used by sim (LuaBinaries, MIT).

.DESCRIPTION
    sim needs a Lua 5.4 interpreter to run the virtual environment and tests.
    If sim\bin\lua54.exe already works, nothing is downloaded.

.PARAMETER Force
    Re-download even when the runtime is present.
#>
[CmdletBinding()]
param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$binDir  = Join-Path $PSScriptRoot 'bin'
$luaExe  = Join-Path $binDir 'lua54.exe'
$luaDll  = Join-Path $binDir 'lua54.dll'
$luacExe = Join-Path $binDir 'luac54.exe'
$url     = 'https://master.dl.sourceforge.net/project/luabinaries/5.4.8/Tools%20Executables/lua-5.4.8_Win64_bin.zip'
$expected = @{
    'lua54.exe'  = 123717
    'lua54.dll'  = 359515
    'luac54.exe' = 301978
}

function Test-Runtime {
    if (-not (Test-Path $luaExe)) { return $false }
    if (-not (Test-Path $luaDll)) { return $false }
    try {
        $out = & $luaExe -v 2>&1
        return ($out -join ' ') -match 'Lua 5\.4'
    } catch {
        return $false
    }
}

if (-not $Force -and (Test-Runtime)) {
    Write-Host "Lua runtime ready: $luaExe"
    return
}

New-Item -ItemType Directory -Force -Path $binDir | Out-Null

$zip = Join-Path ([System.IO.Path]::GetTempPath()) 'lua-5.4.8_Win64_bin.zip'
Write-Host "Downloading $url"
curl.exe -sL -o $zip $url
if ($LASTEXITCODE -ne 0) { throw "download failed (curl exit $LASTEXITCODE)" }

$head = [System.IO.File]::ReadAllBytes($zip)[0..1]
if ($head[0] -ne 0x50 -or $head[1] -ne 0x4B) {
    throw "downloaded file is not a zip (probably a HTML interstitial); check network/proxy"
}

$extract = Join-Path ([System.IO.Path]::GetTempPath()) 'lua-5.4.8_Win64_bin'
Remove-Item $extract -Recurse -Force -ErrorAction SilentlyContinue
Expand-Archive -Path $zip -DestinationPath $extract -Force

foreach ($name in $expected.Keys) {
    $from = Join-Path $extract $name
    if (-not (Test-Path $from)) { throw "missing $name in archive" }
    $size = (Get-Item $from).Length
    if ($size -ne $expected[$name]) {
        Write-Warning "$name size $size differs from expected $($expected[$name]) (continuing)"
    }
    Copy-Item $from (Join-Path $binDir $name) -Force
}

if (-not (Test-Runtime)) { throw "runtime check failed: $luaExe" }

Write-Host "Lua runtime installed: $luaExe"
Write-Host "(LuaBinaries 5.4.8, MIT License, https://luabinaries.sourceforge.net/)"

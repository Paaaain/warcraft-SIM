#Requires -Version 5.1
<#
.SYNOPSIS
    Prepares the Lua 5.3 runtime used by 魔兽虚拟 Sim (Warcraft III Lua local VM).

.DESCRIPTION
    The simulator needs lua53.exe + lua53.dll in .\bin.
    The project normally ships them; this script only fixes a missing/broken runtime:
      1. reuse an existing Lua 5.3 installation (WAR3SIM_LUA_DIR, common YDWE/Warcraft folders);
      2. otherwise download official LuaBinaries 5.3 (MIT license).

.PARAMETER Force
    Reinstall even if the runtime already works.
#>
[CmdletBinding()]
param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$root   = $PSScriptRoot
$binDir = Join-Path $root 'bin'
$luaExe = Join-Path $binDir 'lua53.exe'
$luaDll = Join-Path $binDir 'lua53.dll'

function Test-Runtime {
    if (-not (Test-Path $luaExe)) { return $false }
    if (-not (Test-Path $luaDll)) { return $false }
    try {
        $out = & $luaExe -v 2>&1
        return (($out | Out-String) -match 'Lua 5\.3')
    } catch {
        return $false
    }
}

function Copy-RuntimeFrom([string]$dir) {
    if (-not $dir) { return $false }
    if (-not (Test-Path $dir)) { return $false }
    $srcExe = Get-ChildItem -LiteralPath $dir -Filter 'lua*.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^lua(53)?\.exe$' } | Select-Object -First 1
    $srcDll = Get-ChildItem -LiteralPath $dir -Filter 'lua53.dll' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $srcExe -or -not $srcDll) { return $false }
    New-Item -ItemType Directory -Force -Path $binDir | Out-Null
    Copy-Item $srcExe.FullName $luaExe -Force
    Copy-Item $srcDll.FullName $luaDll -Force
    return (Test-Runtime)
}

if (-not $Force -and (Test-Runtime)) {
    Write-Host "Lua runtime ready: $luaExe"
    exit 0
}

New-Item -ItemType Directory -Force -Path $binDir | Out-Null

$candidates = @(
    $env:WAR3SIM_LUA_DIR,
    (Join-Path $root 'bin'),
    'E:\Warcraft III\Tools\YDWE\bin',
    'C:\YDWE\bin',
    'D:\Warcraft III\Tools\YDWE\bin'
)
foreach ($dir in $candidates) {
    if ($dir -and (Copy-RuntimeFrom $dir)) {
        Write-Host "Lua 5.3 runtime copied from: $dir"
        exit 0
    }
}

$zipUrl  = 'https://master.dl.sourceforge.net/project/luabinaries/5.3.6/Tools%20Executables/lua-5.3.6_Win64_bin.zip'
$zip     = Join-Path ([System.IO.Path]::GetTempPath()) 'lua-5.3.6_Win64_bin.zip'
$extract = Join-Path ([System.IO.Path]::GetTempPath()) 'lua-5.3.6_Win64_bin'

Write-Host "Downloading $zipUrl"
curl.exe -sL -o $zip $zipUrl
if ($LASTEXITCODE -ne 0) { throw "download failed (curl exit $LASTEXITCODE)" }

$head = [System.IO.File]::ReadAllBytes($zip)[0..1]
if ($head[0] -ne 0x50 -or $head[1] -ne 0x4B) {
    throw "downloaded file is not a zip (network/proxy issue?)"
}
Remove-Item $extract -Recurse -Force -ErrorAction SilentlyContinue
Expand-Archive -Path $zip -DestinationPath $extract -Force

$exe = Get-ChildItem -LiteralPath $extract -Filter 'lua*.exe' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^lua(53)?\.exe$' } | Select-Object -First 1
$dll = Get-ChildItem -LiteralPath $extract -Filter 'lua53.dll' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $exe -or -not $dll) { throw "archive does not contain lua53.exe/lua53.dll" }

Copy-Item $exe.FullName $luaExe -Force
Copy-Item $dll.FullName $luaDll -Force
if (-not (Test-Runtime)) { throw "runtime check failed: $luaExe" }

Write-Host "Lua runtime installed: $luaExe"
Write-Host "(LuaBinaries 5.3.6, MIT License, https://luabinaries.sourceforge.net/)"
exit 0

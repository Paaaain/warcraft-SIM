param(
    [string]$ScriptsRoot = (Join-Path $PSScriptRoot '..\packs\scripts'),
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\src\sim\pathmap.lua'),
    [int]$CodePage = 936
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path $ScriptsRoot).Path
$encoding = [System.Text.Encoding]::GetEncoding($CodePage)

$chars = @()
Get-ChildItem -LiteralPath $root -Recurse -Force | ForEach-Object {
    $relative = $_.FullName.Substring($root.Length + 1)
    foreach ($ch in $relative.ToCharArray()) {
        if ([int]$ch -gt 127) { $chars += [string]$ch }
    }
}
$chars = $chars | Sort-Object -Unique

function ConvertTo-LuaBytes([byte[]]$bytes) {
    ($bytes | ForEach-Object { '\' + $_ }) -join ''
}

$lines = @()
$lines += ('-- @generated: UTF-8 character -> Windows ANSI (CP' + $CodePage + ') bytes')
$lines += '-- Used to map non-ASCII Lua module / file names to bytes that fopen accepts.'
$lines += 'return {'
foreach ($ch in $chars) {
    $utf8 = [System.Text.Encoding]::UTF8.GetBytes($ch)
    $ansi = $encoding.GetBytes($ch)
    $lines += ('    ["{0}"] = "{1}",' -f (ConvertTo-LuaBytes $utf8), (ConvertTo-LuaBytes $ansi))
}
$lines += '}'

[System.IO.File]::WriteAllText(
    $OutputPath,
    ($lines -join "`r`n") + "`r`n",
    (New-Object System.Text.UTF8Encoding($false))
)

Write-Host ("pathmap: {0} characters -> {1}" -f $chars.Count, $OutputPath)

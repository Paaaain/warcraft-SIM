#Requires -Version 5.1
<#
.SYNOPSIS
    将 warcraft-SIM 安装为指定魔兽地图仓库的通用 AI Skill。

.DESCRIPTION
    复制完整 SIM 功能文件（运行器、bin/src/data、Skill 资料与安装器）到
    <TargetProject>\.github\skills\warcraft-sim\，使 AI 可通过该目录的 SKILL.md
    发现并使用它。只复制运行时与文档，不修改地图脚本，不提交。

.PARAMETER TargetProject
    地图仓库根目录（例如 F:\MyMap 或 F:\MyMap\project）。

.PARAMETER Name
    Skill 目录名，默认 warcraft-sim。

.PARAMETER Force
    目标 skill 已存在时先删除并重装。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$TargetProject,
    [string]$Name = 'warcraft-sim',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

if ($Name -notmatch '^[A-Za-z0-9._-]+$') {
    throw "非法 Skill 名称: $Name（仅允许字母、数字、点、下划线和连字符）"
}
if (-not (Test-Path -LiteralPath $TargetProject)) {
    throw "找不到地图项目目录: $TargetProject"
}

$source = (Resolve-Path -LiteralPath (Split-Path -Parent $PSScriptRoot)).Path
$target = (Resolve-Path -LiteralPath $TargetProject).Path
if (-not (Test-Path -LiteralPath $target -PathType Container)) {
    throw "TargetProject 必须是目录: $target"
}

$skillDir = Join-Path $target (Join-Path '.github\skills' $Name)
$skillDirFull = [System.IO.Path]::GetFullPath($skillDir)
$targetFull = [System.IO.Path]::GetFullPath($target).TrimEnd('\') + '\'
if (-not $skillDirFull.StartsWith($targetFull, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "安装目标不在项目内: $skillDirFull"
}

if (Test-Path -LiteralPath $skillDirFull) {
    if (-not $Force) {
        throw "Skill 已存在: $skillDirFull（加 -Force 覆盖）"
    }
    Remove-Item -LiteralPath $skillDirFull -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $skillDirFull | Out-Null

$topItems = @(
    'SKILL.md', 'LICENSE', 'THIRD_PARTY_NOTICES.md', '.gitignore',
    'run.cmd', 'run.lua', 'setup.cmd', 'setup.ps1',
    'bin', 'data', 'src', 'references', 'tools\install_skill.ps1'
)
$script:copiedFiles = 0

function Copy-SkillItem {
    param(
        [string]$SrcPath,
        [string]$DstPath,
        [string]$RelPath
    )
    $srcFull = [System.IO.Path]::GetFullPath($SrcPath)
    if ($srcFull.Equals($skillDirFull, [System.StringComparison]::OrdinalIgnoreCase)) { return }
    if ($srcFull.StartsWith($skillDirFull + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    if ($RelPath -ieq 'tests\tmp' -or $RelPath -ieq 'logs') { return }
    if ($RelPath.StartsWith('tests\tmp\', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    if ($RelPath.StartsWith('logs\', [System.StringComparison]::OrdinalIgnoreCase)) { return }

    if (Test-Path -LiteralPath $SrcPath -PathType Container) {
        New-Item -ItemType Directory -Force -Path $DstPath | Out-Null
        foreach ($child in Get-ChildItem -LiteralPath $SrcPath -Force) {
            $childRel = if ($RelPath) { Join-Path $RelPath $child.Name } else { $child.Name }
            Copy-SkillItem -SrcPath $child.FullName -DstPath (Join-Path $DstPath $child.Name) -RelPath $childRel
        }
    }
    elseif (Test-Path -LiteralPath $SrcPath -PathType Leaf) {
        $parent = Split-Path -Parent $DstPath
        if (-not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Force -Path $parent | Out-Null
        }
        Copy-Item -LiteralPath $SrcPath -Destination $DstPath -Force
        $script:copiedFiles++
    }
}

foreach ($item in $topItems) {
    $from = Join-Path $source $item
    if (-not (Test-Path -LiteralPath $from)) { continue }
    $to = Join-Path $skillDirFull $item
    Copy-SkillItem -SrcPath $from -DstPath $to -RelPath $item
}

# 检查关键文件
foreach ($required in @('SKILL.md', 'run.cmd', 'run.lua', 'bin\lua53.exe', 'bin\lua53.dll', 'bin\jass_vm.dll', 'data\lni\Custom\unit.ini', 'src\sim\jass_prelude.lua', 'src\sim\runtime.lua')) {
    $p = Join-Path $skillDirFull $required
    if (-not (Test-Path -LiteralPath $p)) {
        throw "安装不完整，缺少: $p"
    }
}

Write-Host "Installed warcraft-sim skill: $skillDirFull"
Write-Host "Copied files: $script:copiedFiles"
Write-Host "Skill entry: $(Join-Path $skillDirFull 'SKILL.md')"
Write-Host "Runner: $(Join-Path $skillDirFull 'run.cmd')"
Write-Host '未修改地图脚本，也未执行 git commit/push。'
exit 0

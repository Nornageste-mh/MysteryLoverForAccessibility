#requires -Version 7.0
<#
.SYNOPSIS
  构建 LovestoryA11y 并生成一个 EXP 快照（0.1.1.1-EXP-N）。
.DESCRIPTION
  模组本体（csproj/Plugin.Version）始终是四段纯数字版本；EXP 标签只存在于 snapshots/<version>-EXP-N/ 快照层。
  每次运行自动取同一本体版本下的下一个 EXP 序号。带 -Deploy 时把该快照部署到指定游戏的 BepInEx\plugins 并保留部署状态。
  本脚本不备份/恢复旧模组，也不修改游戏存档。
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot = (Split-Path $PSScriptRoot -Parent),
    [string[]]$DeployTitles = @(),
    [string]$Note = ''
)

$ErrorActionPreference = 'Stop'
if (-not $ProjectRoot) { $ProjectRoot = (Split-Path $PSScriptRoot -Parent) }
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$csproj = Join-Path $ProjectRoot 'src\LovestoryA11y\LovestoryA11y.csproj'
$pluginSource = Join-Path $ProjectRoot 'src\LovestoryA11y\Plugin.cs'
[xml]$projectXml = Get-Content -LiteralPath $csproj -Raw -Encoding UTF8
$baseVersion = @($projectXml.Project.PropertyGroup.Version | Where-Object { $_ })[0]
if ($baseVersion -notmatch '^\d+\.\d+\.\d+\.\d+$') { throw "本体版本必须是四段纯数字，当前为: $baseVersion" }
$pluginText = Get-Content -LiteralPath $pluginSource -Raw -Encoding UTF8
if ($pluginText -notmatch ('internal const string Version = "' + [regex]::Escape($baseVersion) + '"')) {
    throw "Plugin.Version 与 csproj Version 不一致（必须都是 $baseVersion）"
}

$snapshotRoot = Join-Path $ProjectRoot 'snapshots'
if (-not (Test-Path -LiteralPath $snapshotRoot)) { New-Item -ItemType Directory -Path $snapshotRoot | Out-Null }
$existing = @(Get-ChildItem -LiteralPath $snapshotRoot -Directory -Filter "$baseVersion-EXP-*" -ErrorAction SilentlyContinue)
$maxExp = 0
foreach ($dir in $existing) {
    if ($dir.Name -match ('^' + [regex]::Escape($baseVersion) + '-EXP-(\d+)$')) {
        $n = [int]$Matches[1]
        if ($n -gt $maxExp) { $maxExp = $n }
    }
}
$expIndex = $maxExp + 1
$expLabel = "$baseVersion-EXP-$expIndex"
$snapshotDir = Join-Path $snapshotRoot $expLabel
New-Item -ItemType Directory -Path $snapshotDir | Out-Null

$buildDir = Join-Path $ProjectRoot 'build\rel'
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
& 'D:\dotnet\dotnet.exe' build $csproj -c Release -o $buildDir --nologo -v:minimal
if ($LASTEXITCODE -ne 0) { throw "dotnet build 失败，退出码 $LASTEXITCODE" }
$builtDll = Join-Path $buildDir 'LovestoryA11y.dll'
if (-not (Test-Path -LiteralPath $builtDll)) { throw "没有找到构建产物: $builtDll" }

$snapshotDll = Join-Path $snapshotDir 'LovestoryA11y.dll'
Copy-Item -LiteralPath $builtDll -Destination $snapshotDll -Force
$hash = (Get-FileHash -LiteralPath $snapshotDll -Algorithm SHA256).Hash
$bytes = (Get-Item -LiteralPath $snapshotDll).Length
"$hash  LovestoryA11y.dll" | Set-Content -LiteralPath (Join-Path $snapshotDir 'SHA256SUMS.txt') -Encoding ASCII

$games = @{
    ml1  = @{ Name = 'Mystery Lover';     AppId = '1345740'; ExpectedMounted = 10; ExpectedSkipped = 1 }
    ml2  = @{ Name = 'Mystery Lover 2';   AppId = '1777430'; ExpectedMounted = 10; ExpectedSkipped = 1 }
    ml25 = @{ Name = 'Mystery Lover 2.5'; AppId = '2981450'; ExpectedMounted = 11; ExpectedSkipped = 0 }
}
$deployedTo = @()
foreach ($title in $DeployTitles) {
    if (-not $games.ContainsKey($title)) { throw "未知标题键: $title（可用 ml1/ml2/ml25）" }
    $gameRoot = Join-Path 'D:\Steam\steamapps\common' $games[$title].Name
    $pluginsDir = Join-Path $gameRoot 'BepInEx\plugins'
    $configDir = Join-Path $gameRoot 'BepInEx\config'
    if (-not (Test-Path -LiteralPath $pluginsDir)) { throw "$title 尚无 BepInEx 装载器，未部署: $pluginsDir" }
    New-Item -ItemType Directory -Force -Path $configDir | Out-Null
    Copy-Item -LiteralPath $snapshotDll -Destination (Join-Path $pluginsDir 'LovestoryA11y.dll') -Force
    $cfgPath = Join-Path $configDir 'c3f6a2d1-7b4e-4c8a-9d5f-1e2b3a4c6d81.cfg'
    if (-not (Test-Path -LiteralPath $cfgPath)) {
        $cfg = "[诊断]`r`n详细日志 = true`r`n`r`n[语音]`r`n后端 = auto`r`n`r`n[快捷键]`r`n重读 = =`r`n"
        [IO.File]::WriteAllText($cfgPath, $cfg, (New-Object System.Text.UTF8Encoding($false)))
    }
    $deployedTo += $title
}

$snapshot = [ordered]@{
    schemaVersion  = 1
    version        = $baseVersion
    expLabel       = $expLabel
    expIndex       = $expIndex
    builtAt        = (Get-Date).ToString('o')
    bytes          = $bytes
    sha256         = $hash
    note           = $Note
    deployedTo     = @($deployedTo)
    dll            = 'LovestoryA11y.dll'
}
$snapshot | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $snapshotDir 'snapshot.json') -Encoding UTF8
if (-not (Test-Path -LiteralPath (Join-Path $snapshotRoot 'LATEST.txt'))) { New-Item -ItemType File -Path (Join-Path $snapshotRoot 'LATEST.txt') | Out-Null }
Set-Content -LiteralPath (Join-Path $snapshotRoot 'LATEST.txt') -Value $expLabel -Encoding ASCII
Write-Output ($snapshot | ConvertTo-Json -Depth 5 -Compress)

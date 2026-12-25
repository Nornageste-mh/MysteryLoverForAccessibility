#requires -Version 7.0
<#
  系统对话框自动化测试：标题 Tab 到 Exit → Enter → 断言只播一次完整最终对话框（按钮数/正文+按钮）
  → Esc 取消 → 确认游戏仍存活且标题仍可 Tab 导航。仅后台 PostMessage，不抢前台；结束停止游戏，保留部署。
  结果只含 UI 提示与计数，不记录剧情。
#>
param(
    [Parameter(Mandatory)][ValidateSet('ml1', 'ml2', 'ml25')][string]$Title,
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
)
$ErrorActionPreference = 'Stop'
$titles = @{
    ml1  = @{ Name = 'Mystery Lover';     Process = 'MysteryLover';     AppId = '1345740'; ExpectedMounted = 10; ExpectedSkipped = 1 }
    ml2  = @{ Name = 'Mystery Lover 2';   Process = 'MysteryLover2';    AppId = '1777430'; ExpectedMounted = 10; ExpectedSkipped = 1 }
    ml25 = @{ Name = 'Mystery Lover 2.5'; Process = 'MysteryLover2.5';  AppId = '2981450'; ExpectedMounted = 11; ExpectedSkipped = 0 }
}
$meta = $titles[$Title]
$game = Join-Path 'D:\Steam\steamapps\common' $meta.Name
$log = Join-Path $game 'BepInEx\LogOutput.log'
$snapRoot = Join-Path $ProjectRoot 'snapshots'
$expLabel = (Get-Content (Join-Path $snapRoot 'LATEST.txt') -Raw -Encoding UTF8).Trim()
$snapJson = Get-Content (Join-Path $snapRoot "$expLabel\snapshot.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$snapHash = (Get-FileHash (Join-Path $snapRoot "$expLabel\LovestoryA11y.dll") -Algorithm SHA256).Hash
$deployed = (Get-FileHash (Join-Path $game 'BepInEx\plugins\LovestoryA11y.dll') -Algorithm SHA256).Hash
if ($deployed -ne $snapHash -or $deployed -ne $snapJson.sha256) { throw '部署哈希与最新快照不一致' }
$version = $snapJson.version
if (-not ('LovestoryBackgroundInput' -as [type])) {
    Add-Type @'
using System; using System.Runtime.InteropServices;
public class LovestoryBackgroundInput {
    [DllImport("user32.dll", SetLastError=true)] public static extern bool PostMessage(IntPtr hWnd,uint Msg,IntPtr wParam,IntPtr lParam);
}
'@
}
function Invoke-GameIcon([int]$Vk, [int]$Scan) {
    [LovestoryBackgroundInput]::PostMessage($script:hwnd, 0x0100, [IntPtr]$Vk, [IntPtr](1 -bor ($Scan -shl 16))) | Out-Null
    Start-Sleep -Milliseconds 60
    [LovestoryBackgroundInput]::PostMessage($script:hwnd, 0x0101, [IntPtr]$Vk, [IntPtr](0xC0000001 -bor ($Scan -shl 16))) | Out-Null
}
function Send-Tab { Invoke-GameIcon 0x09 0x0F }
function Send-Enter { Invoke-GameIcon 0x0D 0x1C }
function Send-Escape { Invoke-GameIcon 0x1B 0x01 }
function Get-Count([string]$Pattern) {
    if (-not (Test-Path -LiteralPath $log)) { return 0 }
    $found = @(Select-String -Path $log -Pattern $Pattern -Encoding UTF8 -ErrorAction SilentlyContinue)
    return $found.Count
}
function Get-LastLine([string]$Pattern) {
    return (Get-Content $log -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ -match $Pattern } | Select-Object -Last 1)
}
function Get-LastSpeechText {
    $line = Get-LastLine '\[Speech\]'
    if ($line -and $line -match '\[Speech\] (.*)$') { return $Matches[1].Trim() }
    return ''
}
function Wait-CountAbove([string]$Pattern, [int]$Above, [int]$Seconds) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if ((Get-Count $Pattern) -gt $Above) { return $true }
        if (-not (Get-Process -Id $script:proc.Id -ErrorAction SilentlyContinue)) { return $false }
        Start-Sleep -Milliseconds 200
    }
    return ((Get-Count $Pattern) -gt $Above)
}
function Get-LastFocusControl {
    $line = Get-LastLine '\[界面\] 焦点变化'
    if ($line -and $line -match '控件=([^，]+)') { return $Matches[1] }
    return ''
}
$cases = [System.Collections.Generic.List[object]]::new()
function Add-Case([string]$Id, [string]$Name, [bool]$Pass, [string]$Detail) {
    $script:cases.Add([ordered]@{ id = $Id; name = $Name; pass = $Pass; detail = $Detail })
    Write-Output ("[{0}] {1} {2} - {3}" -f $(if ($Pass) { 'PASS' } else { 'FAIL' }), $Id, $Name, $Detail)
}
Get-Process -Name $meta.Process -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 700
if (Test-Path $log) { Remove-Item -LiteralPath $log -Force }
& 'D:\Steam\steam.exe' -applaunch $meta.AppId | Out-Null
$deadline = (Get-Date).AddSeconds(90)
do { Start-Sleep -Milliseconds 500; $script:proc = Get-Process -Name $meta.Process -ErrorAction SilentlyContinue | Select-Object -First 1 } while (-not $script:proc -and (Get-Date) -lt $deadline)
if (-not $script:proc) { throw '游戏未启动' }
$loadedPattern = 'LovestoryA11y ' + [regex]::Escape($version) + ' 已加载'
$deadline = (Get-Date).AddSeconds(60)
while ((Get-Date) -lt $deadline) { if ((Get-Count $loadedPattern) -gt 0) { break }; Start-Sleep -Milliseconds 400 }
if ((Get-Count $loadedPattern) -eq 0) { throw '等待加载超时' }
$settle = (Get-Date).AddSeconds(15)
while ((Get-Date) -lt $settle -and ((Get-Count '\[挂点\] 已挂载') -lt $meta.ExpectedMounted -or (Get-Count '\[A11yHost\] 契约已填满') -lt 1)) { Start-Sleep -Milliseconds 300 }
Start-Sleep -Seconds 12
$script:proc.Refresh(); $script:hwnd = $script:proc.MainWindowHandle
if ($script:hwnd -eq 0) { throw '窗口句柄为0' }
$errPattern = '\[Error\s*:|\[A11y错误\]|Exception|Ambiguous match|挂载失败|解析目标时出错|\[Hook\].*出错'
$mounted = Get-Count '\[挂点\] 已挂载'; $skipped = Get-Count '\[挂点\] 当前游戏无此方法，跳过'
Add-Case 'D01' '加载挂点与错误检查' (($mounted -eq $meta.ExpectedMounted) -and ($skipped -eq $meta.ExpectedSkipped) -and ((Get-Count '\[A11yHost\] 契约已填满') -ge 1)) ("mounted=$mounted expected=$($meta.ExpectedMounted); skipped=$skipped; errors=$(Get-Count $errPattern)")

# focus title and Tab to Exit
$f = Get-Count '\[界面\] 焦点变化'; $ready = $false
for ($p = 1; $p -le 8 -and -not $ready; $p++) { Send-Tab; $ready = Wait-CountAbove '\[界面\] 焦点变化' $f 10 }
$reachedExit = $false
for ($i = 1; $i -le 15 -and $ready; $i++) {
    if ((Get-LastFocusControl) -eq 'Exit') { $reachedExit = $true; break }
    $before = Get-Count '\[界面\] 焦点变化'
    Send-Tab
    $null = Wait-CountAbove '\[界面\] 焦点变化' $before 8
}
Add-Case 'D02' '标题 Tab 到达 Exit' ($reachedExit -and ((Get-LastFocusControl) -eq 'Exit')) ("control=$(Get-LastFocusControl)")

$dialogBefore = Get-Count '\[Utage\] 系统对话框'
$speechBefore = Get-Count '\[Speech\]'
Send-Enter
$opened = Wait-CountAbove '\[Utage\] 系统对话框' $dialogBefore 8
Start-Sleep -Milliseconds 1000
$dialogDelta = (Get-Count '\[Utage\] 系统对话框') - $dialogBefore
$speechDelta = (Get-Count '\[Speech\]') - $speechBefore
$lastDialog = Get-LastLine '\[Utage\] 系统对话框'
$buttonCount = 0
if ($lastDialog -and $lastDialog -match '按钮数=(\d+)') { $buttonCount = [int]$Matches[1] }
Add-Case 'D03' 'Enter 打开系统对话框' ($opened -and $dialogDelta -ge 1 -and $buttonCount -ge 1) ("dialogDelta=$dialogDelta; speechDelta=$speechDelta; buttonCount=$buttonCount")

$dialogSpeech = Get-LastSpeechText
# 只应有一次最终播报：若基类重复则 dialogDelta=2（1按钮 与 2按钮 各一）或 speechDelta>1
$singleComplete = ($dialogDelta -eq 1) -and ($speechDelta -eq 1) -and ($dialogSpeech -match '按钮：')
Add-Case 'D04' '对话框只播一次完整最终正文+全部按钮' $singleComplete ("dialogDelta=$dialogDelta; speechDelta=$speechDelta; speech=[$dialogSpeech]")

$aliveBeforeEsc = [bool](Get-Process -Id $script:proc.Id -ErrorAction SilentlyContinue)
Send-Escape
Start-Sleep -Seconds 2
$aliveAfterEsc = [bool](Get-Process -Id $script:proc.Id -ErrorAction SilentlyContinue)
Add-Case 'D05' 'Esc 取消退出对话框且游戏存活' ($aliveBeforeEsc -and $aliveAfterEsc) ("aliveBefore=$aliveBeforeEsc; aliveAfter=$aliveAfterEsc")

if ($aliveAfterEsc) {
    $f = Get-Count '\[界面\] 焦点变化'
    Send-Tab
    $moved = Wait-CountAbove '\[界面\] 焦点变化' $f 6
    Start-Sleep -Milliseconds 250
    $afterEscControl = Get-LastFocusControl
    Add-Case 'D06' 'Esc 后标题仍可 Tab 导航' ($moved -and $afterEscControl -and $afterEscControl -ne 'Exit') ("focusMoved=$moved; control=$afterEscControl")
}
$errors = Get-Count $errPattern
Add-Case 'D07' '对话框测试无错误日志' ($errors -eq 0) ("errorLines=$errors")

$allPass = (@($cases | Where-Object { -not $_.pass }).Count -eq 0)
$result = [ordered]@{
    schemaVersion = 1; expLabel = $expLabel; version = $version; title = $Title; titleName = $meta.Name
    deployedDllSha256 = $deployed; testedAt = (Get-Date).ToString('o'); pass = $allPass; cases = $cases
    counters = [ordered]@{ dialogLogs = (Get-Count '\[Utage\] 系统对话框'); speechLines = (Get-Count '\[Speech\]'); errors = $errors }
}
$outDir = Join-Path $ProjectRoot "tests\e2e\results\$expLabel"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $outDir "$Title-dialog.json") -Encoding UTF8
Get-Process -Name $meta.Process -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Write-Output ("RESULT " + $(if ($allPass) { 'PASS' } else { 'FAIL' }) + " exp=$expLabel title=$Title dialogResult=" + (Join-Path $outDir "$Title-dialog.json"))
if (-not $allPass) { exit 1 }

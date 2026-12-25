#requires -Version 7.0
<#
  设置界面（Config）值与标签回归测试。仅后台 PostMessage 输入，不抢前台。
  流程：标题 Tab 到 Config → Enter → Tab 观察标签 → 聚焦 Toggle-Mute 按 Enter 切换并读新状态 → 再按 Enter 恢复
       → Tab 到 Master 滑块按 Left 调值读新百分比 → 按 Right 恢复原值。
  仅输出 UI 标签/计数，不记录剧情文本；结束停止游戏进程，保留部署状态。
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
function Send-Left { Invoke-GameIcon 0x25 0x4B }
function Send-Right { Invoke-GameIcon 0x27 0x4D }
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
function Wait-Focus([int]$Above, [int]$Seconds) {
    return (Wait-CountAbove '\[界面\] 焦点变化' $Above $Seconds)
}
function Get-LastFocusInfo {
    $line = Get-LastLine '\[界面\] 焦点变化'
    $role = ''; $control = ''; $speechLen = 0
    if ($line -and $line -match '角色=([^，]+)，控件=([^，]+).*?播报字数=(\d+)') {
        $role = $Matches[1]; $control = $Matches[2]; $speechLen = [int]$Matches[3]
    }
    return @{ role = $role; control = $control; speechLen = $speechLen; line = $line }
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
if ((Get-Count $loadedPattern) -eq 0) { throw '等待加载日志超时' }
$settle = (Get-Date).AddSeconds(15)
while ((Get-Date) -lt $settle -and ((Get-Count '\[挂点\] 已挂载') -lt $meta.ExpectedMounted -or (Get-Count '\[A11yHost\] 契约已填满') -lt 1)) { Start-Sleep -Milliseconds 300 }
Start-Sleep -Seconds 12
$script:proc.Refresh(); $script:hwnd = $script:proc.MainWindowHandle
if ($script:hwnd -eq 0) { throw '窗口句柄为 0' }
$errPattern = '\[Error\s*:|\[A11y错误\]|Exception|Ambiguous match|挂载失败|解析目标时出错|\[Hook\].*出错'

# C01 load includes new Toggle/Slider hooks
$mounted = Get-Count '\[挂点\] 已挂载'; $skipped = Get-Count '\[挂点\] 当前游戏无此方法，跳过'
$toggleHook = Get-Count '已挂载 UnityEngine.UI.Toggle:Set'; $sliderHook = Get-Count '已挂载 UnityEngine.UI.Slider:Set'
Add-Case 'C01' '设置测试前置：加载与新挂点' (($mounted -eq $meta.ExpectedMounted) -and ($skipped -eq $meta.ExpectedSkipped) -and ($toggleHook -eq 1) -and ($sliderHook -eq 1)) ("mounted=$mounted expected=$($meta.ExpectedMounted); skipped=$skipped; Toggle.Set=$toggleHook; Slider.Set=$sliderHook")

# Focus title first, then Tab to Config
$f = Get-Count '\[界面\] 焦点变化'
$ready = $false
for ($p = 1; $p -le 8 -and -not $ready; $p++) { Send-Tab; $ready = Wait-Focus $f 10 }
$reachConfig = $false
for ($i = 1; $i -le 10 -and $ready; $i++) {
    $fi = Get-LastFocusInfo
    if ($fi.control -eq 'Config') { $reachConfig = $true; break }
    $before = Get-Count '\[界面\] 焦点变化'
    Send-Tab
    $null = Wait-Focus $before 8
}
$fi = Get-LastFocusInfo
Add-Case 'C02' '标题 Tab 到达 Config' ($reachConfig -and $fi.control -eq 'Config') ("current=$($fi.control)")

# Enter Config, then first Tab focuses a config control
Send-Enter
Start-Sleep -Seconds 1
$f = Get-Count '\[界面\] 焦点变化'
Send-Tab
$moved = Wait-Focus $f 6
Start-Sleep -Milliseconds 200
$fi = Get-LastFocusInfo
Add-Case 'C03' '打开 Config 后 Tab 聚焦设置控件' ($moved -and $fi.role -in @('Toggle', 'Slider', 'Button') -and $fi.control -notin @('StartGame', 'LoadGame', 'Config')) ("role=$($fi.role); control=$($fi.control); speechLen=$($fi.speechLen)")
$configFocusStart = Get-Count '\[界面\] 焦点变化'

# Navigate to Toggle-Mute (sound page) collecting labels
$seen = [System.Collections.Generic.List[string]]::new()
$toggleReached = $false
for ($i = 0; $i -le 20 -and $moved; $i++) {
    $fi = Get-LastFocusInfo
    if ($fi.control -and -not $seen.Contains($fi.control)) { $seen.Add($fi.control) }
    if ($fi.role -eq 'Toggle' -and $fi.control -eq 'Toggle-Mute') { $toggleReached = $true; break }
    $before = Get-Count '\[界面\] 焦点变化'
    Send-Tab
    $null = Wait-Focus $before 6
    Start-Sleep -Milliseconds 180
}
Start-Sleep -Milliseconds 800
$toggleBeforeSpeech = Get-LastSpeechText
$toggleBeforeCount = Get-Count '\[界面\] 焦点变化'
$labelsText = (Get-Content $log -Encoding UTF8 | Where-Object { $_ -match '\[Speech\]' } | Select-Object -Skip 0 | ForEach-Object { if ($_ -match '\[Speech\] (.*)$') { $Matches[1].Trim() } }) -join ' | '
$labelOk = ($labelsText -match '全局音量静音') -and ($labelsText -match '显示')
Add-Case 'C04' 'Config 焦点标签已可辨识' ($toggleReached -and $labelOk) ("toggleReached=$toggleReached; seen=" + ($seen -join ', ') + "; lastSpeech=[$toggleBeforeSpeech]")
Add-Case 'C05' 'Config 控件遍历焦点数增长' ((Get-Count '\[界面\] 焦点变化') -gt $configFocusStart) ("focusEvents=$configFocusStart -> $(Get-Count '\[界面\] 焦点变化')")

# Toggle value change
$toggleChangeLogBefore = Get-Count '\[界面\] 开关值变化'
$speechBefore = Get-Count '\[Speech\]'
Send-Enter
$changed = Wait-CountAbove '\[Speech\]' $speechBefore 4
Start-Sleep -Milliseconds 250
$toggleAfterSpeech = Get-LastSpeechText
$stateChanged = ($toggleAfterSpeech -ne $toggleBeforeSpeech) -and ($toggleAfterSpeech -match '开关') -and ((Get-Count '\[界面\] 开关值变化') -gt $toggleChangeLogBefore)
Add-Case 'C06' 'Toggle 切换后播报新状态' ($toggleReached -and $changed -and $stateChanged) ("before=[$toggleBeforeSpeech] after=[$toggleAfterSpeech]")
# restore original toggle
$speechBefore = Get-Count '\[Speech\]'
Send-Enter
$restored = Wait-CountAbove '\[Speech\]' $speechBefore 4
Start-Sleep -Milliseconds 250
$toggleRestoreSpeech = Get-LastSpeechText
Add-Case 'C07' 'Toggle 再切换恢复原状态并播报' ($restored -and ($toggleRestoreSpeech -eq $toggleBeforeSpeech)) ("restored=[$toggleRestoreSpeech]")

# Tab to first Slider (Master Volume expected)
$sliderReached = $false
for ($i = 0; $i -le 10; $i++) {
    $fi = Get-LastFocusInfo
    if ($fi.role -eq 'Slider') { $sliderReached = $true; $sliderControl = $fi.control; break }
    $before = Get-Count '\[界面\] 焦点变化'
    Send-Tab
    $null = Wait-Focus $before 6
    Start-Sleep -Milliseconds 200
}
Start-Sleep -Milliseconds 500
$sliderBefore = Get-LastSpeechText
$sliderOkLabel = ($sliderBefore -match '全局音量') -and ($sliderBefore -match '滑块') -and ($sliderBefore -match '%')
Add-Case 'C08' '滑块焦点标签与当前百分比' ($sliderReached -and $sliderOkLabel) ("control=$sliderControl; speech=[$sliderBefore]")

# Slider value change via Left, then restore Right
$sliderChangeLogBefore = Get-Count '\[界面\] 滑块值变化'
$speechBefore = Get-Count '\[Speech\]'
Send-Left
$changedSlider = Wait-CountAbove '\[Speech\]' $speechBefore 4
Start-Sleep -Milliseconds 250
$sliderAfterLeft = Get-LastSpeechText
$valueChanged = ($sliderAfterLeft -ne $sliderBefore) -and ($sliderAfterLeft -match '%') -and ((Get-Count '\[界面\] 滑块值变化') -gt $sliderChangeLogBefore)
Add-Case 'C09' 'Slider 调值后播报新百分比' ($sliderReached -and $changedSlider -and $valueChanged) ("before=[$sliderBefore] after=[$sliderAfterLeft]")
$speechBefore = Get-Count '\[Speech\]'
Send-Right
$restoredSlider = Wait-CountAbove '\[Speech\]' $speechBefore 4
Start-Sleep -Milliseconds 250
$sliderRestoredSpeech = Get-LastSpeechText
Add-Case 'C10' 'Slider 反向调回原值并播报' ($restoredSlider -and ($sliderRestoredSpeech -eq $sliderBefore)) ("restored=[$sliderRestoredSpeech]")

$errors = Get-Count $errPattern
Add-Case 'C11' 'Config 测试无错误日志' ($errors -eq 0) ("errorLines=$errors")

$allPass = (@($cases | Where-Object { -not $_.pass }).Count -eq 0)
$result = [ordered]@{
    schemaVersion = 1; expLabel = $expLabel; version = $version; title = $Title; titleName = $meta.Name
    deployedDllSha256 = $deployed; testedAt = (Get-Date).ToString('o'); pass = $allPass; cases = $cases
    counters = [ordered]@{ mounted = $mounted; skipped = $skipped; speechLines = (Get-Count '\[Speech\]'); focusEvents = (Get-Count '\[界面\] 焦点变化'); toggleValueLogs = (Get-Count '\[界面\] 开关值变化'); sliderValueLogs = (Get-Count '\[界面\] 滑块值变化'); errors = $errors }
}
$outDir = Join-Path $ProjectRoot "tests\e2e\results\$expLabel"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $outDir "$Title-config.json") -Encoding UTF8
Get-Process -Name $meta.Process -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Write-Output ("RESULT " + $(if ($allPass) { 'PASS' } else { 'FAIL' }) + " exp=$expLabel title=$Title configResult=" + (Join-Path $outDir "$Title-config.json"))
if (-not $allPass) { exit 1 }

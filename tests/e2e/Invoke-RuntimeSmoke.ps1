#requires -Version 7.0
<#
  后台输入的 Mystery Lover 实机自动化冒烟 Runner（参数化，支持 ml1/ml2/ml25）。
  - 不断言、不修游戏文件；输入仅通过 PostMessage 发到本次由 Steam 启动的游戏窗口（不抢前台）。
  - 运行前校验：部署的 LovestoryA11y.dll 必须与 snapshots/LATEST.txt 指向的 EXP 快照哈希一致。
  - 日志只保存计数与内部控件名，不把台词/选项原文写进结果文件。
  - 测试结束后停止游戏进程；不恢复/回退部署状态（新模组自动保留）。
#>
param(
    [Parameter(Mandatory)][ValidateSet('ml1', 'ml2', 'ml25')][string]$Title,
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path,
    [int]$MaxChoiceWaitSeconds = 150,
    [switch]$SkipTitleTour,
    [switch]$NoLaunch
)

$ErrorActionPreference = 'Stop'
$titles = @{
    ml1  = @{ Name = 'Mystery Lover';     Exe = 'MysteryLover.exe';     Process = 'MysteryLover';     AppId = '1345740'; DataDir = 'MysteryLover_Data';     ExpectedMounted = 10; ExpectedSkipped = 1 }
    ml2  = @{ Name = 'Mystery Lover 2';   Exe = 'MysteryLover2.exe';    Process = 'MysteryLover2';    AppId = '1777430'; DataDir = 'MysteryLover2_Data';   ExpectedMounted = 10; ExpectedSkipped = 1 }
    ml25 = @{ Name = 'Mystery Lover 2.5'; Exe = 'MysteryLover2.5.exe';  Process = 'MysteryLover2.5';  AppId = '2981450'; DataDir = 'MysteryLover2.5_Data'; ExpectedMounted = 11; ExpectedSkipped = 0 }
}
$meta = $titles[$Title]
$game = Join-Path 'D:\Steam\steamapps\common' $meta.Name
$log = Join-Path $game 'BepInEx\LogOutput.log'
$plugins = Join-Path $game 'BepInEx\plugins'

# ---- resolve latest EXP snapshot & verify deployment ----
$snapRoot = Join-Path $ProjectRoot 'snapshots'
$latestPath = Join-Path $snapRoot 'LATEST.txt'
if (-not (Test-Path $latestPath)) { throw '缺少 snapshots/LATEST.txt' }
$expLabel = (Get-Content $latestPath -Raw -Encoding UTF8).Trim()
$snapDir = Join-Path $snapRoot $expLabel
$snapJson = Get-Content (Join-Path $snapDir 'snapshot.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$snapDll = Join-Path $snapDir 'LovestoryA11y.dll'
$snapHash = (Get-FileHash -LiteralPath $snapDll -Algorithm SHA256).Hash
if ($snapHash -ne $snapJson.sha256) { throw "快照清单哈希不一致: $expLabel" }
$deployedDll = Join-Path $plugins 'LovestoryA11y.dll'
if (-not (Test-Path $deployedDll)) { throw "未部署: $deployedDll" }
$deployedHash = (Get-FileHash -LiteralPath $deployedDll -Algorithm SHA256).Hash
if ($deployedHash -ne $snapHash) { throw "部署版本与最新快照不一致（部署=$deployedHash 快照=$snapHash）" }
$version = $snapJson.version
$processName = $meta.Process

# ---- background-input helpers ----
if (-not ('LovestoryBackgroundInput' -as [type])) {
    Add-Type @'
using System; using System.Runtime.InteropServices;
public class LovestoryBackgroundInput {
    [DllImport("user32.dll", SetLastError=true)] public static extern bool PostMessage(IntPtr hWnd,uint Msg,IntPtr wParam,IntPtr lParam);
}
'@
}
function Invoke-GameIcon([int]$Vk, [int]$Scan) {
    $down = 0x00000001 -bor ($Scan -shl 16)
    $up = 0xC0000001 -bor ($Scan -shl 16)
    [LovestoryBackgroundInput]::PostMessage($script:hwnd, 0x0100, [IntPtr]$Vk, [IntPtr]$down) | Out-Null
    Start-Sleep -Milliseconds 60
    [LovestoryBackgroundInput]::PostMessage($script:hwnd, 0x0101, [IntPtr]$Vk, [IntPtr]$up) | Out-Null
}
function Send-Tab { Invoke-GameIcon 0x09 0x0F }
function Send-Enter { Invoke-GameIcon 0x0D 0x1C }
function Send-Right { Invoke-GameIcon 0x27 0x4D }
function Send-CtrlDown { [LovestoryBackgroundInput]::PostMessage($script:hwnd, 0x0100, [IntPtr]0xA2, [IntPtr](1 -bor (0x1D -shl 16))) | Out-Null }
function Send-CtrlUp { [LovestoryBackgroundInput]::PostMessage($script:hwnd, 0x0101, [IntPtr]0xA2, [IntPtr](0xC0000001 -bor (0x1D -shl 16))) | Out-Null }

function Get-Count([string]$Pattern) {
    $found = @(Select-String -Path $log -Pattern $Pattern -Encoding UTF8 -ErrorAction SilentlyContinue)
    return $found.Count
}
function Wait-CountAbove([string]$Pattern, [int]$Above, [int]$Seconds) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if ((Get-Count $Pattern) -gt $Above) { return $true }
        if (-not (Get-Process -Id $script:proc.Id -ErrorAction SilentlyContinue)) { return $false }
        Start-Sleep -Milliseconds 250
    }
    return ((Get-Count $Pattern) -gt $Above)
}
function Get-LastLine([string]$Pattern) {
    return (Get-Content $log -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ -match $Pattern } | Select-Object -Last 1)
}

$cases = [System.Collections.Generic.List[object]]::new()
function Add-Case([string]$Id, [string]$Name, [bool]$Pass, [string]$Detail) {
    $script:cases.Add([ordered]@{ id = $Id; name = $Name; pass = $Pass; detail = $Detail })
    Write-Output ("[{0}] {1} {2} - {3}" -f $(if ($Pass) { 'PASS' } else { 'FAIL' }), $Id, $Name, $Detail)
}

# ---- launch ----
Get-Process -Name $processName -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 800
if (Test-Path $log) { Remove-Item -LiteralPath $log -Force }
if (-not $NoLaunch) {
    & 'D:\Steam\steam.exe' -applaunch $meta.AppId | Out-Null
    $deadline = (Get-Date).AddSeconds(90)
    do { Start-Sleep -Milliseconds 500; $script:proc = Get-Process -Name $processName -ErrorAction SilentlyContinue | Select-Object -First 1 } while (-not $script:proc -and (Get-Date) -lt $deadline)
    if (-not $script:proc) { throw "Steam 启动后没有发现进程 $processName" }
} else {
    $script:proc = Get-Process -Name $processName -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $script:proc) { throw 'NoLaunch 但游戏未运行' }
}
$loadedPattern = 'LovestoryA11y ' + [regex]::Escape($version) + ' 已加载'
$deadline = (Get-Date).AddSeconds(60)
while ((Get-Date) -lt $deadline) {
    if (-not (Get-Process -Id $script:proc.Id -ErrorAction SilentlyContinue)) { throw '游戏在加载模组前退出' }
    if ((Test-Path $log) -and ((Get-Count $loadedPattern) -gt 0)) { break }
    Start-Sleep -Milliseconds 400
}
if ((Get-Count $loadedPattern) -eq 0) { throw '等待模组加载日志超时' }
# BepInEx 日志异步刷盘：等到挂点/契约行全部出现再计数，避免把半截日志误判为回归。
$settleDeadline = (Get-Date).AddSeconds(12)
while ((Get-Date) -lt $settleDeadline) {
    if (((Get-Count '\[挂点\] 已挂载') -ge $meta.ExpectedMounted) -and ((Get-Count '\[A11yHost\] 契约已填满') -ge 1)) { break }
    Start-Sleep -Milliseconds 300
}
Start-Sleep -Seconds 12
$script:proc.Refresh()
$script:hwnd = $script:proc.MainWindowHandle
if ($script:hwnd -eq 0) { throw '游戏窗口句柄为 0' }
$errorPattern = '\[Error\s*:|\[A11y错误\]|Exception|Ambiguous match|挂载失败|解析目标时出错|\[Hook\].*出错'

# T01 load / mounts / contract
$mounted = Get-Count '\[挂点\] 已挂载'
$skipped = Get-Count '\[挂点\] 当前游戏无此方法，跳过'
$contractOk = (Get-Count '\[A11yHost\] 契约已填满') -ge 1
$loadErrors = Get-Count $errorPattern
Add-Case 'T01' '加载与挂点' (($mounted -eq $meta.ExpectedMounted) -and ($skipped -eq $meta.ExpectedSkipped) -and $contractOk -and ($loadErrors -eq 0)) ("mounted=$mounted expected=$($meta.ExpectedMounted); skipped=$skipped expected=$($meta.ExpectedSkipped); contract=$contractOk; errors=$loadErrors; pid=$($script:proc.Id) hwnd=$script:hwnd")

# T02 title focus tour
$firstFocus = $env:TEMP + '\lovestory-title-' + [guid]::NewGuid().ToString('N') + '.txt'
if (-not $SkipTitleTour) {
    $f0 = Get-Count '\[界面\] 焦点变化'
    $firstOk = $false
    for ($probe = 1; $probe -le 8 -and -not $firstOk; $probe++) {
        Send-Tab
        # 初始标题动画/刷盘可能较慢；等待 10 秒仍无事件才重发一次。
        $firstOk = Wait-CountAbove '\[界面\] 焦点变化' $f0 10
    }
    $tourPass = $false
    $safety = 0
    while ($firstOk -and $safety -lt 24) {
        $safety++
        if ($safety -gt 1) {
            # 每次只发一次 Tab，等到日志真实增加后才发下一次；不因刷盘延迟连发。
            Send-Tab
            $got = Wait-CountAbove '\[界面\] 焦点变化' $f0 8
            if (-not $got) { break }
        }
        $last = Get-LastLine '\[界面\] 焦点变化'
        $name = if ($last -match '控件=([^，]+)') { $Matches[1] } else { '' }
        $f0 = Get-Count '\[界面\] 焦点变化'
        if ($tourPass -and $name -eq 'StartGame') { break }
        if ($name -eq 'StartGame') { $tourPass = $true }
    }
    $diagLines = @(Get-Content $log -Encoding UTF8 | Where-Object { $_ -match '\[界面\] 焦点变化' })
    $tour = @()
    foreach ($line in $diagLines) {
        $n = if ($line -match '控件=([^，]+)') { $Matches[1] } else { '?' }
        $l = if ($line -match '播报字数=(\d+)') { [int]$Matches[1] } else { 0 }
        $tour += [ordered]@{ control = $n; speechLength = $l }
    }
    $labelled = @($tour | Where-Object { $_.speechLength -gt 2 }).Count
    $returned = ($tour.Count -ge 2) -and ($tour[0].control -eq 'StartGame') -and ($tour[-1].control -eq 'StartGame')
    Add-Case 'T02' '标题 Tab 焦点遍历' ($returned) ("events=$($tour.Count); first=$($tour[0].control); last=$($tour[-1].control); controls=" + (($tour | ForEach-Object { "$($_.control)[$($_.speechLength)]" }) -join ', '))
    Add-Case 'T03' '标题控件标签覆盖率' ($tour.Count -gt 0 -and $labelled -eq $tour.Count) ("labelled(speechLength>2)=$labelled/$($tour.Count)")
    $tourJson = $tour
} else {
    $tourJson = @()
}

# T04 Enter starts game (ML2.5 首次启动先进入多页《用户协议》纯按钮面板；逐页读按钮后进入正文)
$textBefore = Get-Count '\[Utage\] 正文事件'
$preludeBefore = Get-Count '选项焦点已交给'
$preludeChoices = 0
$preludeRightSeen = $false
$started = $false
Send-Enter
for ($step = 0; $step -le 79; $step++) {
    $deadline = (Get-Date).AddSeconds(22)
    while ((Get-Date) -lt $deadline) {
        if (-not (Get-Process -Id $script:proc.Id -ErrorAction SilentlyContinue)) { break }
        if ((Get-Count '\[Utage\] 正文事件') -gt $textBefore) { $started = $true; break }
        if ((Get-Count '选项焦点已交给') -gt $preludeBefore) { break }
        Start-Sleep -Milliseconds 250
    }
    if ($started) { break }
    if ((Get-Count '选项焦点已交给') -gt $preludeBefore) {
        $preludeBefore = Get-Count '选项焦点已交给'
        $preludeChoices++
        Start-Sleep -Milliseconds 500
        $lastAssign = Get-LastLine '选项焦点已交给'
        $buttonCount = 0
        if ($lastAssign -match '共 (\d+) 项') { $buttonCount = [int]$Matches[1] }
        if ($buttonCount -eq 2) {
            # 多页用户协议的阅读顺序：第 2 项 YHXY_DOWN 是“下一页”，首项 YHXY_UP 是“上一页”。
            # 每页新焦点默认在第 1 项；先右移到 YHXY_DOWN 并核对控件名，再 Enter，避免在页间来回。
            $fb = Get-Count '\[界面\] 焦点变化'
            Send-Right
            $moved = Wait-CountAbove '\[界面\] 焦点变化' $fb 4
            Start-Sleep -Milliseconds 250
            $lastFocus = Get-LastLine '\[界面\] 焦点变化'
            $focusName = if ($lastFocus -match '控件=([^，]+)') { $Matches[1] } else { '' }
            if ($moved -and ($focusName -match '^YHXY_DOWN')) {
                $preludeRightSeen = $true
                Send-Enter
            } else {
                break
            }
        } else {
            Start-Sleep -Milliseconds 300
            Send-Enter
        }
        continue
    }
    break
}
$texts = Get-Count '\[Utage\] 正文事件'
Add-Case 'T04' 'Enter 从标题进入正文' ($started -and $texts -gt $textBefore) ("正文事件 $textBefore -> $texts; preludeChoices=$preludeChoices; preludeRightSeen=$preludeRightSeen; speech=$(Get-Count '\[Speech\]')")
if ($preludeChoices -gt 0) {
    Add-Case 'T04b' '协议按钮标签可辨识' ($preludeRightSeen -and ((Get-Count '下一頁|下一页，按钮|上一页，按钮') -ge 1)) ("preludeChoices=$preludeChoices; rightArrowSawYHXY_DOWN=$preludeRightSeen; verifiedPageLabels=$(Get-Count '下一頁|下一页，按钮|上一页，按钮')")
}

$passForChoice = $started
if ($passForChoice) {
    # T05 adaptive fast-forward to first choice
    $t0 = Get-Date
    $choice0 = Get-Count '\[Utage\] 选项出现'
    $found = $false
    $phases = 0
    for ($phase = 1; $phase -le 12 -and -not $found -and ((Get-Date) - $t0).TotalSeconds -lt $MaxChoiceWaitSeconds; $phase++) {
        $phases = $phase
        Send-CtrlDown
        $last = $texts
        $lastChange = Get-Date
        $phaseStart = Get-Date
        while (((Get-Date) - $phaseStart).TotalSeconds -lt 30) {
            Start-Sleep -Milliseconds 250
            if (-not (Get-Process -Id $script:proc.Id -ErrorAction SilentlyContinue)) { break }
            $nt = Get-Count '\[Utage\] 正文事件'
            $nc = Get-Count '\[Utage\] 选项出现'
            if ($nc -gt $choice0) { $found = $true; break }
            if ($nt -gt $last) { $last = $nt; $lastChange = Get-Date }
            if (((Get-Date) - $lastChange).TotalSeconds -gt 2.5) { break }
        }
        Send-CtrlUp
        $texts = $last
        if ($found) { break }
        Send-Enter
        $changed = $false
        $d = (Get-Date).AddSeconds(8)
        while ((Get-Date) -lt $d) {
            Start-Sleep -Milliseconds 250
            $nt = Get-Count '\[Utage\] 正文事件'
            $nc = Get-Count '\[Utage\] 选项出现'
            if ($nc -gt $choice0) { $found = $true; break }
            if ($nt -gt $texts) { $texts = $nt; $changed = $true; break }
        }
    }
    Add-Case 'T05' 'Ctrl 快进到达选项' $found ("found=$found; phases=$phases; 正文事件=$((Get-Count '\[Utage\] 正文事件')); speech=$(Get-Count '\[Speech\]'); elapsed=$([math]::Round(((Get-Date)-$t0).TotalSeconds,1))s")

    if ($found) {
        Start-Sleep -Milliseconds 700
        $optEvents = Get-Count '\[Utage\] 选项出现'
        $explicit = Get-Count '选项显式导航已限定'
        $assigned = Get-Count '选项焦点已交给'
        Add-Case 'T06' '选项播报与焦点交给游戏' (($optEvents -ge 1) -and ($explicit -ge 1) -and ($assigned -ge 1)) ("optionEvents=$optEvents; explicitNavigation=$explicit; focusAssigned=$assigned")

        $fBefore = Get-Count '\[界面\] 焦点变化'
        Send-Right
        $moved = Wait-CountAbove '\[界面\] 焦点变化' $fBefore 5
        $focusRight = Get-LastLine '\[界面\] 焦点变化'
        $rightName = if ($focusRight -match '控件=([^，]+)') { $Matches[1] } else { '' }
        $rightLen = if ($focusRight -match '播报字数=(\d+)') { [int]$Matches[1] } else { 0 }
        $rightOk = $moved -and ($focusRight -notmatch 'BackLogButton') -and ($rightName -notmatch '^StartGame$') -and ($rightLen -gt 2)
        Add-Case 'T07' '选项方向键不泄漏且逐项播报' $rightOk ("focusDelta=$((Get-Count '\[界面\] 焦点变化')-$fBefore); control=$rightName; speechLength=$rightLen")

        $textBeforeConfirm = Get-Count '\[Utage\] 正文事件'
        $closeBefore = Get-Count '选项关闭'
        Send-Enter
        $resumed = Wait-CountAbove '\[Utage\] 正文事件' $textBeforeConfirm 18
        $closed = (Get-Count '选项关闭') -gt $closeBefore
        # 行为断言以“正文确实继续”为准；选项关闭诊断只在 currentSelected 仍指向该组时打印（ML1 有，ML2 可能为空）。
        Add-Case 'T08' 'Enter 确认选项并继续正文' ($resumed) ("正文事件 $textBeforeConfirm -> $((Get-Count '\[Utage\] 正文事件')); choiceClosedLog=$closed")
    }
}

$errCount = Get-Count $errorPattern
Add-Case 'T09' '运行期无错误日志' ($errCount -eq 0) ("errorLines=$errCount")

$allPass = (@($cases | Where-Object { -not $_.pass }).Count -eq 0)
$result = [ordered]@{
    schemaVersion = 1
    expLabel = $expLabel
    version = $version
    title = $Title
    titleName = $meta.Name
    deployedDllSha256 = $deployedHash
    testedAt = (Get-Date).ToString('o')
    pass = $allPass
    cases = $cases
    titleTour = @($tourJson)
    counters = [ordered]@{
        mounted = $mounted; skipped = $skipped
        dialogueEvents = (Get-Count '\[Utage\] 正文事件')
        optionEvents = (Get-Count '\[Utage\] 选项出现')
        speechLines = (Get-Count '\[Speech\]')
        readLines = (Get-Count '\[朗读\]')
        focusEvents = (Get-Count '\[界面\] 焦点变化')
        errors = $errCount
    }
}
$outDir = Join-Path $ProjectRoot "tests\e2e\results\$expLabel"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $outDir "$Title.json") -Encoding UTF8
Get-Process -Name $processName -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Write-Output ("RESULT " + $(if ($allPass) { 'PASS' } else { 'FAIL' }) + " exp=$expLabel title=$Title resultFile=" + (Join-Path $outDir "$Title.json"))
if (-not $allPass) { exit 1 }

#Requires -Version 5.1
<#
    提交前安全闸门：
      1. 确认暂存区里没有任何游戏版权内容、第三方二进制或构建/日志产物；
      2. 确认暂存的 .ps1 都带 UTF-8 BOM；
      3. 确认暂存区没有常见凭据字样（GitHub token / 私钥 / 明文密码赋值）。

    背景一：本项目的分析产物（反编译代码、提取文本、原始游戏日志）属于游戏
    著作权人的资产，一旦提交并推送即构成再分发。构建输出、快照 DLL、
    Forge 工作区、原始测试日志等只留在本机，不应进入版本库。

    背景二：Windows PowerShell 5.1 读取**无 BOM** 的 .ps1 时按系统 ANSI
    代码页（这里是 GBK）解码，中文注释会变乱码并直接导致语法错误。
    而不少编辑器/工具保存 UTF-8 时不写 BOM。所以在这里挡住。

    用法：
        .\tools\check-staged.ps1          # 先 git add，再检查
        git commit ...                    # 通过后再提交
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    # core.quotepath=false：否则 git 会把中文文件名输出成 \345\215\270 这样的
    # 八进制转义，反斜杠在 Windows 路径里非法，GetExtension 会直接抛异常
    $staged = @(git -c core.quotepath=false diff --cached --name-only)
    if ($staged.Count -eq 0) {
        Write-Host "暂存区为空，没有要检查的内容。" -ForegroundColor Yellow
        exit 0
    }

    # 禁止出现的路径片段（相对仓库根，匹配任意层级的前缀形式）
    $forbidden = @(
        '/ws/',
        '/logs/',
        '/snapshots/',
        '/build/',
        '/dist/',
        '/tuning/',
        '/_tmp/',
        '/decompiled/',
        '/extracted/',
        '/textassets/',
        '/obj/',
        '/bin/',
        '/verify/',
        'REPORT.md'
    )
    # 禁止出现的文件扩展名（游戏资源、第三方二进制、构建产物）
    $forbiddenExt = @(
        '.dll', '.zip', '.exe', '.pdb', '.nupkg',
        '.png', '.jpg', '.jpeg', '.webp', '.bmp',
        '.mp3', '.ogg', '.wav', '.m4a', '.mp4', '.webm',
        '.ttf', '.otf', '.woff', '.woff2'
    )

    $violations = @()
    foreach ($f in $staged) {
        $norm = '/' + ($f -replace '\\', '/')
        foreach ($bad in $forbidden) {
            if ($norm -like "*$bad*") { $violations += "$f   (命中禁用路径: $bad)"; break }
        }
        try { $ext = [System.IO.Path]::GetExtension($f).ToLowerInvariant() } catch { $ext = "" }
        if ($forbiddenExt -contains $ext) { $violations += "$f   (禁用扩展名: $ext)" }
    }

    # .ps1 必须带 UTF-8 BOM，否则 PowerShell 5.1 按 GBK 读，中文直接炸
    # 这里必须用绝对路径：[System.IO.File] 用的是 .NET 当前目录，
    # Push-Location 只改 PowerShell 的位置，两者不是一回事。
    $noBom = @()
    foreach ($f in $staged) {
        if ([System.IO.Path]::GetExtension($f).ToLowerInvariant() -ne '.ps1') { continue }
        $abs = Join-Path $root $f
        if (-not (Test-Path -LiteralPath $abs)) { continue }   # 已删除的文件跳过
        $bytes = [System.IO.File]::ReadAllBytes($abs)
        $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        if (-not $hasBom) { $noBom += $f }
    }

    # 常见凭据字样（只扫新增行；避免误报历史/文档里的说明词）
    $secretHits = @()
    $secretPatterns = @(
        'ghp_[A-Za-z0-9]{20,}',
        'github_pat_[A-Za-z0-9_]{20,}',
        '-----BEGIN [A-Z ]*PRIVATE KEY-----',
        'AKIA[0-9A-Z]{16}',
        'xox[baprs]-[A-Za-z0-9-]{10,}'
    )
    $diff = @(git -c core.quotepath=false diff --cached -U0 --no-color -- . ':(exclude)*.md' ':(exclude)*.txt')
    foreach ($line in $diff) {
        if ($line -notmatch '^\+' -or $line -match '^\+\+\+') { continue }
        foreach ($p in $secretPatterns) {
            if ($line -match $p) { $secretHits += "疑似凭据：$($line.Substring(0, [Math]::Min(120, $line.Length)))" }
        }
    }

    Write-Host "暂存文件数: $($staged.Count)" -ForegroundColor Gray
    if ($violations.Count -gt 0) {
        Write-Host "`n禁止提交以下内容：" -ForegroundColor Red
        $violations | Sort-Object -Unique | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
        Write-Host "`n这些是游戏版权内容、第三方二进制或构建/日志产物，入库并推送等于再分发或污染仓库。" -ForegroundColor Red
        Write-Host "请修正 .gitignore / 暂存区后重试。" -ForegroundColor Red
        exit 1
    }

    if ($noBom.Count -gt 0) {
        Write-Host "`n以下 .ps1 缺少 UTF-8 BOM：" -ForegroundColor Red
        $noBom | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
        Write-Host "`nWindows PowerShell 5.1 会把无 BOM 的文件按 GBK 解码，中文注释变乱码并直接语法错误。补 BOM：" -ForegroundColor Red
        Write-Host '  $b=[IO.File]::ReadAllBytes($f); [IO.File]::WriteAllBytes($f, [byte[]](0xEF,0xBB,0xBF)+$b)' -ForegroundColor DarkGray
        exit 1
    }

    if ($secretHits.Count -gt 0) {
        Write-Host "`n疑似凭据被暂存：" -ForegroundColor Red
        $secretHits | Sort-Object -Unique | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
        Write-Host "请移除凭据并轮换泄露的 token。" -ForegroundColor Red
        exit 1
    }

    Write-Host "通过：暂存区没有版权内容/二进制/构建产物/明显凭据，.ps1 的 BOM 也都在。" -ForegroundColor Green
    exit 0
} finally { Pop-Location }

<#
.SYNOPSIS
    Antigravity 登录问题 —— 只读诊断。

.DESCRIPTION
    检查：代理端口是否在监听、language_server.exe 的连接是否走代理、
    日志里的错误特征与出现时间，最后逐条给出"下一步该做什么"。

    本脚本不修改任何配置、不写注册表、不结束进程。

.PARAMETER ProxyPort
    本地代理端口。不填则自动在常见端口里探测。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1
    powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1 -ProxyPort 7897
#>
[CmdletBinding()]
param(
    [int]$ProxyPort = 0
)

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$Candidates = @(7897, 7890, 7891, 7898, 10808, 10809, 1080, 2080, 8080)
$script:notes = New-Object System.Collections.Generic.List[string]

function Write-Section($t) {
    Write-Host ""
    Write-Host ("=" * 62) -ForegroundColor DarkGray
    Write-Host "  $t" -ForegroundColor Cyan
    Write-Host ("=" * 62) -ForegroundColor DarkGray
}

function Add-Note($level, $text) {
    $script:notes.Add([pscustomobject]@{ Level = $level; Text = $text })
}

# ---------------------------------------------------------------- 1. 安装目录
Write-Section "1. 安装与进程"

$installDir = $null
foreach ($p in @(
    (Join-Path $env:LOCALAPPDATA 'Programs\antigravity'),
    (Join-Path $env:ProgramFiles 'Antigravity'),
    (Join-Path ${env:ProgramFiles(x86)} 'Antigravity')
)) {
    if ($p -and (Test-Path (Join-Path $p 'Antigravity.exe'))) { $installDir = $p; break }
}
if (-not $installDir) {
    $proc = Get-Process Antigravity -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($proc -and $proc.Path) { $installDir = Split-Path $proc.Path -Parent }
}

if ($installDir) {
    Write-Host "  安装目录 : $installDir"
    $verFile = Join-Path $installDir 'resources\app-update.yml'
    $lsExe   = Join-Path $installDir 'resources\bin\language_server.exe'
    Write-Host ("  语言服务 : " + $(if (Test-Path $lsExe) { "存在 ($([math]::Round((Get-Item $lsExe).Length/1MB,1)) MB)" } else { "未找到" }))
    $asar = Join-Path $installDir 'resources\app.asar'
    if (Test-Path $asar) {
        $bak = Test-Path (Join-Path $installDir 'resources\app.asar.bak')
        Write-Host ("  app.asar : " + $([math]::Round((Get-Item $asar).Length/1MB,2)) + " MB" + $(if ($bak) { "  （检测到 .bak 备份，说明装过汉化）" } else { "" }))
    }
} else {
    Write-Host "  [x] 未找到 Antigravity 安装目录" -ForegroundColor Red
    Add-Note 'ERR' "未找到安装目录，请用 -InstallDir 手动指定或确认已安装。"
}

$procs = Get-Process Antigravity -ErrorAction SilentlyContinue
Write-Host ("  Antigravity 进程数 : " + @($procs).Count)

$ls = Get-Process language_server -ErrorAction SilentlyContinue
Write-Host ("  language_server : " + $(if ($ls) { "PID " + ($ls.Id -join ',') } else { "未运行" }))

# ---------------------------------------------------------------- 2. 代理端口
Write-Section "2. 本地代理"

$listening = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
    Where-Object { $Candidates -contains $_.LocalPort } |
    Select-Object LocalPort, OwningProcess -Unique

if (-not $listening) {
    Write-Host "  [x] 常见代理端口均未监听" -ForegroundColor Red
    Write-Host "      候选: $($Candidates -join ', ')"
    Add-Note 'ERR' "代理软件没有在本机监听任何常见端口。请先启动代理客户端，确认其 HTTP/混合端口。"
} else {
    foreach ($l in $listening) {
        $pn = (Get-Process -Id $l.OwningProcess -ErrorAction SilentlyContinue).ProcessName
        Write-Host ("  端口 {0}  监听中  ← {1} (PID {2})" -f $l.LocalPort, $pn, $l.OwningProcess) -ForegroundColor Green
    }
    if (-not $ProxyPort) {
        $ProxyPort = ($listening | Select-Object -First 1).LocalPort
    }
    Write-Host "  将使用端口 : $ProxyPort"
}

# 系统代理（仅供参考，language_server 不读它）
$ie = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
if ($ie) {
    Write-Host ("  系统代理   : ProxyEnable={0} ProxyServer={1}" -f $ie.ProxyEnable, $ie.ProxyServer) -ForegroundColor DarkGray
    if ($ie.ProxyEnable -eq 1) {
        Write-Host "               （注意：language_server.exe 不读系统代理，仅环境变量对它有效）" -ForegroundColor Yellow
    }
}

# ---------------------------------------------------------------- 3. 环境变量
Write-Section "3. 代理环境变量（用户级）"

$envKeys = @('HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','NO_PROXY','http_proxy','https_proxy')
$anyEnv = $false
foreach ($k in $envKeys) {
    $v = [Environment]::GetEnvironmentVariable($k, 'User')
    if ($v) {
        $anyEnv = $true
        $bad = $v -match '^"|"$'
        Write-Host ("  {0,-12} = {1}" -f $k, $v) -ForegroundColor $(if ($bad) { 'Red' } else { 'Green' })
        if ($bad) {
            Write-Host "               ^ 值带了引号，Go 的 URL 解析会失败，请重设" -ForegroundColor Red
            Add-Note 'ERR' "环境变量 $k 的值包含引号，会让 Go 的代理解析失败。"
        }
    }
}
if (-not $anyEnv) {
    Write-Host "  [x] 未设置任何代理环境变量" -ForegroundColor Red
    Add-Note 'ERR' "没有代理环境变量。language_server.exe 会直连 Google，必然超时。→ 方案 A"
}
if ($envKeys | Where-Object { [Environment]::GetEnvironmentVariable($_, 'User') } | Where-Object { $_ -match 'NO_PROXY' }) {
    $np = [Environment]::GetEnvironmentVariable('NO_PROXY', 'User')
    if ($np -and $np -notmatch '127\.0\.0\.1') {
        Write-Host "  [!] NO_PROXY 未包含 127.0.0.1，登录回环回调可能被代理拦掉" -ForegroundColor Yellow
        Add-Note 'WARN' "NO_PROXY 未放行 127.0.0.1，登录可能卡在等回调。"
    }
}

# ---------------------------------------------------------------- 4. 连接走向
Write-Section "4. language_server 的连接走向"

if ($ls -and $ProxyPort) {
    $conns = Get-NetTCPConnection -OwningProcess $ls.Id -ErrorAction SilentlyContinue
    $viaProxy = @($conns | Where-Object { $_.RemotePort -eq $ProxyPort -and $_.State -eq 'Established' })
    $direct   = @($conns | Where-Object { $_.RemotePort -eq 443 -and $_.RemoteAddress -notmatch '^(127\.|::1)' })

    Write-Host ("  经代理 ({0}) 的连接 : {1}" -f $ProxyPort, $viaProxy.Count) -ForegroundColor $(if ($viaProxy.Count -gt 0) { 'Green' } else { 'Red' })
    Write-Host ("  直连 443 的连接     : {0}" -f $direct.Count) -ForegroundColor $(if ($direct.Count -gt 0) { 'Red' } else { 'Green' })

    if ($viaProxy.Count -gt 0) {
        Add-Note 'OK' "language_server 已经在走本地代理（$($viaProxy.Count) 条连接）。网络层这一关是通的。"
    } elseif ($direct.Count -gt 0) {
        Add-Note 'ERR' "language_server 存在直连 443 的连接，说明部分请求没走代理。"
    } else {
        Add-Note 'WARN' "language_server 当前没有外连（可能尚未登录或处于空闲）。请点一次登录后再跑本脚本。"
    }
} else {
    Write-Host "  跳过：language_server 未运行或无可用代理端口"
    Add-Note 'WARN' "language_server 未运行，无法判断连接走向。先启动 Antigravity 并点一次登录。"
}

# ---------------------------------------------------------------- 5. 日志特征
Write-Section "5. 日志特征"

$logDir = Join-Path $env:APPDATA 'Antigravity\logs'
$lsLog  = Join-Path $logDir 'language_server.log'
$mainLog = Join-Path $logDir 'main.log'

if (-not (Test-Path $lsLog)) {
    Write-Host "  [x] 找不到 $lsLog" -ForegroundColor Red
} else {
    $info = Get-Item $lsLog
    Write-Host ("  文件 : {0}" -f $lsLog)
    Write-Host ("  大小 : {0:N0} 字节   最后写入 : {1}" -f $info.Length, $info.LastWriteTime)

    $patterns = [ordered]@{
        'dial tcp 直连超时'      = 'dial tcp.*i/o timeout'
        '连接被重置(EOF)'        = 'userinfo": EOF'
        '账号需要验证'           = 'failure_kind=ineligible'
        '地区不支持'             = 'Detected location:'
        '拿到 token'             = 'has_token=true'
        '回调已收到'             = 'callback_received'
        '授权码已换 token'       = 'code_exchanged'
        '资格判定失败'           = 'reason=ineligible'
        '模型列表已请求'         = 'fetchAvailableModels'
    }

    foreach ($k in $patterns.Keys) {
        $hit = Select-String -Path $lsLog -Pattern $patterns[$k] -AllMatches -ErrorAction SilentlyContinue
        if ($hit) {
            $last = ($hit | Select-Object -Last 1)
            $n = @($hit).Count
            $color = switch -Wildcard ($k) {
                '*超时*'      { 'Red' }
                '*不支持*'    { 'Red' }
                '*失败*'      { 'Red' }
                '*重置*'      { 'Red' }
                '*token*'     { 'Green' }
                '*回调*'      { 'Green' }
                '*模型*'      { 'Green' }
                default       { 'Gray' }
            }
            Write-Host ("  {0,-22} 共 {1} 次" -f $k, $n) -ForegroundColor $color
            $line = $last.Line -replace '^ERROR: logging before google\.Init: ', ''
            if ($line.Length -gt 140) { $line = $line.Substring(0, 140) + '...' }
            Write-Host ("        ↳ " + $line) -ForegroundColor DarkGray
        }
    }

    # 结论
    $hasTimeout   = (Select-String -Path $lsLog -Pattern 'dial tcp.*i/o timeout' -Quiet)
    $hasInelig    = (Select-String -Path $lsLog -Pattern 'reason=ineligible' -Quiet)
    $hasToken     = (Select-String -Path $lsLog -Pattern 'has_token=true' -Quiet)
    $hasLocation  = (Select-String -Path $lsLog -Pattern 'Detected location:' -Quiet)

    if ($hasTimeout) {
        Add-Note 'ERR' "存在直连超时，网络层未修好 → 方案 A（环境变量注入 + 重启客户端）。"
    }
    if ($hasToken -and $hasInelig) {
        Add-Note 'ERR' "token 已拿到但资格判定失败：这不是网络问题 → 方案 B（走 Cloud Shell 验证入口）+ 方案 C（开启 2SV）。"
    }
    if ($hasLocation) {
        Add-Note 'WARN' "出现地区判定（Detected location）。若为受限地区，需换干净的住宅/ISP 出口，或改用支持地区的账号。"
    }
    if ($hasToken -and -not $hasInelig -and -not $hasTimeout) {
        Add-Note 'OK' "已拿到 token 且无超时/无资格失败 —— 应可正常使用。若界面仍异常，看 main.log。"
    }
}

if (Test-Path $mainLog) {
    $m = Get-Item $mainLog
    Write-Host ("  main.log : {0:N0} 字节   最后写入 : {1}" -f $m.Length, $m.LastWriteTime)
}

# ---------------------------------------------------------------- 6. 结论
Write-Section "6. 结论与下一步"

if ($script:notes.Count -eq 0) {
    Write-Host "  无异常项。" -ForegroundColor Green
} else {
    $i = 1
    foreach ($n in $script:notes) {
        $color = switch ($n.Level) { 'OK' { 'Green' } 'ERR' { 'Red' } 'WARN' { 'Yellow' } default { 'Gray' } }
        $tag   = switch ($n.Level) { 'OK' { '[OK]  ' } 'ERR' { '[!!]  ' } 'WARN' { '[! ]  ' } default { '[..]  ' } }
        Write-Host ("  {0}{1}. {2}" -f $tag, $i, $n.Text) -ForegroundColor $color
        $i++
    }
}

Write-Host ""
Write-Host "  参考文档：README.md 第 4/5/6 节" -ForegroundColor DarkGray
Write-Host ""

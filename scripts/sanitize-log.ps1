<#
.SYNOPSIS
    把 Antigravity 日志里的隐私信息替换成占位符，便于公开发布。

.DESCRIPTION
    处理项：邮箱、OAuth 令牌、Trace ID、用户目录、内网 IP、主机名。
    处理完成后仍建议人工检查一遍 —— 正则无法覆盖所有情况。

.PARAMETER InFile
    输入日志路径。默认取 %APPDATA%\Antigravity\logs\language_server.log

.PARAMETER OutFile
    输出路径。默认在输入文件同目录生成 *.sanitized.log

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/sanitize-log.ps1
    powershell -ExecutionPolicy Bypass -File scripts/sanitize-log.ps1 -InFile .\a.log -OutFile .\a.safe.log
#>
[CmdletBinding()]
param(
    [string]$InFile  = (Join-Path $env:APPDATA 'Antigravity\logs\language_server.log'),
    [string]$OutFile = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

if (-not (Test-Path $InFile)) {
    Write-Host "找不到输入文件: $InFile" -ForegroundColor Red
    exit 1
}

if (-not $OutFile) {
    $dir  = Split-Path $InFile -Parent
    $name = [IO.Path]::GetFileNameWithoutExtension($InFile)
    $OutFile = Join-Path $dir "$name.sanitized.log"
}

Write-Host ""
Write-Host "日志脱敏" -ForegroundColor Cyan
Write-Host ("  in  : {0}" -f $InFile)
Write-Host ("  out : {0}" -f $OutFile)
Write-Host ""

$text  = Get-Content -Path $InFile -Raw
$stats = [ordered]@{}

function Apply-Rule($label, $pattern, $replacement) {
    $script:text = [regex]::Replace($script:text, $pattern, $replacement)
}

$before = $text

# 1. 邮箱
Apply-Rule 'email' '[\w.+-]+@[\w-]+\.[\w.-]+' '<EMAIL>'

# 2. Bearer token / access_token / refresh_token / id_token
Apply-Rule 'bearer' '(?i)(Bearer\s+)[A-Za-z0-9\-_\.=]{16,}' '$1<TOKEN>'
Apply-Rule 'token'  '(?i)((?:access_token|refresh_token|id_token|code_verifier|client_secret)\s*[=:]\s*")[^"]{8,}"' '$1<TOKEN>"'
Apply-Rule 'longb64' '(?<![A-Za-z0-9])[A-Za-z0-9_\-]{60,}\.[A-Za-z0-9_\-]{40,}\.[A-Za-z0-9_\-]{20,}' '<JWT>'

# 3. Trace / 请求 ID
Apply-Rule 'trace' '(?i)(Trace:\s*)0x[0-9a-f]+' '$1<TRACE>'
Apply-Rule 'uuid'  '(?i)(?<![0-9a-f])[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}(?![0-9a-f])' '<UUID>'

# 4. 用户目录
Apply-Rule 'userdir' '(?i)([A-Z]:\\Users\\)[^\\\r\n"]+' '$1<USER>'

# 5. 内网 IP（保留 Google 等公网地址）
Apply-Rule 'lan-10'    '\b10\.\d{1,3}\.\d{1,3}\.\d{1,3}\b' '<LAN_IP>'
Apply-Rule 'lan-192'   '\b192\.168\.\d{1,3}\.\d{1,3}\b' '<LAN_IP>'
Apply-Rule 'lan-172'   '\b172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}\b' '<LAN_IP>'

# 6. 主机名 / 设备名
if ($env:COMPUTERNAME) {
    Apply-Rule 'host' ([regex]::Escape($env:COMPUTERNAME)) '<HOSTNAME>'
}
if ($env:USERNAME) {
    Apply-Rule 'user' ([regex]::Escape($env:USERNAME)) '<USERNAME>'
}

Set-Content -Path $OutFile -Value $text -Encoding UTF8

$changed = ($before -ne $text)
Write-Host ("  已写入 : {0}" -f $OutFile)
Write-Host ("  有改动 : {0}" -f $changed) -ForegroundColor $(if ($changed) { 'Green' } else { 'DarkGray' })
Write-Host ""
Write-Host "提醒：" -ForegroundColor Yellow
Write-Host "  · 仍需人工检查一遍（尤其是代理节点名、机场域名、Cloud 项目 ID）"
Write-Host "  · 二维码截图含一次性验证链接，公开发布前请打码"
Write-Host ""

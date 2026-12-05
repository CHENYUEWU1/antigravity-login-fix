<#
.SYNOPSIS
    为 Antigravity 设置用户级代理环境变量。

.DESCRIPTION
    Antigravity 的核心进程 language_server.exe 是 Go 编写的，不读取 Windows 系统代理，
    只认 HTTP_PROXY / HTTPS_PROXY / ALL_PROXY 环境变量。

    本脚本把变量写入「用户级」环境（HKCU\Environment），之后从开始菜单启动的
    Antigravity 都会继承。可随时用 clear-proxy.ps1 撤销。

.PARAMETER Port
    本地代理端口，默认 7897（Clash Verge 常用）。

.PARAMETER Host_
    代理主机，默认 127.0.0.1。

.PARAMETER NoProxy
    不走代理的地址，默认放行本地回环（登录回调必需）。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/set-proxy.ps1 -Port 7897
#>
[CmdletBinding()]
param(
    [int]$Port = 7897,
    [string]$Host_ = '127.0.0.1',
    [string]$NoProxy = '127.0.0.1,localhost,::1'
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$http  = "http://${Host_}:$Port"
$socks = "socks5://${Host_}:$Port"

Write-Host ""
Write-Host "Antigravity 代理环境变量设置" -ForegroundColor Cyan
Write-Host ("  目标 : {0}" -f $http)
Write-Host ("  放行 : {0}" -f $NoProxy)
Write-Host ""

# 端口连通性预检
$ok = $false
try {
    $c = New-Object System.Net.Sockets.TcpClient
    $iar = $c.BeginConnect($Host_, $Port, $null, $null)
    $ok = $iar.AsyncWaitHandle.WaitOne(1500)
    if ($ok) { $c.EndConnect($iar) }
    $c.Close()
} catch { $ok = $false }

if (-not $ok) {
    Write-Host ("  [!] ${Host_}:$Port 当前没有响应。请确认代理客户端已启动、端口填对了。") -ForegroundColor Yellow
    Write-Host "      仍要继续写入吗？5 秒后自动继续（Ctrl+C 取消）..." -ForegroundColor DarkGray
    Start-Sleep -Seconds 5
} else {
    Write-Host ("  [OK] ${Host_}:$Port 可连接") -ForegroundColor Green
}

# 写入用户级环境变量（不要带引号，Go 会解析失败）
# 注意：Windows 环境变量名大小写不敏感，写 HTTP_PROXY 后进程读 http_proxy 同样能取到，
#       因此这里不再重复写小写版本（否则哈希表会报重复键）。
$vars = [ordered]@{
    'HTTP_PROXY'  = $http
    'HTTPS_PROXY' = $http
    'ALL_PROXY'   = $socks
    'NO_PROXY'    = $NoProxy
}

foreach ($k in $vars.Keys) {
    [Environment]::SetEnvironmentVariable($k, $vars[$k], 'User')
    Write-Host ("  set {0,-12} = {1}" -f $k, $vars[$k])
}

# 通知资源管理器刷新环境块（新启动的进程才能继承）
try {
    $sig = @'
[DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Auto)]
public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam,
    string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
'@
    $t = Add-Type -MemberDefinition $sig -Name NativeMethods -Namespace Win32 -PassThru
    $HWND_BROADCAST = [IntPtr]0xffff
    $WM_SETTINGCHANGE = 0x1A
    $res = [UIntPtr]::Zero
    [void]$t::SendMessageTimeout($HWND_BROADCAST, $WM_SETTINGCHANGE, [UIntPtr]::Zero,
        'Environment', 2, 3000, [ref]$res)
    Write-Host "  已广播环境变更" -ForegroundColor DarkGray
} catch {
    Write-Host "  （未能广播环境变更，注销后重新登录同样生效）" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "下一步：" -ForegroundColor Cyan
Write-Host "  1. 完全退出 Antigravity（含 language_server.exe）"
Write-Host "  2. 重新打开，点一次登录"
Write-Host "  3. 运行 scripts\diagnose.ps1 验证"
Write-Host ""
Write-Host "撤销：powershell -ExecutionPolicy Bypass -File scripts/clear-proxy.ps1" -ForegroundColor DarkGray
Write-Host ""

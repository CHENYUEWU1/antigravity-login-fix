<#
.SYNOPSIS
    清除本仓库设置的代理环境变量。

.DESCRIPTION
    删除用户级 HTTP_PROXY / HTTPS_PROXY / ALL_PROXY / NO_PROXY 等变量，
    并广播环境变更。只删除这几项，不影响其它环境变量。

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/clear-proxy.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$keys = @('HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','NO_PROXY','http_proxy','https_proxy','all_proxy','no_proxy')

Write-Host ""
Write-Host "清除代理环境变量" -ForegroundColor Cyan
Write-Host ""

$removed = 0
foreach ($k in $keys) {
    $v = [Environment]::GetEnvironmentVariable($k, 'User')
    if ($v) {
        [Environment]::SetEnvironmentVariable($k, $null, 'User')
        Write-Host ("  del {0,-12} (原值: {1})" -f $k, $v)
        $removed++
    }
}

if ($removed -eq 0) {
    Write-Host "  没有需要清除的变量。" -ForegroundColor DarkGray
}

try {
    $sig = @'
[DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Auto)]
public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam,
    string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
'@
    $t = Add-Type -MemberDefinition $sig -Name NativeMethods2 -Namespace Win32 -PassThru
    $res = [UIntPtr]::Zero
    [void]$t::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 3000, [ref]$res)
    Write-Host "  已广播环境变更" -ForegroundColor DarkGray
} catch {}

Write-Host ""
Write-Host "完成。重启 Antigravity 后生效。" -ForegroundColor Green
Write-Host ""

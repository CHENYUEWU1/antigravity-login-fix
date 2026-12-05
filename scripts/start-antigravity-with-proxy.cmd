@echo off
REM ============================================================================
REM  Antigravity 带代理启动（仅本次生效，不写注册表、不影响其它软件）
REM
REM  用法：
REM    1. 如需改端口，改下面 PROXY_PORT 一行
REM    2. 先完全退出 Antigravity（含 language_server.exe）
REM    3. 双击本文件
REM
REM  说明：Antigravity 的启动器不接受 --proxy-server 之类 Electron 参数
REM        （会报 bad option 后直接退出），所以只能通过环境变量注入。
REM ============================================================================

set "PROXY_PORT=7897"
set "PROXY_HOST=127.0.0.1"

set "HTTP_PROXY=http://%PROXY_HOST%:%PROXY_PORT%"
set "HTTPS_PROXY=http://%PROXY_HOST%:%PROXY_PORT%"
set "ALL_PROXY=socks5://%PROXY_HOST%:%PROXY_PORT%"
set "http_proxy=%HTTP_PROXY%"
set "https_proxy=%HTTPS_PROXY%"
set "NO_PROXY=127.0.0.1,localhost,::1"
set "no_proxy=%NO_PROXY%"

set "AGY_DIR=%LOCALAPPDATA%\Programs\antigravity"
if not exist "%AGY_DIR%\Antigravity.exe" (
    echo [ERROR] Antigravity.exe not found at:
    echo         %AGY_DIR%
    echo         Edit AGY_DIR in this script.
    pause
    exit /b 1
)

echo Proxy  : %HTTP_PROXY%
echo Bypass : %NO_PROXY%
echo Launching Antigravity ...
echo.

start "" "%AGY_DIR%\Antigravity.exe"

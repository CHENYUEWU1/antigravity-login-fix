# 提交日志前请先脱敏

> 这个仓库面向公开分享。贴日志求助时，`language_server.log` 里可能含隐私信息。
> 请先跑一遍脱敏，再上传。

---

## 1. 日志里可能有什么

| 类型 | 示例形态 | 风险 |
|---|---|---|
| 邮箱 / 账号 | `xxx@gmail.com`、`peopleInfo` 里的显示名 | 直接暴露身份 |
| OAuth 令牌 | `access_token=`、`Authorization: Bearer …`、长 base64 串 | 可被冒用 |
| Trace / 请求 ID | `Trace: 0x…` | 关联到你本人会话 |
| 本机路径与用户名 | `C:\Users\<名字>\AppData\…` | 暴露机器用户名 |
| 代理节点信息 | 节点名、机场域名、订阅地址 | 暴露订阅与网络环境 |
| 内网地址 | `192.168.x.x`、`10.x.x.x`、`172.16–31.x.x` | 暴露内网拓扑 |
| 设备信息 | 手机型号、安装 ID、hostname | 可用于指纹关联 |

> 注意：`172.217.x.x` 这类是 Google 的**公网**地址，脱敏时可保留（对排查有用）；
> 而 `172.16–31.x.x` 是内网段，需要打码。

---

## 2. 一键脱敏

```powershell
powershell -ExecutionPolicy Bypass -File scripts/sanitize-log.ps1 `
    -InFile  "$env:APPDATA\Antigravity\logs\language_server.log" `
    -OutFile ".\language_server.sanitized.log"
```

脚本会替换：

- 邮箱 → `<EMAIL>`
- Bearer / access_token / refresh_token 值 → `<TOKEN>`
- `Trace: 0x…` → `Trace: <TRACE>`
- `C:\Users\<任意>\` → `C:\Users\<USER>\`
- 内网 IP → `<LAN_IP>`
- 主目录下的机器名 → `<HOSTNAME>`

**仍然要人工过一眼**，脚本是正则，不可能覆盖全部。

---

## 3. 贴日志时的最小化原则

不要整份上传。只保留能说明问题的片段：

```text
✅ 建议保留：
  [auth-login] attempt=1 step=callback_received
  [auth-login] attempt=1 step=code_exchanged
  [auth-login] attempt=1 done failure_kind=ineligible
  dial tcp <PUBLIC_IP>:443: i/o timeout
  [auth-status] rpc=has_auth_token has_token=true

❌ 不要保留：
  完整 access_token
  完整 Authorization 头
  你的邮箱与账号显示名
  代理节点名 / 订阅链接 / 机场域名
  Cloud 项目 ID 与项目编号
```

---

## 4. 截图同样要处理

截图里常出现的敏感点：

- 浏览器标签标题里的账号邮箱
- 页面左侧的账号头像区（显示 `xxx@gmail.com`）
- 二维码本身（含一次性验证链接，有效期内的可被他人使用）
- 地址栏里的 `project=<项目ID>`、`TL=<长串令牌>`
- 任务栏/窗口标题里的本机用户名

建议：截图前把身份证信息区域涂黑，或只截关键控件区域。

---

## 5. 本仓库自身的承诺

- 仓库内所有日志片段均为手工改写，不含真实账号、令牌、路径、节点
- 脚本里没有硬编码任何个人目录，全部使用 `%LOCALAPPDATA%` / `$env:APPDATA%` 等环境变量
- 端口默认值 `7897` 只是社区最常见示例，不代表任何个人配置

如果你在仓库里发现残留的隐私信息，请开 Issue 指出，会立即处理。

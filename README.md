# 反重力（Antigravity）登录异常解决方案

**不是账号坏了，也不是节点不行 —— 是流量没走代理，加上验证入口给错了。**

![三层根因模型](docs/images/root-cause-layers.svg)

---

## 两个关键发现

**① `language_server.exe` 不读系统代理**

真正发请求的不是 `Antigravity.exe`，而是它拉起的 Go 进程 `language_server.exe`。你把 Windows 系统代理开得再好，这个进程照样直连 Google IP —— 这就是"浏览器能上、登录一直转圈"的原因。

**② 同一个验证，入口不同，给的方式完全不同**

![验证入口对比](docs/images/verify-entry-comparison.svg)

从 Antigravity 里点 `Verify`，只会给你"扫码 + 手机发短信"。从 Cloud Console 的 Cloud Shell 进，页面会多出一项 **「验证您的电话号码 — 使用验证码」**。只能收短信的人，卡的就是这一条。

---

## 30 秒定位

打开 `%APPDATA%\Antigravity\logs\language_server.log`，搜关键词：

| 搜到什么 | 你卡在哪 | 去做 |
|---|---|---|
| `dial tcp … i/o timeout` | 网络层 | [① 让进程走代理](#-让语言服务走代理) |
| `challenge/iap/qrcode` + 要你发短信 | 验证入口 | [② 换 Cloud Shell 入口](#-换一个验证入口) |
| `failure_kind=ineligible` 但 `has_token=true` | 验证/资格层 | 先 ②，不行再 ③ |
| `Detected location:` | 地区判定 | 换干净的住宅出口，或换账号 |
| `Unable to access Google Cloud … 2SV` | 没开两步验证 | [③ 开启两步验证](#-开启两步验证) |

> 修完一层会"冒出"下一层的报错 —— 这是进度，不是变糟。

---

## ① 让语言服务走代理

Antigravity 的启动器**拒绝** `--proxy-server` 这类参数（直接 `bad option` 退出），所以只能靠环境变量：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/set-proxy.ps1 -Port 7897
```

或手动四行：

```bat
setx HTTP_PROXY  http://127.0.0.1:7897
setx HTTPS_PROXY http://127.0.0.1:7897
setx ALL_PROXY   socks5://127.0.0.1:7897
setx NO_PROXY    127.0.0.1,localhost,::1
```

改完**完全退出** Antigravity（含 `language_server.exe`）再打开。

> `NO_PROXY` 一定要放行 `127.0.0.1`，否则登录回调被代理吞掉，会一直等。

**验证**（别只看浏览器）：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1
```

要看到 `language_server.exe` 有到 `127.0.0.1:7897` 的 ESTABLISHED 连接，且 `dial tcp` 不再新增。

---

## ② 换一个验证入口

1. 浏览器登录要修复的账号 → 打开 <https://console.cloud.google.com/>
2. 点右上角 **Cloud Shell 终端图标 `[>_]`**
3. 初始化时**会开新标签页**做验证，页面标题「验证您的信息后才能继续」
4. 在「选择一种方法进行验证」里选 **「验证您的电话号码」**
5. 填手机号 → 收 6 位码 → 提交
6. 回 Antigravity 点 **Sign in again**

Cloud Shell 首次启动要拉容器，等 30–60 秒属正常。

> ⚠️ **不要在 Antigravity 弹出的二维码页上用任何"降级"工具**。那个页面缺少会话令牌，工具必然报 `未能从二维码页面提取出 SNlM0e / Qzxixc / TL 参数`。不是工具不行，是入口错了。

更细的原理与 `ineligible` 后续排查见 [docs/verify-flow.md](docs/verify-flow.md)。

---

## ③ 开启两步验证

Google Cloud 自 2026-10-19 强制 2SV，没开的账号会被拦在 `enable-mfa` 页 —— 而 ② 依赖 Cloud Console。这是连锁前置。

<https://myaccount.google.com/signinoptions/twosv> → 添加手机号 / 认证器 / Google 提示。

> 手机端「Google 提示」在受限网络下可能点了没反应，优先用**短信或语音验证码**、**认证器 App** —— 都不需要你主动发东西。

---

## 验收

- [ ] `language_server.exe` 有到本地代理的 ESTABLISHED 连接
- [ ] `dial tcp … i/o timeout` 不再出现
- [ ] `rpc=has_auth_token has_token=true`
- [ ] `callback_received` 与 `code_exchanged` 都出现
- [ ] 不再有 `failure_kind=ineligible`
- [ ] 界面能显示模型（如 `Gemini …`），能新建会话

---

## 常见坑

| 现象 | 原因 | 处理 |
|---|---|---|
| `bad option: --proxy-server` | 启动器拒绝 Electron 参数 | 只用环境变量 |
| 设了变量仍超时 | 没重启客户端 | 退干净（含 language_server）再开 |
| 登录卡在等回调 | `NO_PROXY` 没放行 `127.0.0.1` | 补上 |
| 变量值带引号 | `setx` 把引号一起存了 | `reg query HKCU\Environment` 检查 |
| 换节点后仍 `ineligible` | 判定在账号层，不在 IP | 走 ②③，或换账号 |
| 二维码页降级必失败 | 缺少 `SNlM0e` 令牌 | 从 Cloud Shell 进 |
| 手机提示点了没反应 | 推送依赖 Google 服务 | 改短信 / 语音 / 认证器 |

---

## 脚本

| 脚本 | 作用 |
|---|---|
| `scripts/diagnose.ps1` | 只读诊断：代理端口、连接走向、日志特征，逐条给结论 |
| `scripts/set-proxy.ps1` | 写入用户级代理环境变量 |
| `scripts/clear-proxy.ps1` | 撤销 |
| `scripts/start-antigravity-with-proxy.cmd` | 仅本次生效的启动器，不写注册表 |
| `scripts/sanitize-log.ps1` | 日志脱敏（贴出来求助前先跑） |

**贴日志前请脱敏**：`sanitize-log.ps1` 会抹掉邮箱、token、`C:\Users\<名>`、内网 IP。仍要人工看一眼 —— 代理节点名、机场域名、Cloud 项目 ID 不在正则覆盖范围内。

---

## 可选：界面汉化

主界面是自绘 React Hub，`locales/zh-CN.pak` 只影响原生菜单。全中文需要社区汉化包，它会重打包 `resources/app.asar` —— **务必先备份**，客户端升级后可能要重跑一次。

推荐 [qqxpee/antigravity2-cn](https://github.com/qqxpee/antigravity2-cn)（纯 Node 脚本，适配 2.37.0+）或 [Ace2025001/antigravity-desktop-zhcn](https://github.com/Ace2025001/antigravity-desktop-zhcn)（自带运行时，带中英切换）。

---

## 来源

- [yuaotian/antigravity-proxy](https://github.com/yuaotian/antigravity-proxy) · [Wait4Rain/antigravity-2.0-no-tun-login-proxy](https://github.com/Wait4Rain/antigravity-2.0-no-tun-login-proxy) —— 进程注入与"关键进程是 language_server"的判断
- [havenicec/google-qr-sms-helper](https://github.com/havenicec/google-qr-sms-helper) —— 记录了必须从 Cloud Shell 触发验证
- [qqxpee/antigravity2-cn](https://github.com/qqxpee/antigravity2-cn) · [Ace2025001/antigravity-desktop-zhcn](https://github.com/Ace2025001/antigravity-desktop-zhcn) —— 汉化

实测环境：Windows 10/11 + Antigravity 2.38.0。

---

## 免责

仅用于修复自己的账号在自己的设备上的登录问题，不涉及绕过付费、共享账号或规避地区授权。代理软件的使用请遵守当地法律与服务条款。文中日志片段均已脱敏，不含真实账号、令牌、路径或节点信息。

MIT License · [English](README.en.md)

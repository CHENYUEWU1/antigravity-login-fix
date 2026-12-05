# 反重力（Antigravity）登录异常解决方案

> 面向中国大陆及网络受限环境的 **Google Antigravity 桌面端**登录问题排查与修复手册。
> 所有结论来自真实环境的逐层日志验证，不是"试试这个"式的玄学清单。

[English](README.en.md) · [验证环节详解](docs/verify-flow.md) · [界面汉化](docs/localization.md) · [日志脱敏](docs/privacy.md)

---

## 目录

- [1. 这个仓库解决什么](#1-这个仓库解决什么)
- [2. 先判断你卡在哪一层](#2-先判断你卡在哪一层)
- [3. 三层根因模型](#3-三层根因模型)
- [4. 方案 A：让 language_server 走代理](#4-方案-alanguage_server-走代理)
- [5. 方案 B：绕开"扫码发短信"的验证](#5-方案-b绕开扫码发短信的验证)
- [6. 方案 C：开启两步验证（2SV）](#6-方案-c开启两步验证2sv)
- [7. 方案 D：界面汉化（可选）](#7-方案-d界面汉化可选)
- [8. 诊断脚本](#8-诊断脚本)
- [9. 验收清单](#9-验收清单)
- [10. 常见坑](#10-常见坑)
- [11. 来源与致谢](#11-来源与致谢)
- [12. 免责声明](#12-免责声明)

---

## 1. 这个仓库解决什么

Antigravity 登录时会遇到下面这些表现，它们看起来都像"网络问题"，实际分属三层不同的原因：

| 表现 | 典型日志 / 界面 |
|---|---|
| 登录按钮转圈，几分钟后失败 | `dial tcp 172.217.x.x:443: i/o timeout` |
| 提示 *Further action is required* | `failure_kind=ineligible` |
| 弹出二维码，要求手机"发短信"验证 | `accounts.google.com/v3/signin/challenge/iap/qrcode` |
| 手机点了没反应 / 验证后仍然不行 | `reason=ineligible valid=false` |
| Cloud Console 打不开 | `无法访问 Google Cloud … 强制两步验证` |

**一句话结论**：浏览器能上 Google ≠ Antigravity 能上 Google。真正发请求的是 `language_server.exe`，它不读系统代理；而验证环节给错入口时，你会被塞进"必须发短信"的死路。

---

## 2. 先判断你卡在哪一层

打开日志（Windows）：

```text
%APPDATA%\Antigravity\logs\language_server.log
%APPDATA%\Antigravity\logs\main.log
```

按顺序搜这几个关键词，对上哪个就走对应章节：

```text
dial tcp                    → 网络层没走代理      → 方案 A
code_exchanged / callback   → 授权流程本身是通的   → 不是网络问题
failure_kind=ineligible     → 资格层              → 方案 B + C
challenge/iap/qrcode        → 验证入口给错了       → 方案 B
Detected location: CN       → 地区/IP 判定         → 方案 A（换干净出口）
```

> 小提示：日志会被重写（每次启动截断），建议出问题时先复制一份再操作。

---

## 3. 三层根因模型

```text
Antigravity.exe（Electron 壳，读系统代理）
   └── language_server.exe（Go 语言服务，不读系统代理）  ← 第 1 层：网络
          └── OAuth 换 token（正常）                      ← 第 2 层：验证方式
                 └── loadCodeAssist 资格判定               ← 第 3 层：账号资格
```

**第 1 层：网络**
`language_server.exe` 自己解析 DNS 后直连 Google IP，系统代理（`ProxyEnable=1`）对它无效。表现是 `dial tcp …: i/o timeout`，并且每 10–20 秒刷一次。

**第 2 层：验证方式**
授权码换 token 是成功的（`has_token=true`），但接下来 Google 会插一道"设备可信度提升（upleveling）"。从 Antigravity 内部点 Verify 得到的是 `/challenge/iap/qrcode` 页面 —— **那里只提供"扫码 + 用手机发短信"**。只能收短信、不能发国际短信的用户会死在这一步。

**第 3 层：账号资格**
`loadCodeAssist` 返回 `location=""` / `tier=""` 或 `reason=ineligible`。这可能是地区判定（`Detected location: CN`），也可能是账号没有 Code Assist 资格（无订阅 / 不在支持列表）。

三层是**依次**通过的：网络不通时，你根本看不到第 2、3 层的报错。所以修完一层会"冒出"新错误，这是正常的进度，不是变糟了。

![三层根因模型](docs/images/root-cause-layers.svg)

---

## 4. 方案 A：让 language_server 走代理

### 原理

Go 程序读 `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY` 环境变量。给 Antigravity 的父进程注入这些变量，子进程 `language_server.exe` 就会继承并把请求发给本地代理。

注意：Antigravity 的启动器**有参数白名单**，传 `--proxy-server=…` 会直接报 `bad option` 退出。所以只能走环境变量，不能走 Electron 的代理开关。

### 步骤（Windows）

**方式 1：用户级持久变量（推荐，开机后一直有效）**

```powershell
powershell -ExecutionPolicy Bypass -File scripts/set-proxy.ps1 -Port 7897
```

或手动：

```bat
setx HTTP_PROXY  http://127.0.0.1:7897
setx HTTPS_PROXY http://127.0.0.1:7897
setx ALL_PROXY   socks5://127.0.0.1:7897
setx NO_PROXY    127.0.0.1,localhost,::1
```

> `NO_PROXY` 必须放行本地地址，否则登录回调用的 `127.0.0.1` 回环端口会被代理拦掉，登录会一直等不到回调。

**方式 2：只对本次启动生效（不污染全局）**

```bat
scripts\start-antigravity-with-proxy.cmd
```

### 代理软件侧要求

| 项 | 要求 |
|---|---|
| 监听 | 本地 HTTP/混合端口（Clash 常见 `7897` / `7890`，v2rayN 常见 `10809`） |
| 协议 | HTTP 或 SOCKS5 均可；`ALL_PROXY` 可额外给 socks5 |
| 不需要 | TUN 模式、Proxifier、系统代理开关 |

### 验证（关键，别只看浏览器）

```powershell
powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1
```

看到下面两条才算真的通了：

1. `language_server.exe` 存在到 `127.0.0.1:<代理端口>` 的 **ESTABLISHED** 连接
2. 日志里 `dial tcp … i/o timeout` **不再新增**

---

## 5. 方案 B：绕开"扫码发短信"的验证

这是本仓库最重要的部分。**同样一个验证，入口不同，给你选的方式完全不同。**

![两个验证入口的对比](docs/images/verify-entry-comparison.svg)

| 入口 | 页面 | 提供的方式 | 结果 |
|---|---|---|---|
| Antigravity 内点 `Verify` / `Sign in` | `/v3/signin/challenge/iap/qrcode` | 只有「扫描二维码」，且提示"您可能需要向 Google 发送验证码" | 不能发短信 = 死路 |
| **Google Cloud Console → Cloud Shell** | `/uplevelingstep/selection` | **「验证您的电话号码 — 使用验证码」** | 收验证码即可 |

### 正确步骤

1. 浏览器登录要修复的那个 Google 账号
2. 打开 <https://console.cloud.google.com/>
   - 若被拦在「无法访问 Google Cloud / 强制两步验证」，先做[方案 C](#6-方案-c开启两步验证2sv)
3. 点右上角的 **Cloud Shell 终端图标 `[>_]`**
4. Cloud Shell 初始化时会弹出验证，页面标题通常是「验证您的信息后才能继续」
5. 在「选择一种方法进行验证」里选 **「验证您的电话号码」**
6. 填手机号 → 收 6 位验证码 → 填进去 → 完成
7. 回到 Antigravity 点 **Sign in again**

> Cloud Shell 首次启动较慢（要拉起容器），耐心等 30–60 秒。它会打开**新标签页**，不是页面内弹窗。

### 为什么必须走 Cloud Shell

`uplevelingstep/selection` 是 Google 的"验证方式选择页"，它天然包含手机号验证这一项。而 Antigravity 直接触发的二维码页是另一条链路，`continue` 参数带多层嵌套重定向，只会把你按在"扫码发短信"上。

**所以：不要在 Antigravity 弹出的二维码页上点任何"降级/绕过"工具**，那个页面缺少必要的会话令牌，工具必然失败（典型报错：`未能从二维码页面提取出 SNlM0e / Qzxixc / TL 参数`）。

---

## 6. 方案 C：开启两步验证（2SV）

### 为什么必须做

Google Cloud 自 2026-10-19 起强制两步验证。没开 2SV 的账号会被 Cloud Console 直接拦在 `enable-mfa` 页面 —— 而**方案 B 依赖 Cloud Console**。这是一个连锁前置条件。

### 步骤

1. 打开 <https://myaccount.google.com/signinoptions/twosv>
2. 添加验证方式：手机号（接收短信）、或 TOTP 认证器、或 Google 提示
3. 完成设置

### 验证

重新打开 <https://console.cloud.google.com/>，页面标题应变成 `… – Google Cloud 控制台`，而不再是「无法访问 Google Cloud」。

> 若手机端的「Google 提示」点了没反应（国内网络环境下常见），改用 **短信 / 语音验证码** 或 **认证器 App**，这些都不需要你主动发短信。

---

## 7. 方案 D：界面汉化（可选）

Antigravity 的主界面是自绘的 React Hub，`locales/zh-CN.pak` 只覆盖 Electron 原生菜单，主界面仍是英文。要全中文需要社区汉化包。

见 [`docs/localization.md`](docs/localization.md)。要点：

- 汉化包会重新打包 `resources/app.asar`，**务必先备份**
- 客户端升级后可能需要重新执行一次
- 只从仓库 Release 或源码安装，不要用来源不明的 exe

---

## 8. 诊断脚本

```powershell
# 只读诊断，不改任何配置
powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1

# 设置代理环境变量
powershell -ExecutionPolicy Bypass -File scripts/set-proxy.ps1 -Port 7897

# 清除代理环境变量
powershell -ExecutionPolicy Bypass -File scripts/clear-proxy.ps1
```

`diagnose.ps1` 会输出：

- 代理端口是否在监听、归属进程
- `language_server.exe` 的连接是否走向本地代理
- 日志中各类错误的最新出现时间
- 逐条给出"下一步该做什么"的结论

---

## 9. 验收清单

按顺序全部打勾才算修好：

- [ ] `language_server.exe` 有到本地代理端口的 ESTABLISHED 连接
- [ ] 日志中 `dial tcp … i/o timeout` 停止新增
- [ ] 日志出现 `[auth-status] rpc=has_auth_token has_token=true`
- [ ] `callback_received` → `code_exchanged` 两步都出现
- [ ] 不再出现 `failure_kind=ineligible`
- [ ] 界面显示模型列表（如 `Gemini …`），而不是空的
- [ ] 能正常新建会话

---

## 10. 常见坑

| 现象 | 原因 | 处理 |
|---|---|---|
| `bad option: --proxy-server=…` | 启动器拒绝 Electron 参数 | 只用环境变量，不要加启动参数 |
| 设了环境变量仍然超时 | 改完没重启 Antigravity | 完全退出（含 `language_server.exe`）再启动 |
| 登录卡在等回调 | `NO_PROXY` 没放行 `127.0.0.1` | 补上 `127.0.0.1,localhost,::1` |
| 环境变量写成了带引号的值 | `setx` 把引号一起存了 | 用 `reg query HKCU\Environment` 检查，值不能带引号 |
| 换节点后仍然 `ineligible` | 判定来自账号地区/资格，不只是 IP | 走方案 B + C；必要时换账号 |
| 二维码页用降级工具必失败 | 该页缺 `SNlM0e` 等令牌 | 从 Cloud Shell 入口进 |
| Cloud Console 进不去 | 未开 2SV | 方案 C |
| 手机「Google 提示」点了没反应 | 推送依赖 Google 服务 | 改用短信/语音/认证器 |
| 汉化后客户端打不开 | `app.asar` 注入与版本不匹配 | 用汉化包自带的还原脚本 |

---

## 11. 来源与致谢

### 相关文档

| 文档 | 内容 |
|---|---|
| [docs/verify-flow.md](docs/verify-flow.md) | 验证环节详解：为什么会被要求"发短信"、两个入口的差异、`ineligible` 的后续排查 |
| [docs/localization.md](docs/localization.md) | 界面汉化：可选方案对比、安装、备份与还原 |
| [docs/privacy.md](docs/privacy.md) | 提交日志前如何脱敏（邮箱、令牌、路径、节点信息） |

本仓库的排查路径与结论来自实际环境日志分析，同时参考了下列公开项目与讨论：

**代理注入**
- [yuaotian/antigravity-proxy](https://github.com/yuaotian/antigravity-proxy) —— `version.dll` 进程注入思路
- [Wait4Rain/antigravity-2.0-no-tun-login-proxy](https://github.com/Wait4Rain/antigravity-2.0-no-tun-login-proxy) —— 免 TUN 登录代理方案，明确指出 `language_server.exe` 才是关键进程

**验证环节**
- [havenicec/google-qr-sms-helper](https://github.com/havenicec/google-qr-sms-helper) —— 把跨设备扫码降级为短信验证码；其 README 明确说明"必须从 Cloud Shell 触发，不要从第三方客户端二维码页降级"
- Google AI Developers Forum 相关讨论：`verify your account` / `account is ineligible` 系列帖子

**汉化**
- [qqxpee/antigravity2-cn](https://github.com/qqxpee/antigravity2-cn) —— Node.js 原生 ASAR 注入汉化
- [Ace2025001/antigravity-desktop-zhcn](https://github.com/Ace2025001/antigravity-desktop-zhcn) —— 带汉化中心的汉化包

---

## 12. 免责声明

- 本仓库仅用于**修复自己账号在自己设备上的登录问题**，不涉及绕过付费、共享账号或规避地区授权。
- 代理软件的使用请遵守所在地法律法规与服务提供商条款。
- 汉化包属于第三方修改，会改动客户端文件，请自行评估风险并保留备份。
- 文中涉及的日志片段均已脱敏，不含任何真实账号、令牌、路径或节点信息。

---

MIT License

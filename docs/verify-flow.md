# 验证环节详解：为什么你被要求"发短信"

> 本文是整个仓库里最容易被误解的部分。请先读完再动手。

![两个验证入口的对比](images/verify-entry-comparison.svg)

---

## 1. 现象：授权成功了，但登录还是失败

很多人卡在这里的日志长这样：

```text
[auth-login] attempt=1 step=callback_received  ms_to_callback=124599
[auth-login] attempt=1 step=code_exchanged     ms_code_exchanged=125551
[auth-login] attempt=1 done failure_kind=ineligible last_step=code_exchanged outcome=error
[auth-status] ms=574 reason=ineligible rpc=get_auth_status valid=false
```

拆开看：

| 阶段 | 含义 | 是否通过 |
|---|---|---|
| `callback_received` | 浏览器授权完成，回调已回到本机回环端口 | ✅ |
| `code_exchanged` | 授权码已换成 access token | ✅ |
| `has_token=true` | 本机确实持有 token | ✅ |
| `failure_kind=ineligible` | 服务端资格判定失败 | ❌ |

**结论**：网络链路和 OAuth 都是通的。失败发生在拿到 token **之后**的资格判定。

所以 —— **继续折腾代理、换节点、加证书，在这一步都是无效的**。

---

## 2. 关键区别：同样是验证，入口不同结果完全不同

Google 对"设备可信度提升（upleveling）"提供了多种验证方式。但**你能看到哪些方式，取决于你从哪个入口进来**。

### 入口 A：Antigravity 内部触发（不推荐）

在 Antigravity 的登录页点 `Verify` / `Sign in again`，打开的是：

```
https://accounts.google.com/v3/signin/challenge/iap/qrcode?TL=...&cid=1&continue=...
```

页面文案：

> 使用您的手机扫描二维码
> 打开"相机"应用，扫描上方二维码……
> **您可能需要向 Google 发送验证码，具体取决于您所使用的设备。**

这一页的实际行为：

- 只有"扫码"一条路
- 扫码后，多数 Android 设备会被要求**用手机给 Google 发送一条短信**
- 国内号码发国际短信常常失败；只能收短信的人直接死在这里
- 页面上通常**没有**"尝试其他方式"按钮

### 入口 B：Google Cloud Console → Cloud Shell（推荐）

```
https://accounts.google.com/uplevelingstep/selection?TL=...
```

页面文案：

> 验证您的信息后才能继续
> 选择一种方法进行验证
>
> - 扫描二维码 —— 使用您的手机扫描二维码。您可能需要向 Google 发送验证码…
> - **验证您的电话号码 —— 使用验证码。需要支付短信费用。**

第二条就是「输入手机号 → 收 6 位码」的接收型验证。

**这是 Google 自己给的选项，不需要任何第三方工具去"降级"。**

---

## 3. 正确操作步骤

前置条件：账号已开启两步验证（否则 Cloud Console 会被强制拦在 `enable-mfa` 页面）。

1. 浏览器登录要修复的 Google 账号
2. 打开 <https://console.cloud.google.com/>
3. 点右上角 **Cloud Shell 终端图标 `[>_]`**
   - 图标是 `>_` 形状，通常在通知铃铛左侧
   - 首次会提示激活 Cloud Shell
4. Cloud Shell 初始化期间，**会打开一个新标签页**做身份验证
5. 在「选择一种方法进行验证」里点 **「验证您的电话号码」**
6. 输入手机号（可切换国家码）→ 下一步
7. 填入收到的 6 位数字验证码
8. 验证通过后，回到 Antigravity 点 **Sign in again**

> Cloud Shell 首次启动要拉容器，30–60 秒是正常范围。如果面板一直不出来，刷新页面重试。

---

## 4. 为什么不要用"二维码降级"类工具

社区里有工具（如 `google-qr-sms-helper`）试图把二维码页降级成短信验证码。它的原理是：解析页面二维码 → 提取 Google 的会话令牌（`SNlM0e` / `Qzxixc` / `TL`）→ 伪造 `[3,null,4]` 非 Android 状态 → 重定向到方式选择页。

问题在于：**Antigravity 触发的那个二维码页里没有这些令牌**。工具会直接报：

```text
Error: 未能从二维码页面提取出 SNlM0e / Qzxixc / TL 参数
```

这不是工具坏了，是入口不对。工具的 README 也明确写了：必须从 Cloud Console 的 Cloud Shell 唤出验证，**不要**从第三方客户端的授权页降级。

既然入口 B 本身就提供了手机号验证，这类工具在本场景下可以直接跳过。

---

## 5. 如果通过验证后仍然 `ineligible`

说明问题不在验证，而在**账号资格**：

```text
[AuthProvider] SetLocation  called with location: ""
[AuthProvider] SetUserTier  called with userTier: "", tierDisplayName: ""
```

`location` 和 `tier` 都是空 —— 服务端没有可关联的项目或订阅。可能原因：

| 原因 | 判断依据 | 处理 |
|---|---|---|
| 账号地区不在支持列表 | 日志出现 `Detected location: <非支持地区>` | 换支持地区注册的账号；地区属性无法靠换 IP 修改 |
| 出口 IP 被判定为机房/VPN | `proxy:true` / `hosting:true` | 换住宅/ISP 出口再试 |
| 没有 Code Assist 订阅 | `tier=""` 且无免费额度 | 使用有订阅的账号，或在 Cloud 控制台为项目启用 Gemini Code Assist |
| 项目未关联 | `projectID=""` | 在 Cloud Console 建项目并启用对应 API，再重新登录 |

排查建议：先用同一账号打开 <https://aistudio.google.com/>。

- 若这边也被拒 → 账号层问题，换账号最快
- 若这边正常 → 是 Antigravity/Code Assist 特有的资格问题，走"建项目 + 启用 API"路线

---

## 6. 环境与版本备注

- 上述路径在 **Windows + Antigravity 2.38.0** 上实测
- Google 的验证页面结构会变，文案可能微调；认准 URL 里的 `uplevelingstep/selection` 即可
- 两步验证的推送方式（Google 提示）在国内网络下可能收不到或点了无响应，**优先选短信/语音/认证器**

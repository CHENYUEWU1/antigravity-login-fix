# 验证环节详解

> 主文档的精简版见 [README](../README.md)。本文只回答一件事：**为什么你被要求"发短信"**。

![两个验证入口的对比](images/verify-entry-comparison.svg)

---

## 现象：授权成功了，登录还是失败

```text
[auth-login] attempt=1 step=callback_received  ms_to_callback=124599
[auth-login] attempt=1 step=code_exchanged     ms_code_exchanged=125551
[auth-login] attempt=1 done failure_kind=ineligible last_step=code_exchanged outcome=error
[auth-status] rpc=has_auth_token has_token=true   reason=ineligible valid=false
```

| 阶段 | 是否通过 |
|---|---|
| `callback_received` 回调已回到本机 | ✅ |
| `code_exchanged` 授权码换到 token | ✅ |
| `has_token=true` 本机确实持有 token | ✅ |
| `failure_kind=ineligible` 服务端资格判定 | ❌ |

**所以：继续折腾代理、换节点、加证书，在这一步都无效。**

---

## 关键：入口决定你能看到哪些验证方式

### 入口 A —— Antigravity 内部点 Verify（不推荐）

```
accounts.google.com/v3/signin/challenge/iap/qrcode?TL=…&cid=1&continue=…
```

页面只写了一条路：扫码，然后**用手机给 Google 发验证码**。国内号码发国际短信常失败，只能收的人直接死在这里，而且**没有**"尝试其他方式"。

### 入口 B —— Cloud Console → Cloud Shell（推荐）

```
accounts.google.com/uplevelingstep/selection?TL=…
```

页面标题「选择一种方法进行验证」，列出两项：

- 扫描二维码（需要发验证码）
- **验证您的电话号码 —— 使用验证码** ← 接收型，就是它

这是 Google 自己给的选项，不需要第三方工具去"降级"。

---

## 操作步骤

前置：账号已开启两步验证，否则 Cloud Console 进不去。

1. 浏览器登录要修复的账号
2. 打开 <https://console.cloud.google.com/>
3. 点右上角 **Cloud Shell 终端图标 `[>_]`**（`>_` 形状，在通知铃铛左侧）
4. 初始化期间会**打开新标签页**做验证
5. 选 **「验证您的电话号码」** → 填手机号 → 收 6 位码 → 提交
6. 回 Antigravity 点 **Sign in again**

Cloud Shell 首次启动拉容器需 30–60 秒；面板一直不出就刷新重试。

---

## 为什么不要用"二维码降级"工具

社区工具（如 `google-qr-sms-helper`）的思路是：解析二维码 → 提取 `SNlM0e` / `Qzxixc` / `TL` 会话令牌 → 伪造 `[3,null,4]` 非 Android 状态 → 跳转到方式选择页。

但 **Antigravity 触发的二维码页里没有这些令牌**，工具会直接报：

```text
Error: 未能从二维码页面提取出 SNlM0e / Qzxixc / TL 参数
```

工具本身没问题，是入口不对。它的 README 也写明：必须从 Cloud Shell 唤出验证。

**既然入口 B 本身就提供手机号验证，这类工具在本场景可以直接跳过。**

---

## 验证过了仍然 ineligible

说明问题不在验证，在账号资格：

```text
[AuthProvider] SetLocation  called with location: ""
[AuthProvider] SetUserTier  called with userTier: "", tierDisplayName: ""
```

| 可能原因 | 判断依据 | 处理 |
|---|---|---|
| 账号地区不在支持列表 | 日志有 `Detected location:` | 换支持地区注册的账号（地区属性改不了） |
| 出口被判定为机房/VPN | `proxy:true` / `hosting:true` | 换住宅 / ISP 出口 |
| 无 Code Assist 订阅 | `tier=""` 且无免费额度 | 用有订阅的账号，或在 Cloud 启用 Gemini Code Assist |
| 项目未关联 | `projectID=""` | 建项目并启用对应 API，再重登 |

快速判断：用同一账号打开 <https://aistudio.google.com/>

- 这边也被拒 → 账号层问题，换账号最快
- 这边正常 → Antigravity / Code Assist 特有资格问题，走"建项目 + 启用 API"

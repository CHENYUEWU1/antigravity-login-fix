# 更新日志

## v1.0.0

首个版本。基于 **Windows 10/11 + Antigravity 2.38.0 + Clash Verge（本地混合端口）** 实测整理。

### 收录

- 三层根因模型：网络层（`language_server.exe` 不读系统代理）→ 验证层（二维码页只给"扫码发短信"）→ 资格层（`loadCodeAssist` 返回 `ineligible`）
- 方案 A：通过环境变量让 `language_server.exe` 走本地代理（附用户级 / 单次启动两种方式）
- 方案 B：从 Google Cloud Console 的 Cloud Shell 唤出 `uplevelingstep/selection` 页面，选「验证您的电话号码」
- 方案 C：开启两步验证（Cloud Console 的强制前置条件）
- 方案 D：界面汉化（第三方方案对比与风险说明）
- `scripts/diagnose.ps1`：只读诊断，检查代理端口 / 环境变量 / 连接走向 / 日志特征，逐条给出结论
- `scripts/set-proxy.ps1` / `clear-proxy.ps1`：代理环境变量的一键设置与撤销
- `scripts/start-antigravity-with-proxy.cmd`：仅本次生效的启动器（不写注册表）
- `scripts/sanitize-log.ps1`：日志脱敏，便于公开发布求助

### 实测结论摘要

| 检查项 | 修复前 | 修复后 |
|---|---|---|
| `language_server.exe` 经代理连接 | 0 条 | 7 条 |
| 直连 443 连接 | 有 | 0 条 |
| `dial tcp … i/o timeout` | 每 10–20 秒刷一次 | 不再出现 |
| `has_token` | 拿到但随即 `ineligible` | `true` 且通过 |
| 界面 | `Further action is required` | 正常进入，模型列表可加载 |

### 已知限制

- 验证页面的 DOM 与文案由 Google 控制，可能随版本变化；认准 URL 中的 `uplevelingstep/selection` 即可
- 汉化包的适配版本必须覆盖你的客户端版本，版本不匹配时不要强行覆盖
- 若验证通过后仍为 `ineligible`，属账号资格问题（地区属性 / 订阅 / 项目未关联），见 `docs/verify-flow.md` 第 5 节

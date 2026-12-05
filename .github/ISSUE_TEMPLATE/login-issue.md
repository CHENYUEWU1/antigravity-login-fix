---
name: 登录问题
about: 超时 / verify your account / ineligible
title: "[登录] "
labels: ["login-issue"]
---

## 症状（勾选）

- [ ] 一直转圈，几分钟后失败
- [ ] 提示 `Further action is required`
- [ ] 弹二维码，要求手机**发短信**
- [ ] 手机确认了，电脑端仍无反应
- [ ] 验证通过后仍 `ineligible`
- [ ] 能进界面但模型列表为空

## 环境

- 系统：<!-- Windows 11 / macOS 14 … -->
- Antigravity 版本：
- 代理软件与端口：
- 是否开 TUN：
- 账号地区（只填国家/地区）：

## 日志

> 先运行 `powershell -ExecutionPolicy Bypass -File scripts/sanitize-log.ps1` 脱敏。
> 只贴关键几行。**不要**包含邮箱、token、Bearer 头、代理节点名、订阅链接、Cloud 项目 ID、二维码。

```text
```

## 诊断输出

```text
（粘贴 scripts/diagnose.ps1 的输出，路径里的用户名请打码）
```

## 已尝试

<!-- 环境变量+重启 / 换节点 / Cloud Shell 验证 / 重装客户端 -->

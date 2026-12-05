---
name: 登录问题反馈
about: Antigravity 登录超时 / verify your account / ineligible
title: "[登录] "
labels: ["login-issue"]
assignees: ""
---

## 症状

你看到的是下面哪一种（勾选，可多选）：

- [ ] 登录按钮一直转圈，几分钟后失败
- [ ] 提示 `Further action is required to use Antigravity`
- [ ] 弹出二维码，要求用手机**发短信**验证
- [ ] 手机扫码/点确认了，但电脑端还是没反应
- [ ] 验证通过了，仍然提示 `ineligible`
- [ ] 能进界面，但模型列表是空的

## 环境

| 项 | 值 |
|---|---|
| 操作系统 | <!-- Windows 11 23H2 / macOS 14 / … --> |
| Antigravity 版本 | <!-- 见 安装目录 version 文件，或设置页 --> |
| 代理软件与端口 | <!-- 例如 Clash Verge，混合端口 7897 --> |
| 是否开 TUN | <!-- 是 / 否 --> |
| 账号所在地区 | <!-- 只填国家/地区，不要填邮箱 --> |

## 日志片段

> ⚠️ 请先脱敏再贴：`powershell -ExecutionPolicy Bypass -File scripts/sanitize-log.ps1`
>
> 只保留关键几行即可，**不要**整份上传，**不要**包含：
> 邮箱、access_token、Bearer 头、代理节点名、订阅链接、Cloud 项目 ID、二维码。

```text
（粘贴脱敏后的关键日志行）
```

## 诊断脚本输出

```text
（粘贴 scripts/diagnose.ps1 的输出，注意把用户名路径打码）
```

## 你已经试过什么

<!-- 例如：设了环境变量 + 重启、换了节点、走 Cloud Shell 验证、重装客户端 -->

## 补充说明

<!-- 其他可能相关的信息，例如公司网络、杀软、系统语言等 -->

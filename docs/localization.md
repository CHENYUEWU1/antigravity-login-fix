# 界面汉化（可选）

> 与登录问题无关，属于体验优化。不需要中文界面可以完全跳过本文。

---

## 1. 先搞清楚：为什么不能"直接改设置"

Antigravity 由两部分组成：

| 部分 | 技术栈 | 语言来源 |
|---|---|---|
| Electron 壳（原生菜单、右键菜单、系统弹窗） | Chromium | 安装目录 `locales/zh-CN.pak`（已内置） |
| 主界面（会话、设置、插件市场、Agent 面板） | 自绘 React Hub | **硬编码英文，无内置语言包** |

所以：

- `locales/zh-CN.pak` 只能让"窗口菜单/右键菜单"变中文
- 主界面要中文，必须替换 `resources/app.asar` 里打包的前端资源

这也是为什么社区汉化包都在做同一件事：**解析 `app.asar` → 替换界面文案 → 重新打包**。

> 补充：Antigravity 不是传统 VS Code workbench，所以 VS Code 的
> `Configure Display Language` / 官方中文语言包扩展对主界面不生效。

---

## 2. 可选方案

| 项目 | 特点 | 适配版本（作者标注） | 备注 |
|---|---|---|---|
| [qqxpee/antigravity2-cn](https://github.com/qqxpee/antigravity2-cn) | 纯 Node.js 原生注入，零依赖，自动备份 `app.asar.bak`，支持一键还原 | v2.37.0+ | 本仓库实测采用 |
| [Ace2025001/antigravity-desktop-zhcn](https://github.com/Ace2025001/antigravity-desktop-zhcn) | 自带 Node 运行时，双击即用，内置"汉化中心"可秒切中英 | 2.38.0 | 整包约 74 MB |
| [yuexps/Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans) | 单文件工具，首次使用会提示装官方语言包 | 2.31.0 | 版本较旧 |
| [Silas-02/antigravity2-win-linux-cn](https://github.com/Silas-02/antigravity2-win-linux-cn) | 词典型汉化引擎 | v2.32.1 | 版本较旧 |

选择原则：**适配版本必须覆盖你的客户端版本**。版本不匹配时不要强行覆盖。

---

## 3. 安装（以 qqxpee/antigravity2-cn 为例）

### 3.1 准备

- 需要 Node.js（`node -v` 能输出即可；仓库本身无 npm 依赖）
- **先备份**：把 `resources/app.asar` 复制一份到别处

```powershell
$agy = "$env:LOCALAPPDATA\Programs\antigravity"
Copy-Item "$agy\resources\app.asar" "$agy\resources\app.asar.manual-backup"
```

### 3.2 执行

```powershell
git clone --depth 1 https://github.com/qqxpee/antigravity2-cn.git
cd antigravity2-cn
node localization_engine.js --interactive
```

或用仓库里的批处理：双击 `双击安装中文汉化.bat`。

脚本会自动：

1. 定位安装目录
2. 关闭正在运行的 Antigravity（解除文件锁）
3. 生成并校验汉化候选包
4. 备份原版为 `app.asar.bak`，原子替换
5. 清理缓存（避免新旧字节码冲突）
6. 尝试重新启动客户端

### 3.3 注意

- 安装前**完全退出** Antigravity，包括 `language_server.exe`
- 部分引擎把 `--help` 也当安装模式执行，不确定时先读脚本源码
- 杀软可能对 `app.asar` 改写报警，属预期行为

---

## 4. 验证

启动后检查：

- 顶部菜单：工作区 / 视图 / 窗口
- 左侧：新建会话 / 自动化 / 插件 / 会话列表
- 输入框提示：提问任何问题，使用 @ 提及，/ 执行操作

代码块、终端输出、对话正文应保持原文，不被翻译。

---

## 5. 还原英文

```powershell
node localization_engine.js --restore
```

或双击 `双击卸载还原官方英文.bat`。

也可以手动还原：

```powershell
$agy = "$env:LOCALAPPDATA\Programs\antigravity"
Copy-Item "$agy\resources\app.asar.bak" "$agy\resources\app.asar" -Force
```

---

## 6. 客户端升级后

Antigravity 升级会替换 `app.asar`，汉化随之失效。

- 部分汉化包在 `updater.js` 里注入了钩子，升级后会自动重新汉化
- 没有自动恢复的，重新执行一次安装脚本即可

---

## 7. 风险提示

- 汉化包修改的是客户端核心文件，属于第三方改动
- 只从 GitHub 仓库源码或官方 Release 安装，不要用网盘转发的 exe
- 保留 `app.asar.bak` 与手动备份，出问题可完整回滚
- 汉化与登录问题是两件独立的事，**不要在登录还没修好的时候先折腾汉化**

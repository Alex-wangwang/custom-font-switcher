# 自用分支说明

本分支供 Alex-wangwang 自用维护，基于暗影双生的 Custom Font Switcher。保留原作者署名和历史。用户明确要求不向原作者仓库推送或提交 PR、Issue 等内容。

## 当前自用正式版

`v1.6.6.1 / 160601`：整合上游真实 v1.6.6 主模块发布包，保留 v1.6.5.3 的 HyperOS 状态栏时钟与网速度量对齐修复。

2026-12-29 已按用户指令发布为正式版并设为 Latest：`https://github.com/Alex-wangwang/custom-font-switcher/releases/tag/v1.6.6.1`。正式安装包沿用通过 KernelSU 实机验收的原包，SHA-256 为 `66ff629ccfb7dc5fe2f47f1b82acd45f00d9c8733991656e8ce4e679ca7dfa8b`；已安装该测试包的手机无需重复安装。

- `metricsfix.sh` 及其字体应用、计划缓存、开机采集和诊断接入保留。
- 同步上游开机救援、时钟生成、Native 管理、诊断与界面变化。
- 主模块前后台均只接受本 fork 的 Release 安装包，不回退到作者的主模块；摘要、模块 ID 和目标版本不匹配时停止在线安装。
- Hook、Native、字体工具箱继续沿用各自官方来源与原有校验，属于可选组件。
- 新的主模块更新元数据已随本 fork Release 上传，发布说明保留构建器生成的隐藏数据块，WebUI 优先通过支持跨域的 Releases API 读取并核对附件摘要，不依赖将修复先合入 `main`。根目录两份原始更新 JSON 保留 v1.6.5.3 的历史状态；当前正式版元数据位于 Release 和 `dist/`，latest 附件入口已验证。

## 本地构建与验证

需要 Python 3.10+；静态检查及测试另外使用 Bash（Windows 可使用 Git Bash）和 Node.js。无额外 Python 包依赖。

```powershell
python -m unittest discover -s tests -v
node --test tests/update-channel.test.cjs
python scripts/check_syntax.py
python scripts/build.py
```

Windows 的 `scripts/build.ps1` 和 Linux / macOS 的 `scripts/build.sh` 调用同一打包器。产物包括：

- `dist/custom-font-switcher-v1.6.6.1.zip`：当前自用正式安装包，与已验收测试包完全相同。
- `dist/custom-font-switcher.zip`：同一包的兼容文件名。
- `dist/update.json`、`dist/manager-update.json`：与实际 ZIP 摘要一致的更新元数据。
- `dist/CHANGELOG.md`：完整历史；`dist/notes.md`：本版说明。
- `dist/build-info.json`、版本 ZIP 对应 `.sha256`：构建来源和摘要。

打包器固定 ZIP 内路径、文件顺序和时间戳，写入 Unix 权限，拒绝错误换行、版本和更新通道。同一环境及同一模块内容可重复生成相同 ZIP。原始分析材料在 `.analysis/`，不会放入安装包或自动提交。

## 手机验证

2026-12-29，用户已在 KernelSU 按下述安装、两次完整重启及重新应用字体流程完成核心验收：状态栏时钟、网速成功替换成自定义字体，位置正常，目前符合预期。此为用户实机反馈，未由助手连接设备核实；组合字体、无字体恢复、额外重复启动及插件/救援等扩展场景未专项反馈。

以下保留为流程参考，无需重复已完成的核心步骤：

1. 在 Root 管理器中覆盖安装测试 ZIP，完整重启一次。
2. 打开模块，重新应用之前使用的字体，再完整重启一次。
3. 核对状态栏时钟、网速是否上下居中，普通界面和应用字体是否正常。
4. 再完整重启一次，确认位置保持、字体仍生效，没有意外进入无字体或救援状态。
5. 如使用组合字体，检查中英文搭配；选择“无字体”时按原规则完整重启并确认系统字体恢复。
6. 若使用 Native / Hook，分别核对组件状态和常用 App；没有使用时不必为本次升级额外安装。

原来的 `v1.6.5.3` ZIP 保存在 `.analysis/releases/fork-v1.6.5.3.zip`，可在需要时用管理器手动覆盖回退并完整重启。不要通过故意破坏启动来验证救援。

## 后续发布规则

- 本次已向用户 fork 推送整合分支并发布 v1.6.6.1 正式版，Release ID 为 `502538476`，非草稿、非预发布，已设为 Latest；未修改远程 main 或原修复分支，未向上游提交内容。
- 本轮采用“创建草稿 → 上传原包与同次构建元数据 → 下载回读核验 → 公开为正式版”的流程，六附件核对通过，公开更新 JSON、WebUI Release 解析和 ZIP 下载已验证。正式标签指向 `a5af6afe8bd4af7067ad7a692e8022cac5872939`，ZIP 构建来源仍为 `b01709ee2cebe05b487aff9c4cc0541f3e175a47`，模块内容一致。
- 发布工作流只允许 `Alex-wangwang/custom-font-switcher`，检出手动选择的提交；默认发测试预发布，先建草稿并回读安装包核对后再公开。
- 同一版本不覆盖附件；内容改变后递增版本号。正式包经过手机确认后再发布为稳定版本，稳定 Release 会供 `releases/latest/download/manager-update.json` 使用。
- 不执行向上游提交内容的操作；本地 `upstream` 推送地址设为 `DISABLED`，默认推送目标为用户 fork。原作者 OSS 镜像工作流在此 fork 默认跳过。

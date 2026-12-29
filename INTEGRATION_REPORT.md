# v1.6.6.1 自用整合交付记录

日期：2026-12-29（Asia/Shanghai）。本地整合及核心实机验收已完成；已按用户指令将整合分支推送至用户 fork，并发布 v1.6.6.1 正式版（Latest）。未向原仓库提交 PR、Issue、评论或其他内容。

实机验收更新：同日用户已在 KernelSU 安装该测试包并完成两次完整重启（安装后一次、重新应用字体后一次），确认状态栏时钟与网速成功使用自定义字体，垂直位置正常，目前表现符合预期。反馈只更新记录，源码和安装包未改动。

## 产物与来源

| 项目 | 结果 |
| --- | --- |
| 分支 | `integrate/upstream-v1.6.6` |
| 上游元数据合并 | `4af92be`，保留 fork 既有更新历史。 |
| 最终包源码提交 | `b01709ee2cebe05b487aff9c4cc0541f3e175a47`；基础整合提交 `b14c7de`。 |
| 正式发布 | `https://github.com/Alex-wangwang/custom-font-switcher/releases/tag/v1.6.6.1`；Release ID `502538476`，非草稿、非预发布，已设为 Latest。 |
| 正式标签目标 | `a5af6afe8bd4af7067ad7a692e8022cac5872939`；相对安装包源码提交只补充协作/验收/发布文档，模块内容不变。 |
| 测试版本 | `v1.6.6.1 / versionCode 160601 / build 1229-fork1` |
| 安装包 | `dist/custom-font-switcher-v1.6.6.1.zip` |
| 大小与文件数 | 1,040,440 字节；67 个文件。 |
| SHA-256 | `66ff629ccfb7dc5fe2f47f1b82acd45f00d9c8733991656e8ce4e679ca7dfa8b` |
| 原修复基线 | fork `d4f4ff0 / v1.6.5.3`，原包已保留在 `.analysis/releases/fork-v1.6.5.3.zip`。 |
| 上游来源 | 真实 v1.6.6 ZIP，SHA-256 `ffebe97864448a09048c5db9b25a47aaef3dcb4e3bcd1f06544b281cb6707767`。 |

上游 `main` 的代码滞后于发布物，因此本次既合并公开 Git 提交，也按已核实的 v1.6.5 发布内容，对真实 v1.6.6 主模块进行三方整合。完整前期分析见 `UPSTREAM_ANALYSIS.md`。

## 实际改动

- 保留原 `metricsfix.sh` 的全部字节；保留字体应用、度量采集、计划改写、缓存 key、组合字体、诊断及权限接入。4 份合并脚本与前期无冲突预览一致。
- 同步上游开机救援隔离备份、启动成功与超时判定、时钟生成任务、可选 Native 管理、诊断和界面变化。
- 修正后台 `update.sh`、WebUI 新旧两套主模块更新入口及在线更新日志来源。主模块只接受 Alex-wangwang 的包，移除原作者 Worker / OSS 主模块兜底；插件来源保持独立。
- 更新信息要求有效摘要与 fork 包路径；实际在线安装前核对 SHA-256、模块 ID、版本及 versionCode。错误的后续响应不会覆盖已选中的较新有效元数据。
- WebUI 优先通过 Releases API 读取发布说明的隐藏构建元数据，并核对 API 中附件的摘要、大小和版本；避免浏览器跨域附件重定向，也不依赖 main 已同步。实际只读 GET 核实 API 允许跨域。
- 新增跨平台 Python 构建器，统一生成 ZIP、完整日志、更新元数据与构建信息；保留旧版通用 ZIP 文件名。ZIP 使用 POSIX 路径、LF 文本、固定时间戳和必要的 Unix 可执行权限。
- 发布工作流只允许用户 fork，检出所选提交，默认测试预发布，先建草稿并回读附件验证，不执行 Git 推送。原作者 OSS 镜像在 fork 默认跳过。
- 修复原仓库 3 个 Windows 脚本的索引换行规范化差异，不改变其功能；新的构建 PowerShell 入口同时去除旧 BOM 并使用统一构建器。
- 源码已从分析目录提升到项目根目录；分析材料与构建产物均加入忽略规则，记忆及交接文件纳入本地 Git。

## 验证结果

| 检查 | 结果 |
| --- | --- |
| Python 行为与构建用例 | 18 个用例全部通过：度量 6、更新流程 8、打包 2、发布脚本 2。 |
| JavaScript 用例 | 10 个全部通过，含活跃 WebUI 拒绝上游包、选择 fork 备用源、失败清理旧状态，以及 Releases API 解析与附件数据一致性。 |
| Shell 语法 | 38 个脚本通过 `bash -n`。 |
| JavaScript 语法 | 4 个独立文件、3 个 HTML 内联脚本通过 Node 解析。 |
| Python 语法 | 8 个脚本/测试文件通过 AST 解析。 |
| 发布脚本 | 5 段工作流 Shell 通过语法检查；两个内嵌 Python 脚本以临时夹具执行，验证 Actions 多行输出与上传包摘要判定。 |
| PowerShell 入口 | 通过 PowerShell Parser 语法检查。 |
| 包内容 | ZIP CRC、67 文件逐字节核对、完整历史日志、POSIX 路径、LF 和可执行权限均通过。 |
| 可重复构建 | 同一环境、同一内容重复打包 ZIP 完全一致；源码提交后重建摘要保持一致。 |
| 集成审计 | module 相对上游的差异恰为预期的 10 个路径；原 metricsfix 未变，两个分支历史均保留，上游推送地址为 `DISABLED`。 |
| Git 差异 | `git diff --check` 通过。 |
| KernelSU 核心实机验收 | 用户执行安装 → 完整重启 → 重新应用字体 → 完整重启，报告时钟、网速字体替换与位置正常，原故障未复现。依据为用户反馈，非助手直接设备观测。 |
| 正式发布附件 | ZIP、update.json、manager-update.json、CHANGELOG.md、ZIP 对应 .sha256、build-info.json 共 6 个附件，上传后下载回读及 GitHub asset digest 均核对一致。 |
| 公开更新与下载 | 匿名 API 确认 Latest 为 v1.6.6.1，活跃 WebUI 解析器成功读取该 Release；两份 latest/download 更新 JSON 与构建产物一致，公开 ZIP 下载摘要和大小与实机验收包一致。 |

Python 用例分批执行；首轮的 Windows 测试夹具换行和 30 秒超时已修正，相关用例定向复跑通过。两个耗时度量用例分别约 57 秒和 61 秒，测试超时现为 90 秒。未通过反复完整重跑来替代针对性验证。

复现命令：

```powershell
python -m unittest discover -s tests -v
node --test tests/update-channel.test.cjs
python scripts/check_syntax.py
python scripts/build.py
```

本地包内容审计结果在 `.analysis/integration-validation.json`；复现脚本为 `.analysis/verify_integration.py`。该审计不替代上述测试命令。正式公开验证在 `.analysis/publication-verification.json`，公开 Release 快照在 `.analysis/published-release.json`。本轮发布未修改模块源码或重建安装包，也未重复运行既有开发测试。

## 当前边界与下一步

- 电脑端测试使用合成字体和模拟网络/Root 安装器；实际手机安装已由用户在 KernelSU 完成，核心字体替换和位置验收通过。助手未连接手机或获取日志，具体手机型号、系统版本和 KernelSU 版本尚未提供。
- 已推送 `integrate/upstream-v1.6.6` 并通过 GitHub API 手动发布正式版，未在 GitHub 运行工作流。未修改远程 main、原修复分支或上游。
- 新的更新 JSON 已随同已验收 ZIP 上传到正式 Release；活跃更新入口通过 Releases API / latest 附件读取本次正式版，不依赖同步 main。根目录和远程 main 中的旧版原始元数据仍保留 v1.6.5.3，属于备用来源历史状态。
- Native / Hook 是可选独立组件，其内部实现没有在本次审计，按原渠道使用。
- 当前无已报告故障，核心目标已满足；保留这一已验收版本等待后续需求。额外重复启动、组合字体、无字体恢复、救援和独立插件未专项验收，不要求重复已通过的核心步骤。回退包位置见 `FORK_NOTES.md`。

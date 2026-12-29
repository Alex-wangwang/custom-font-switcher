# 项目记忆与任务交接

最近更新：2026-12-29（Asia/Shanghai）。
当前阶段：v1.6.6.1 自用整合与电脑端验证已完成，等待用户手机验证。
当前状态：本地整合分支、源码提交、测试 ZIP 和交接文档已准备；未推送或发布，绝不向上游提交内容。

## 1. 项目背景、目标和已确认偏好

- 根目录：`D:\E\SoftWare File\ChatGPT\Custom  Font  Switcher`，路径含连续空格；正式源码和 Git 现均在根目录。
- Android Root 字体模块，Shell + HTML / JavaScript WebUI，支持 Magisk / KernelSU / APatch，对接可选工具箱、Hook、Native。
- 用户 fork：`https://github.com/Alex-wangwang/custom-font-switcher`；上游：`https://github.com/ayss2188/custom-font-switcher`。
- 用户原修复针对 HyperOS 状态栏时钟/网速上移，已发布在 `fix/hyperos-clock-metrics / v1.6.5.3`，不是 fork 的 main。
- 用户先要求分析，随后明确同意按建议实施整合；并两次强调仅供自用。**禁止向原作者仓库推送或提交 PR、Issue、评论等任何内容。** 上游只读，推送地址已设 `DISABLED`。
- 默认中文，主动保存记忆，无需反复提醒；约 10 轮/按阶段保存、接近 80 轮交接，每次结束前更新，敏感信息不落盘。约 100 轮中转站限制只能估计，不能依赖压缩。长期规则见 AGENTS.md。
- 手机型号、系统版本、Root 方案和原问题字体尚未确认。用户要求先从分支定位，已完成，无需重复追问才能恢复工作。

## 2. 已完成任务与实际结果

- 初始化了根目录约定及记忆。初始为空目录且非 Git，后来将已核实的分析克隆安全提升到根目录，保留原文档。
- 比对了 Git 历史和 3 份真实发布包（上游 v1.6.5、v1.6.6，fork v1.6.5.3），摘要均与 GitHub asset digest 一致。
- 基线 v1.6.5 的 64 文件与导入提交 `2230492` 一致；fork 已发布包的 65 文件与 `d4f4ff0` 一致（统一文本换行）。
- 发现上游 main 的 15 个新提交只改 7 个日志/元数据文件，module 源码仍标 v1.5.2.2；真正 v1.6.6 功能只在 2026-12-28 Release ZIP。不能只点 Sync fork。
- 已建立 `integrate/upstream-v1.6.6`，合并上游 Git 提交及真实发布内容，版本 `v1.6.6.1 / 160601 / build 1229-fork1`。
- 保留原 `metricsfix.sh` 全部字节及所有接入，4 份功能合并脚本与先前预览一致；版本及日志冲突已解决，完整历史保留。
- 主模块 Shell、WebUI 两套入口及在线日志均改为用户 fork；拒绝上游包，核对摘要/ID/版本，修复旧响应覆盖较新元数据的问题。插件官方来源及校验保留。
- Windows / Shell / CI 使用统一 Python 构建器；发布工作流仅允许用户 fork、检出所选提交、默认预发布、先草稿回读校验，原作者 OSS 镜像默认不运行。
- 原仓库 3 个 Windows 脚本仅做索引换行规范化，避免新克隆假性脏状态；构建入口同步更换。没有改变全局 Git 或 PowerShell 配置。

## 3. 验证及交付产物

| 项目 | 结果 |
| --- | --- |
| Python | 18 个用例通过：度量 6、更新流程 8、构建 2、工作流片段 2。分批验证，初轮失败/超时用例修正夹具与时限后定向复跑成功。 |
| JavaScript | 10 个用例通过，含活跃 WebUI 拒绝上游包、更新失败清理旧状态、通过 Releases API 读取发布信息并核对附件数据。 |
| 语法 | Shell 38、独立 JS 4、内联 JS 3、Python 8、工作流 Shell 5 段通过；PowerShell 构建入口解析通过。 |
| 打包 | 67 文件逐字节与源码一致；CRC、LF、POSIX 路径、必要 755 权限、完整日志、摘要和重复构建一致性通过。 |
| 集成审计 | 相对上游差异正好 10 个预期路径，原 metricsfix 不变，fork/上游历史保留，上游禁止推送。 |
| 手机 / 远程 CI | 尚未进行手机验证，也没有在 GitHub 执行工作流。不能写成实机通过。 |

- 测试 ZIP：`dist/custom-font-switcher-v1.6.6.1.zip`，1,040,440 字节。
- SHA-256：`66ff629ccfb7dc5fe2f47f1b82acd45f00d9c8733991656e8ce4e679ca7dfa8b`。
- ZIP 对应源码提交：`b01709ee2cebe05b487aff9c4cc0541f3e175a47`；之后的本地文档提交不改变包内容。
- `dist/custom-font-switcher.zip` 是同包兼容文件名；配套更新 JSON、完整日志、版本说明、build-info 和 .sha256 均在 dist。

## 4. 重要决策及原因

| 日期 | 决策 | 原因 |
| --- | --- | --- |
| 2026-12-29 | AGENTS 存稳定规则，MEMORY 存状态；阶段变化立即保存。 | 跨会话截断恢复，避免重复开发。 |
| 2026-12-29 | 以真实发布包和共同基线整合，保留原修复链。 | 上游 Git 源码落后于发布物。 |
| 2026-12-29 | 修改仅自用，不向上游提交；只做本地提交。 | 用户明确要求。origin 为用户 fork，upstream 禁止推送。 |
| 2026-12-29 | 主模块通道与插件通道分开，主模块仅接受用户 fork。 | 防止原版更新覆盖度量修复；保留插件正常更新能力。 |
| 2026-12-29 | 更新 JSON 随同一次构建的 ZIP 发至 Release。根目录暂记录已发布 v1.6.5.3。 | 不提前广告不存在的新包，避免元数据与附件不一致，不依赖先合入 main。 |
| 2026-12-29 | WebUI 优先用 Releases API 解析发布说明内的构建元数据，并核对附件摘要/大小/版本。 | 处理 GitHub 安装包重定向的浏览器跨域限制；实际 GET 已核实 API 返回 Access-Control-Allow-Origin: *。无需改动 main 或新依赖。 |
| 2026-12-29 | 新测试包先手机验证，再决定是否向用户 fork 推送/发布。 | 桌面夹具无法证明真实挂载顺序、启动救援和显示效果。当前未执行远程发布。 |

## 5. 未完成事项与注意事项

- 待用户在原问题手机验证：覆盖安装后完整重启，重新应用原字体再完整重启；检查时钟/网速位置、重复启动、组合字体和无字体恢复。Native / Hook 仅在原来使用时一并验证。
- 新版为 Native 移除 skip_mount 的挂载行为与旧版不同；需要实机确认原厂度量采集来源及救援/启动判定。原 metricsfix 保护逻辑已保留，不擅自重写。
- 没有待运行下载或测试进程。当前已授权本地整合任务完成；远程推送、发布及手机安装尚未执行。
- 测试进程在 Windows 下较慢，两个度量用例约 57 / 61 秒，测试超时已改 90 秒。使用合成字体及模拟 curl/安装器，不触碰实际手机或真实 Root 安装器。
- PowerShell 用户配置引用缺失的 OneCommanderProfile.ps1；独立命令用 login:false 跳过即可，未修改全局配置。需要配置函数时重新核实。
- GitHub Release 下载曾重置/超时，已用官方 OSS 和 asset API 续传完成并校验；勿将部分 ZIP 当完整文件。版本号相同也应核对实际附件摘要。
- 路径含空格，正确引用；Shell 保留 LF/必要权限；不记录密钥、令牌、凭据或带敏感参数的临时链接。

## 6. 重要文件和目录

| 路径 | 用途 |
| --- | --- |
| AGENTS.md / MEMORY.md | 长期协作入口及当前交接。 |
| FORK_NOTES.md | 自用分支说明、构建命令、手机验证和回退指引。 |
| INTEGRATION_REPORT.md | 本轮最终改动、验证证据、版本与摘要。 |
| UPSTREAM_ANALYSIS.md | 前期分析快照，旧 .analysis/repo 路径已移动。 |
| module/ | 正式 Android 模块源码；metricsfix.sh 为原修复，webroot/ 为 WebUI。 |
| scripts/build.py、build.ps1、build.sh | 统一跨平台打包及入口。 |
| scripts/check_syntax.py、tests/ | 静态检查和行为回归。 |
| .github/workflows/release.yml | 仅用户 fork 的手动发布流程，默认测试预发布。 |
| dist/（忽略） | 当前测试包、元数据、摘要及构建来源。 |
| .analysis/releases/、snapshots/（忽略） | 3 份真实包、API 元数据、基线与原修复快照。 |
| .analysis/release-comparison.json、merge-previews/（忽略） | 初始差异和三方试算证据。 |
| .analysis/verify_integration.py、integration-validation.json（忽略） | 包与源码/上游/原修复内容审计，不替代测试命令。 |

## 7. Git 与未提交状态

- 根目录现为 Git 仓库；当前分支 `integrate/upstream-v1.6.6`。
- origin：`https://github.com/Alex-wangwang/custom-font-switcher.git`，默认推送目标 origin；upstream 只读获取 `https://github.com/ayss2188/custom-font-switcher.git`，推送 URL 为 `DISABLED`。
- 原修复 `d4f4ff03eb880847ea5a344ea39df9da142f3098`；fork origin/main 仍为 `c9aafd641d4b6cdfd94d7e136ea74c6ffe365497`，远程均未改变。
- upstream/main：`2378f070e21eae04f435bd09492b525d88cd18e5`；v1.6.6 Git 标签为 `6bd8a537c07a0320912f1350870be86647c02f73`，不等同真实发布物源码。
- 本轮本地提交：`4af92be` 合并上游元数据；`b14c7de` 整合源码、通道、打包和测试；`b01709e` 补全浏览器跨域可用的 Releases API 更新读取；另有协作与交接文档提交。恢复时读取实际 HEAD 和状态，不只依赖这里的提交列表。
- 源码无未提交业务修改；文档在本轮收尾提交。dist 与 .analysis 忽略保留，不发布、不推送。

## 8. 下一步与最近交接摘要

- **当前目标**：自用 fork 吸收上游更新，保留 HyperOS 时钟/网速修复；禁止向原作者提交内容。
- **已经完成**：真实包分析、源码整合、本地提交、28 个测试用例及静态/包内容检查，生成 v1.6.6.1 ZIP。
- **停留位置**：本地交付完成，等待用户手机验证；没有后台进程。
- **尚未解决**：手机效果、真实启动/救援行为及可选插件兼容未验证；没有推送或远程发布。
- **下一步**：用户反馈结果后先读取约定、记忆和实际 Git。若需排错，针对反馈复现并修正，不重新整合已完成内容。若确认正常且要求发布，仅向用户 fork 按后续指令操作，不向上游提交。
- 恢复提示语：`请先读取项目根目录的 AGENTS.md 和 MEMORY.md，核对实际文件及 Git 状态，然后继续上次任务。`

详细证据放报告与分析目录；定期去重，保留重要决策，不保存完整聊天日志。

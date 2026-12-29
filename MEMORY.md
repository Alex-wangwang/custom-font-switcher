# 项目记忆与任务交接

最近更新：2026-12-29（Asia/Shanghai）。
当前阶段：v1.6.6.1 整合、核心实机验收及正式发布已完成。
当前状态：整合分支已推送至用户 fork，v1.6.6.1 已公开为正式版并设为 Latest；六附件回读、公开更新入口及 ZIP 摘要验证通过。未向上游提交任何内容，已验收 ZIP 和模块源码保持不变。

## 1. 项目背景、目标和已确认偏好

- 根目录：`D:\E\SoftWare File\ChatGPT\Custom  Font  Switcher`，路径含连续空格；正式源码和 Git 现均在根目录。
- Android Root 字体模块，Shell + HTML / JavaScript WebUI，支持 Magisk / KernelSU / APatch，对接可选工具箱、Hook、Native。
- 用户 fork：`https://github.com/Alex-wangwang/custom-font-switcher`；上游：`https://github.com/ayss2188/custom-font-switcher`。
- 用户原修复针对 HyperOS 状态栏时钟/网速上移，已发布在 `fix/hyperos-clock-metrics / v1.6.5.3`，不是 fork 的 main。
- 用户先要求分析，随后明确同意按建议实施整合；并两次强调仅供自用。**禁止向原作者仓库推送或提交 PR、Issue、评论等任何内容。** 上游只读，推送地址已设 `DISABLED`。
- 默认中文，主动保存记忆，无需反复提醒；约 10 轮/按阶段保存、接近 80 轮交接，每次结束前更新，敏感信息不落盘。约 100 轮中转站限制只能估计，不能依赖压缩。长期规则见 AGENTS.md。
- 用户已确认使用 KernelSU；具体手机型号、系统版本、KernelSU 版本和字体文件名称尚未提供。用户要求先从分支定位，已完成，无需重复追问才能恢复工作。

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
- 2026-12-29 用户报告已在 KernelSU 重新安装测试包，完整重启，重新应用字体，再完整重启：状态栏时钟和网速成功替换为自定义新字体，位置正常，目前表现符合预期。该结果来自用户实际操作与观察，未由助手连接手机或审查日志。
- 同日用户要求“推送正式版”。恢复代理连接并由用户完成 Git Credential Manager 设备授权后，推送当前整合分支至用户 fork；将同一已验收 ZIP 及配套元数据先上传草稿，核验后公开为正式版并设为 Latest。没有向上游写入，也没有创建 PR/Issue/评论。

## 3. 验证及交付产物

| 项目 | 结果 |
| --- | --- |
| Python | 18 个用例通过：度量 6、更新流程 8、构建 2、工作流片段 2。分批验证，初轮失败/超时用例修正夹具与时限后定向复跑成功。 |
| JavaScript | 10 个用例通过，含活跃 WebUI 拒绝上游包、更新失败清理旧状态、通过 Releases API 读取发布信息并核对附件数据。 |
| 语法 | Shell 38、独立 JS 4、内联 JS 3、Python 8、工作流 Shell 5 段通过；PowerShell 构建入口解析通过。 |
| 打包 | 67 文件逐字节与源码一致；CRC、LF、POSIX 路径、必要 755 权限、完整日志、摘要和重复构建一致性通过。 |
| 集成审计 | 相对上游差异正好 10 个预期路径，原 metricsfix 不变，fork/上游历史保留，上游禁止推送。 |
| 核心手机验收 | 用户在 KernelSU 完成安装 → 完整重启 → 重新应用字体 → 完整重启，确认状态栏时钟、网速的自定义字体替换和位置均正常，原故障未复现。证据为用户本会话反馈。 |
| 未验证范围 | 助手未连接设备或检查日志；额外重复启动、组合字体、无字体恢复、实际救援及可选插件没有单独反馈；远程 CI 未运行。 |
| 正式发布 | Release ID `502538476`，v1.6.6.1 为 Latest，draft=false、prerelease=false；6 个附件上传后下载回读及 asset digest 均核对一致。 |
| 公开验证 | 匿名 API 最新版本和活跃 WebUI Release 解析通过；latest/download 下两份更新 JSON 与本地元数据一致，公开 ZIP 下载大小/摘要与实机验收包一致。 |

- 正式 ZIP：`dist/custom-font-switcher-v1.6.6.1.zip`，1,040,440 字节，与实机验收测试包完全相同。
- SHA-256：`66ff629ccfb7dc5fe2f47f1b82acd45f00d9c8733991656e8ce4e679ca7dfa8b`。
- ZIP 对应源码提交：`b01709ee2cebe05b487aff9c4cc0541f3e175a47`；之后的本地文档提交不改变包内容。
- `dist/custom-font-switcher.zip` 是同包兼容文件名；配套更新 JSON、完整日志、版本说明、build-info 和 .sha256 均在 dist。
- 正式发布说明 `dist/notes-stable.md` 已补充 KernelSU 实机验收结果并用于 Release 正文，隐藏更新元数据与同次构建 JSON 一致。发布前核对 ZIP 的 67 个文件与当前 module 源码逐字节一致；未改源码、未重建安装包。
- 正式页面：`https://github.com/Alex-wangwang/custom-font-switcher/releases/tag/v1.6.6.1`。正式标签目标 `a5af6afe8bd4af7067ad7a692e8022cac5872939`；该提交相对 ZIP 构建来源仅增加文档记录，模块内容一致。

## 4. 重要决策及原因

| 日期 | 决策 | 原因 |
| --- | --- | --- |
| 2026-12-29 | AGENTS 存稳定规则，MEMORY 存状态；阶段变化立即保存。 | 跨会话截断恢复，避免重复开发。 |
| 2026-12-29 | 以真实发布包和共同基线整合，保留原修复链。 | 上游 Git 源码落后于发布物。 |
| 2026-12-29 | 修改仅自用，不向上游提交；远程维护仅限用户 fork。 | 用户明确要求。origin 为用户 fork，upstream 禁止推送；正式发布按后续明确指令执行。 |
| 2026-12-29 | 主模块通道与插件通道分开，主模块仅接受用户 fork。 | 防止原版更新覆盖度量修复；保留插件正常更新能力。 |
| 2026-12-29 | 更新 JSON 随同一次构建的 ZIP 发至 Release。根目录暂记录已发布 v1.6.5.3。 | 不提前广告不存在的新包，避免元数据与附件不一致，不依赖先合入 main。 |
| 2026-12-29 | WebUI 优先用 Releases API 解析发布说明内的构建元数据，并核对附件摘要/大小/版本。 | 处理 GitHub 安装包重定向的浏览器跨域限制；实际 GET 已核实 API 返回 Access-Control-Allow-Origin: *。无需改动 main 或新依赖。 |
| 2026-12-29 | 新测试包先手机验证，再决定是否向用户 fork 推送/发布。 | 桌面夹具无法证明真实挂载顺序、启动救援和显示效果；本次已在核心验收及明确发布指令后发布。 |
| 2026-12-29 | 接受用户对 KernelSU 核心流程的实机验收，保留已测试的 v1.6.6.1 安装包和源码，不为记录结果而修改或重建安装包。 | 原目标已按用户观察满足；保留相同包摘要，使后续维护可追溯。用户反馈正常不等于授权远程发布。 |
| 2026-12-29 | 按用户“推送正式版”指令在用户 fork 发布 stable/latest，沿用已验收原包，主分支保持现状。 | 已有核心实机反馈和明确授权；先草稿回读校验，公开入口不依赖 main 同步，避免无关分支改动。 |

## 5. 未完成事项与注意事项

- 核心实机验收已通过用户反馈完成，无需要求用户重复执行相同的安装和重启步骤。额外重复启动、组合字体、无字体恢复、Native / Hook 和救援流程未单独验证，不把其扩大为全部功能通过。
- 新版为 Native 移除 skip_mount 的挂载行为与旧版不同；当前核心手机流程已正常。原厂度量采集内部状态及救援分支没有日志级验证，保留现有实现，发生具体问题再排查。
- 用户要求的本轮推送和正式发布已完成，无等待授权、登录或下载进程，也无未完成的已授权开发任务。未运行远程 CI，现有扩展场景验证边界保持不变。
- 测试进程在 Windows 下较慢，两个度量用例约 57 / 61 秒，测试超时已改 90 秒。使用合成字体及模拟 curl/安装器，不触碰实际手机或真实 Root 安装器。
- PowerShell 用户配置引用缺失的 OneCommanderProfile.ps1；独立命令用 login:false 跳过即可，未修改全局配置。需要配置函数时重新核实。
- GitHub Release 下载曾重置/超时，已用官方 OSS 和 asset API 续传完成并校验；勿将部分 ZIP 当完整文件。版本号相同也应核对实际附件摘要。
- 路径含空格，正确引用；Shell 保留 LF/必要权限；不记录密钥、令牌、凭据或带敏感参数的临时链接。
- 本轮发布连接问题已解决：终端直连 GitHub 曾被重置，用户开启 mihomo 后，通过其本机端口 127.0.0.1:7890 连接成功。仅为本轮命令使用代理，不修改全局 Git/系统代理；随后已创建整合分支和 v1.6.6.1 标签，main 与原修复分支未变化。
- Git Credential Manager 已由用户完成设备授权，正常用户环境已确认 fork 写权限。沙箱内不能读取正常用户的 Windows 凭据，需使用获准的正常用户环境执行发布；不以沙箱内 credential_available:false 判断登录失败。设备码、令牌与密码不落盘、不输出，不要求用户发到聊天。
- 草稿尚无标签时，`releases/tags/<版本>` 可能返回 404；按已创建的 Release ID 查询，不重复创建草稿或覆盖版本。此次公开前查询失败曾在只读阶段停止，随后按 ID 完成。
- 代理共享出口的匿名 GitHub API 曾遇到限流，API 直连匿名验证成功；Git/附件下载仍经本机代理。正式附件与两份公开更新 JSON 均已正常验证。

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
| dist/（忽略） | 当前正式安装包、元数据、摘要及构建来源。 |
| .analysis/releases/、snapshots/（忽略） | 3 份真实包、API 元数据、基线与原修复快照。 |
| .analysis/release-comparison.json、merge-previews/（忽略） | 初始差异和三方试算证据。 |
| .analysis/verify_integration.py、integration-validation.json（忽略） | 包与源码/上游/原修复内容审计，不替代测试命令。 |
| dist/notes-stable.md（忽略） | 已用于正式 Release 的说明，保留 WebUI 所需隐藏更新元数据并补充实机验收。 |
| .analysis/publication_probe.py、publish_stable.py（忽略） | 本轮发布探测及分步草稿/校验/公开脚本；已执行完毕，不对已发布版本重跑 draft/publish。凭据只在内存使用。 |
| .analysis/verify_publication.py、publication-verification.json、published-release.json（忽略） | 正式版匿名公开验证脚本、结果和公开 Release 快照，包含 WebUI 解析、元数据和公开 ZIP 摘要。 |

## 7. Git 与未提交状态

- 根目录现为 Git 仓库；当前分支 `integrate/upstream-v1.6.6`。
- origin：`https://github.com/Alex-wangwang/custom-font-switcher.git`，默认推送目标 origin；upstream 只读获取 `https://github.com/ayss2188/custom-font-switcher.git`，推送 URL 为 `DISABLED`。
- 原修复分支仍为 `d4f4ff03eb880847ea5a344ea39df9da142f3098`；fork origin/main 仍为 `c9aafd641d4b6cdfd94d7e136ea74c6ffe365497`，这两条远程分支未改变。
- upstream/main：`2378f070e21eae04f435bd09492b525d88cd18e5`；v1.6.6 Git 标签为 `6bd8a537c07a0320912f1350870be86647c02f73`，不等同真实发布物源码。
- 本轮本地提交：`4af92be` 合并上游元数据；`b14c7de` 整合源码、通道、打包和测试；`b01709e` 补全浏览器跨域可用的 Releases API 更新读取；另有协作与交接文档提交。恢复时读取实际 HEAD 和状态，不只依赖这里的提交列表。
- 已将 `integrate/upstream-v1.6.6` 推送至 origin 并配置跟踪；正式标签 v1.6.6.1 指向 `a5af6afe8bd4af7067ad7a692e8022cac5872939`。Release ID `502538476` 已公开为 Latest。未向 main、原修复分支或上游推送。
- 源码无未提交业务修改；核心实机验收记录提交为 `5ac94bf`，发布准备记录为 `a5af6af`。正式发布结果在 MEMORY.md、INTEGRATION_REPORT.md 与 FORK_NOTES.md 保存文档提交并推送同一整合分支；恢复时核对实际 HEAD 和差异。dist 与 .analysis 仍忽略保留，不把分析材料纳入推送。

## 8. 下一步与最近交接摘要

- **当前目标**：自用 fork 吸收上游更新，保留 HyperOS 时钟/网速修复；禁止向原作者提交内容。
- **已经完成**：真实包分析、源码整合、28 个测试用例及静态/包内容检查、KernelSU 核心实机验收；整合分支已推送到用户 fork，v1.6.6.1 正式版已设 Latest，六附件及公开更新/下载校验通过。
- **停留位置**：本轮任务完成，等待后续需求；已验收安装包和模块源码不变，无后台进程。
- **尚未解决**：当前无已报告故障；额外场景和救援内部行为未专项验证，远程 CI 未运行。
- **下一步**：收到新需求时读取约定、记忆并核对实际 Git/文件/线上版本；按具体反馈维护，不重复整合、验收或重发 v1.6.6.1。有修改后递增版本再发布，禁止覆盖同版附件，禁止向上游提交。
- 恢复提示语：`请先读取项目根目录的 AGENTS.md 和 MEMORY.md，核对实际文件及 Git 状态，然后继续上次任务。`

详细证据放报告与分析目录；定期去重，保留重要决策，不保存完整聊天日志。

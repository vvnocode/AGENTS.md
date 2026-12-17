# AGENTS.md：跨工具 AI 编程协作规范

一份可移植、可审查、可版本控制的 AI 编程协作规范。以单一 Markdown 文件为规则源，通过符号链接或项目级入口复用于 Claude Code、Codex、Antigravity CLI（原 Gemini CLI）、OpenCode、Cursor、DeepSeek Harness、Pi、Grok Build 等工具。

[快速开始](#快速开始) · [支持矩阵](#支持矩阵) · [接线一个仓库](#接线一个仓库) · [两件套](#两件套) · [项目级接入](#项目级接入) · [更新](#更新规则) · [参与贡献](#参与贡献) · [许可](#许可)

## 项目定位

不同 AI 编程工具使用不同的规则文件名和加载位置，但规则内容往往高度重合。本项目将通用协作规范集中维护在 [`AGENTS.md`](./AGENTS.md) 中，再按各工具约定的文件名进行挂载，从而解决以下问题：

- **单一规则源**：只维护一份正文，避免多个工具配置逐渐分叉。
- **跨工具复用**：同一套工程纪律可以映射到不同工具的用户级或项目级入口。
- **可审查更新**：规则改动通过 Git diff、提交和 Pull Request 留下记录。
- **隐私可控**：仓库版本不包含个人路径、所在地、凭据或内部地址。
- **按项目覆盖**：通用规则作为默认值，具体项目仍可提供更精确的本地约束。

正文文件名取跨工具约定的 `AGENTS.md`（Codex、OpenCode、Cursor、DeepSeek Harness、Pi 都读它），而不是某一家的 `CLAUDE.md`；Claude Code 通过软链到 `~/.claude/CLAUDE.md` 读同一份。仓库 2026-09-08 由 `vvnocode/claude.md` 改名而来。

这不是提示词合集，也不绑定某个模型。它关注的是长期稳定的工程行为：先理解再修改、控制变更范围、用证据验证结果、明确分支与交付流程。

## 规则结构

[`AGENTS.md`](./AGENTS.md) 按主题分为五个部分：

| 部分 | 内容 | 维护方式 |
|---|---|---|
| 偏好与写作 | 回答语言、注释、时间、凭据的处理，回复与文档的写法 | 可按个人或团队需要调整 |
| 最小改动 | 简单优先、只动必须动的 | 尽量保持通用、简洁 |
| 工程纪律 | 任务分级、测试、排障、验证、评审反馈、规格与计划、子代理 | 根据实践结果持续修订 |
| Git 流程 | 分支与 worktree、提交与合入、清理 | 流程政策，可按个人或团队约定调整 |
| 记忆与知识库 | 仓内 `.memory/` 的读写规则、llm-wiki 路由 | 两节各带条件门，没接线的机器上自动失效 |

规则刻意不写工具专有命令。工具名称、加载位置和安装方式统一维护在本 README 中。

最后一部分里的「全局知识工作台（llm-wiki）」一节是可选路由：仅当本机存在 `~/.llm-wiki`（一个指向个人知识工作台实例的软链，由该工作台的 bootstrap 创建）时生效，未安装者整节自动失效，规则文件无需任何本机路径。

## 支持矩阵

下表列出已核对官方规则机制的工具。工具版本会持续变化，实际加载顺序应以对应官方文档为准。

| 工具 | 用户级入口 | 项目级入口 | 全局 Skill 发现根 | 官方说明 |
|---|---|---|---|---|
| Claude Code | `~/.claude/CLAUDE.md` | `./CLAUDE.md`；v2.1.277 起没有 `CLAUDE.md` 时直接读 `./AGENTS.md` | `~/.claude/skills/` | [Memory](https://code.claude.com/docs/en/memory) |
| Codex | `~/.codex/AGENTS.md` | `./AGENTS.md` | `~/.agents/skills/`；旧位置 `~/.codex/skills/` 仍读（0.160.1 实测两处都扫） | [Codex manual](https://developers.openai.com/codex/codex-manual.md) |
| Antigravity CLI（接替 Gemini CLI） | `~/.gemini/GEMINI.md` | `./GEMINI.md` 或 `./AGENTS.md` | `~/.gemini/config/skills/`；CLI 另读 `~/.gemini/antigravity-cli/skills/` 与 `~/.gemini/skills/`；1.5.16 实测也扫 `~/.agents/skills/`（官方未列） | [Rules](https://antigravity.google/docs/rules)、[Skills](https://antigravity.google/docs/skills) |
| OpenCode | `~/.config/opencode/AGENTS.md` | `./AGENTS.md` | `~/.config/opencode/skills/`，也扫 `~/.claude/skills/` 与 `~/.agents/skills/` | [Rules](https://opencode.ai/docs/en/rules/) |
| DeepSeek Harness | `$DSH_HOME/AGENTS.md`，默认 `~/.dsh/AGENTS.md` | `./AGENTS.md` 或 `./CLAUDE.md` | `~/.agents/skills/` | [Agent instructions](https://github.com/deepseek-ai/deepseek-harness/blob/master/packages/context/agent-instructions/README.md) |
| Pi | `$PI_CODING_AGENT_DIR/AGENTS.md`，默认 `~/.pi/agent/AGENTS.md` | `./AGENTS.md`，没有时读 `./CLAUDE.md`；从工作目录逐级向上累加，不需要项目信任 | `~/.agents/skills/`、`~/.pi/agent/skills/` | [Configuration](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/configuration.md)、[Skills](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/skills.md) |
| Grok Build | `$GROK_HOME/AGENTS.md`，默认 `~/.grok/AGENTS.md`；Claude 兼容扫描默认开启，也读 `~/.claude/CLAUDE.md`（2.0.9 实测） | `./AGENTS.md` 与 `./CLAUDE.md` 都读，文件夹要先被信任（2.0.9 实测） | `~/.grok/skills/`，也扫 `~/.agents/skills/` 与 `~/.claude/skills/`（2.0.9 实测）；`~/.cursor/skills/` 文档有列，待核验 | [AGENTS.md](https://docs.grok.com/build/features/project-rules)、[Skills](https://docs.grok.com/build/features/skills-plugins-marketplaces) |
| Cursor | 设置中的 User Rules | `./AGENTS.md` 或 `.cursor/rules/` | 待核验 | [Rules](https://cursor.com/docs/rules) |

Gemini CLI 自 2026-06-18 起对 Gemini Code Assist 个人版、Google AI Pro 与 Ultra 账号停止服务（[Google Cloud release notes](https://docs.cloud.google.com/gemini/docs/release-notes)）；接替它的 Antigravity CLI 沿用同一组规则入口，原有的 `~/.gemini/GEMINI.md` 软链无需改动。

Grok Build 不需要单独的入口，安装脚本也不为它建：它的 Claude 兼容扫描默认开启，直接读安装脚本建好的 `~/.claude/CLAUDE.md`（2.0.9 用 `grok inspect` 核对）。再建一个 `~/.grok/AGENTS.md` 没有收益，还可能有害。两处是指向同一文件的软链时，它只算一份；两处是内容相同的两份副本时，它各加载一次，而 Windows 上没有软链权限时安装脚本正是复制文件。只有关掉了 `[compat.claude] agents` 的机器，才需要自己建一条到 `~/.grok/AGENTS.md` 的软链。项目级文件有三点与别的工具不同：文件夹被信任之后才加载；规则文件是软链且目标在仓库之外的不加载；文档说被 `.gitignore` 忽略的规则文件会跳过，但 macOS 上实测一行 `AGENTS.md` 拦不住：它按 `Agents.md`、`AGENTS.md` 等几种大小写逐个探测，匹配忽略规则时又区分大小写。它还有自带的跨会话记忆，存在 `~/.grok/memory-v2/`，`memory-sync` 目前不同步它，仓内 `.memory/` 对它只靠规则约束。

“支持”表示目标工具能够读取对应入口中的 Markdown 规则，不表示不同工具会以完全相同的优先级、上下文预算或合并算法处理它。项目规则、目录级规则和组织托管规则可能覆盖本文件。

「全局 Skill 发现根」列供 Skill 挂载时参考（本仓 `install.sh` 就按它把 `skills/agent-memory-setup` 挂到三处）：`~/.agents/skills/` 是跨工具约定俗成的 canonical 根，Cline、Dexto、Kimi、Warp、Zed 等只读它；Claude Code 不扫它、只认自己的目录；Codex 现以它为用户级根，`~/.codex/skills/` 作为旧位置仍读。把一个 skill 软链到 `~/.agents/skills/`、`~/.claude/skills/`、`~/.codex/skills/` 三处即可覆盖上表已核验的工具；其中 Antigravity CLI 扫 `~/.agents/skills/` 是 1.5.16 的实测行为，官方文档未列，升级后要复查。标「待核验」的格子尚未按实物核对，不要凭印象填写。本表是这三类路径的唯一正本，其他仓库只链接、不另维护。

## 快速开始

一条命令把仓库 clone 到 `~/.vvnocode/rules`，把 `AGENTS.md` 软链到各工具的用户级规则入口（Claude Code、Codex、Gemini CLI / Antigravity CLI、OpenCode、DeepSeek Harness、Pi），并把 `skills/agent-memory-setup` 软链到三处全局 Skill 发现根。幂等：重跑即更新，已存在的目标只告警不覆盖。

**macOS / Linux**：

```bash
curl -fsSL https://raw.githubusercontent.com/vvnocode/AGENTS.md/main/install.sh | bash
```

**Windows**（系统自带的 Windows PowerShell 5.1 即可）：

```powershell
irm https://raw.githubusercontent.com/vvnocode/AGENTS.md/main/install.ps1 | iex
```

Windows 建文件软链需要开发者模式或管理员权限；没有时脚本改为复制文件并在末尾打上标记，之后每次重跑安装会刷新这些副本。旧 Windows 上 `irm` 报「基础连接已经关闭」时，先执行 `[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072` 打开 TLS 1.2。

脚本行为：

- 托管 clone 在 `~/.vvnocode/rules`（Windows `%USERPROFILE%\.vvnocode\rules`）；环境变量 `RULES_REPO_DIR` 改位置，`RULES_REPO_URL` 改为 fork。按早期 README 装在 `~/.config/vibe-coding-rules` 的，重跑安装会自动搬过来并重指链接。
- 入口已是你自己的规则文件，或指向别处的链接：只告警不动。先把自己的规则并入，再手动换成链接。
- 在本仓 clone 内运行 `./install.sh`（Windows `powershell -ExecutionPolicy Bypass -File .\install.ps1`）：软链直接指向该 clone，不联网、不建托管副本，开发用。
- 向 `~/.claude/settings.json` 与 `~/.codex/hooks.json` 各追加一条 `SessionStart` 钩子：会话开始把 Codex 记忆里属于当前仓库的部分同步进仓内 `.memory/`（未接线的仓库静默跳过）。追加前打印内容，`RULES_NO_HOOKS=1` 跳过。Codex 钩子默认开启，`~/.codex/config.toml` 里弃用的 `[features] codex_hooks` 会被改成 `hooks`（值不变，写了 `false` 只告警）；Codex 每条钩子都要人工信任：首次启动按提示在 Codex 里执行 `/hooks` 信任这条定义，之后 `codex exec "ok"` 打印 `hook: SessionStart` 即生效。Claude Code 的用户级钩子不需批准。
- 把 `skills/agent-memory-setup/pi-extension` 链到 `~/.pi/agent/extensions/agent-memory-setup`：pi 实测不会照规则去读仓内记忆索引，这个只读文件的扩展在会话开始时把 `.memory/MEMORY.md` 放进系统提示，没有 `.memory/` 的仓库不受影响。同样由 `RULES_NO_HOOKS=1` 跳过。
- 卸载：删掉各入口的软链、`~/.pi/agent/extensions/agent-memory-setup`、两处钩子里的 memory-sync 条目，再删 `~/.vvnocode/rules`。
- 脚本纯 ASCII、提示为英文：Windows PowerShell 5.1 的 `irm` 不去 BOM，`-File` 又按本地代码页解码，两条路径同时成立只有纯 ASCII 一种写法。

Cursor 的全局 User Rules 通过设置界面维护，不是稳定的文件挂载入口。需要全局使用时，可将规则正文加入 Cursor User Rules；需要跟随项目版本控制时，使用下方的项目级接入方式。

## 接线一个仓库

全局规则装好后，让某个仓库里的 Claude Code、Codex、dsh、OpenCode、Pi 共用一份指令（`AGENTS.md`，`CLAUDE.md` 只含一行 `@AGENTS.md`）与一份仓内记忆（`.memory/`），在仓库目录下执行：

```bash
~/.vvnocode/rules/skills/agent-memory-setup/setup.sh [仓库路径]
```

Windows：

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.vvnocode\rules\skills\agent-memory-setup\setup.ps1" [仓库路径]
```

脚本同时装一个 `post-checkout` 钩子：之后不管用 `git worktree add`、Claude Code 的 `--worktree` 还是别的工具建 worktree，根工作区被 gitignore 的本机资产（规则文件、`.memory`、`.claude` / `.codex` / `.agents` / `.gemini` / `.opencode` / `.cursor` / `.pi` 整目录或其下被忽略的项、`.mcp.json`、`opencode.json`、`.env` 与 `.env.*`）都会自动共享进去，worktree 里的会话与根工作区效果一致。文件复制、目录软链（Windows 需开发者模式或管理员权限才能建目录符号链接，没有时目录项不共享只告警；不退回目录联接，因为 `git worktree remove` 会穿过联接删掉根工作区的内容）；仓根放 `.worktree-share` 可增删共享项。接线前建的 worktree 手动跑一次 `worktree-share.sh link <worktree路径>`。Codex 自带记忆不关闭，属于该仓的部分由 `memory-sync` 同步为 `.memory/` 下与 Claude 自动记忆同形的条目。dsh 实测不会照规则在会话开头去读记忆索引，脚本另在仓根建一条被忽略的软链 `AGENTS.local.md -> .memory/MEMORY.md`，索引随规则一起进它的上下文，worktree 里由同一个钩子重建；2026-12 之前接线的仓库重跑一次脚本补上。参数、验证方式与各工具的坑见 [skills/agent-memory-setup](./skills/agent-memory-setup/SKILL.md)。

## 两件套

本仓是 vvnocode 两件套之一。两者各管一层、互相独立、安装顺序随意，缺任何一个另一个照常工作：

| 仓库 | 管什么 | 装到哪 | 缺了会怎样 |
|---|---|---|---|
| [AGENTS.md](https://github.com/vvnocode/AGENTS.md)（本仓） | 跨工具全局规则（含「项目记忆」读写规则与 llm-wiki 路由段），以及给任意仓库接线的 skill `agent-memory-setup`（一份指令、一份仓内记忆、worktree 共享钩子、工具记忆同步） | `~/.vvnocode/rules`：规则软链到各工具的用户级规则入口，skill 软链到三处全局 Skill 发现根 | 规则没人下发、仓库不接线：偏好走各工具自带记忆，worktree 里丢本机资产；llm-wiki 的 bootstrap 会自动补装 |
| [llm-wiki](https://github.com/vvnocode/llm-wiki) | 个人知识工作台：跨项目的机制、决策、案例 | 目录自选，`~/.llm-wiki` 软链指过去。它是数据仓、可一机多实例，不进 `~/.vvnocode` | 规则里的「全局知识工作台」整段失效，不查不写 |

运行时只有两处条件门把两者接起来：仓内有 `.memory/` 才读写记忆，本机有 `~/.llm-wiki` 才查写 wiki。原第三件 [vvnocode/skills](https://github.com/vvnocode/skills) 只有 `agent-memory-setup` 一个 skill，2026-09-08 并入本仓后归档；重跑本仓安装命令会把指向旧位置的 skill 链接重指过来。llm-wiki 按其 README 或 `SETUP-FOR-AI.md` 部署。

## 项目级接入

用户级规则适合作为个人默认值。项目级入口有两种用法：个人本地接入可以使用符号链接但不应提交；团队共享规则应将实际文件内容加入项目并纳入版本控制，不能提交指向个人配置目录的绝对符号链接。

个人本地接入可根据目标工具选择它识别的文件名：

```bash
# 先设置本仓库中规则源的绝对路径。
RULES_FILE="$HOME/.vvnocode/rules/AGENTS.md"
PROJECT_ROOT="/path/to/project"

# 只创建本机实际使用的入口，不覆盖已有项目规则，也不要提交这些绝对路径链接。
ln -s "$RULES_FILE" "$PROJECT_ROOT/CLAUDE.md"  # Claude Code
ln -s "$RULES_FILE" "$PROJECT_ROOT/AGENTS.md"  # Codex、OpenCode、Cursor、DeepSeek Harness、Pi
ln -s "$RULES_FILE" "$PROJECT_ROOT/GEMINI.md"  # Gemini CLI、Antigravity CLI
```

团队共享时，应把适用的通用规则复制或整理到项目自己的规则文件中，再提交该实际文件。这样每个协作者检出仓库后都能获得相同配置，也可以在项目内独立审查后续变更。

项目级接入前需要注意：

1. **先检查现有文件**：项目自己的 `CLAUDE.md`、`AGENTS.md` 或 `GEMINI.md` 通常包含不可替代的构建和测试命令，不应直接覆盖。
2. **选择适当作用域**：个人偏好不一定适合提交给团队；团队仓库应保留可共同执行的规则。
3. **理解优先级**：嵌套目录、组织策略和工具设置可能提供更高优先级的指令。
4. **避免重复加载**：同一工具只保留一个明确入口，除非其官方机制要求分层规则。

如果项目已有规则文件，更稳妥的方式是摘取本仓库中的通用章节，或在工具支持导入语法时显式引用，而不是替换整个文件。

记忆与指令是两回事：规则文件只约束「仓内 `.memory/` 存在时怎么读写」，不负责搭建。让 Claude Code、Codex、dsh、OpenCode、Pi 在同一仓库共用一份 `AGENTS.md` 与一份仓内记忆的接法（引用行、`autoMemoryDirectory`、Codex 记忆同步、信任门禁、worktree 共享钩子），见本仓 [skills/agent-memory-setup](./skills/agent-memory-setup/SKILL.md)，一键脚本见上文「接线一个仓库」。

## 更新规则

重跑安装命令即可：托管副本快进更新，所有挂载入口随后读取新内容。想先审查再更新：

```bash
RULES_HOME="$HOME/.vvnocode/rules"
git -C "$RULES_HOME" fetch origin
git -C "$RULES_HOME" diff HEAD..origin/main -- AGENTS.md README.md
git -C "$RULES_HOME" merge --ff-only origin/main
```

全局规则会影响多个项目。不要在未审查 diff 的情况下自动定时更新。

## 自定义与分叉

推荐通过 Fork 维护个人或团队版本：

1. 在「偏好与写作」和「Git 流程」两部分调整语言、注释、时区和协作流程。
2. 保持通用原则不依赖某个模型或工具命令。
3. 将项目特定的构建、测试和部署指令留在项目仓库。
4. 删除不适用于自身工作流的规则，避免指令之间互相冲突。
5. 提交前检查用户名、家目录、内部域名、令牌和凭据是否已经移除。

仓库的 [`.gitignore`](./.gitignore) 已排除常见本地配置、环境变量、私钥、凭据文件和临时 worktree，但忽略规则不能代替提交前审查。

## 仓库结构

```text
.
├── .gitignore   # 本地配置、凭据和临时文件的忽略规则
├── AGENTS.md    # 跨工具复用的唯一规则源
├── evals/       # 规则回归集：带规则与不带规则对照运行同一批场景，判断某条规则是否还需要
├── install.sh   # 一键安装（macOS / Linux）：clone 到 ~/.vvnocode/rules，软链各规则入口与 skill
├── install.ps1  # 一键安装（Windows），纯 ASCII
├── LICENSE      # CC0 1.0 Universal 完整法律文本
├── README.md    # 安装、兼容性、维护和贡献说明
├── skills/
│   └── agent-memory-setup/   # 单仓接线 skill：setup.sh/.ps1、worktree-share.sh/.ps1、post-checkout 钩子模板、pi 扩展、Codex 探针
└── tests/       # 安装、接线、worktree 共享脚本与回归集运行器的离线契约测试：python3 -m unittest discover -s tests
```

`.ps1` 测试需要 `pwsh`（或 Windows PowerShell），pi 扩展的测试需要能直接加载 `.ts` 的 `node`（22.18 起），没有则自动跳过；三个 Windows 专属用例（钩子端到端、已有联接只告警、删 worktree 不伤根工作区）只在 Windows 上运行。Windows 上 `.sh` 套件整体跳过（`.sh` 不是 Windows 的支持路径）。

无需额外维护 changelog 文档。历史变更由 Git 提交记录保存；长期有效的安装方式和兼容性结论维护在本 README 中。

## 设计原则

- **规则正文与工具适配分离**：正文描述行为，README 描述如何加载。
- **默认值与项目约束分离**：全局规则提供基线，项目规则负责具体命令和架构事实。
- **可验证性优先**：所有“完成”“修复”“通过”都应有本轮执行证据。
- **最小必要修改**：每一处变更都应能够追溯到明确需求。
- **条文带理由，底线之外留裁量**：能力强的模型会从理由泛化，绝对化的命令只会被过度执行。工程纪律的条文与现场冲突时，由模型说明理由后按判断走；三条底线和写明要用户确认的地方不在裁量之内。
- **行为类条款有保质期**：矫正模型行为的条款是在替某一代模型的短板说话，换主力模型时复核，不带规则也做得到的就删除；偏好、流程政策、授权边界与环境事实不在此列。复核用 [`evals/`](./evals/README.md) 的场景集：带规则与不带规则各跑几次，按结果增删。至今复核过三轮，每轮都跑了对照。2026-10 以 Claude Opus 5.5、Fable 5.1 与 GPT-6 系列为主力模型，依据 Anthropic 的 [Prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices)、OpenAI 的 [Rethinking skills and prompts for GPT-6 Astra](https://developers.openai.com/blog/rethinking-skills-and-prompts-for-gpt-6-astra) 与 Claude Code 的 [CLAUDE.md 编写建议](https://code.claude.com/docs/en/memory#write-effective-instructions)，正文由 239 行减到 123 行，合入后在 Opus 5.5 上跑过对照。2026-11 以 Claude Fable 5.2、Opus 5.5 与 GPT-6 系列为主力模型，新增的依据是 Anthropic 的 [Fable 5.2 提示词指引](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2) 与 superpowers v7.0.2 的发布说明：逐条核对后没有发现过时的条款，只去掉几处重复，并按主题重排为五个部分。2026-12 的第三轮改用本机会话作依据：统计近一个月各工具的会话记录，对照各项目记忆里用户纠正过的做法，回归集第一次在 Fable 5.2 上跑。结果是没有可删的条款，也没有重排结构；按会话里实际出过的问题改了五处，其中「最小改动」的第一条重写，并新增三个回归场景。
- **安全公开**：公开版本不包含个人身份信息、机器路径或秘密材料。

## 参与贡献

欢迎通过 Issue 或 Pull Request 改进规则。提交前请确认：

- 变更适用于多个项目或工具，而不是单个仓库的偶然需求。
- 新规则解决了明确问题，并且没有与现有条目重复或冲突。
- 矫正模型行为的新规则附一个能复现该问题的 [`evals/`](./evals/README.md) 场景；模型第二次犯同样的错再加，而不是预防性地加。
- 工具路径、文件名和加载行为附有官方文档依据。
- 文档示例不会覆盖用户已有配置，也不包含真实凭据或个人路径。
- Pull Request 说明包含修改原因、影响范围和验证方式。

涉及工具兼容性的变更，请同时更新支持矩阵和安装示例。

## 来源与致谢

- 最小改动：节选自 [multica-ai/andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills) 的 `CLAUDE.md`，保留「简单优先」「外科手术式修改」两条并压缩；「编码前先思考」无门槛的提问要求与工程纪律里有门槛的版本相抵（其中「说明假设」「指出更简单的方案」两点并入工程纪律），「目标驱动执行」要求的定标准、循环验证在当前主力模型上已成默认，两条于 2026-10 移除。2026-12 重写了「简单优先」一条：原来的几句通用告诫在回归集上不带规则也做得到，换成会话里实际被纠正过的情形（现成的方案先用、不把用户举的例子当规格），并写明配置和文档同样适用；「外科手术式修改」一条未动。
- 工程纪律：提炼自 [obra/superpowers](https://github.com/obra/superpowers) v6.3.0，「plan 只记决策、不誊写代码」一条跟进其 v6.4.2。2026-11 对照到 v7.0.2：其后的改动集中在设计讨论环节（按工作量分级、不拿流程性的事问用户），与本文件的三档流程方向一致，没有要跟进的条款。本文件始终加载，只保留始终有效的纪律，不照搬插件按需加载时的完整仪式。

这些来源提供方法论基础，本仓库负责跨工具适配、中文维护和公开版本的隐私处理。

## 许可

除另有说明及明确标注来源的第三方材料外，本仓库中项目贡献者拥有权利的原创内容采用 [CC0 1.0 Universal](./LICENSE)：任何人均可复制、修改、组合和再发布，也可用于商业用途，不要求署名。

本 README 中明确注明上游来源的翻译、改编内容，以及链接指向的第三方材料，不会因为本项目采用 CC0 而被重新授权；这些内容仍受其各自权利状态和适用条款约束。CC0 只能放弃或许可贡献者实际拥有的权利。

新增 `LICENSE` 不需要重写 Git 历史。它表示项目维护者从包含该文件的版本开始，对其有权处分的现有及后续原创贡献适用 CC0。

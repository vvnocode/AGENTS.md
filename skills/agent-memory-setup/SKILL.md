---
name: agent-memory-setup
description: Use when a repo is worked on by more than one coding agent (Claude Code, Codex, Antigravity CLI, dsh, opencode, pi …) and their instructions or memory sit in separate places — AGENTS.md is present but Claude ignores it, agent memory lands in the home directory, switching tools loses accumulated context, setup.sh was run but one tool still ignores the shared instructions or memory, or a new machine needs the same setup reproduced in one step.
---

# 多 Agent 共用项目指令与仓内记忆

## 核心

一份指令、一份仓库内记忆，每个工具都指向它。做法是四件事：`AGENTS.md` 当正本、`CLAUDE.md` 只放一行 `@AGENTS.md` 引用；记忆放仓内 `.memory/` 随代码提交；能改记忆目录的工具用配置指过来，不能改的让它照常写、再由 `memory-sync` 按 cwd 把属于本仓的部分同步回来；再把记忆读写规则写进 `AGENTS.md`。**各工具强度不对等**：Claude 可以用配置硬指定记忆目录；Codex 的记忆目录写死在 `$CODEX_HOME/memories`，照常开启，属于本仓的部分同步为 `.memory/` 下的普通条目（见「工具记忆同步」），它自己往 `.memory/` 写则靠指令约束；dsh、opencode 与 pi 没有自带的跨会话记忆，Antigravity CLI 也未观察到，全靠指令。其中 dsh 实测不会照指令在会话开头去读索引，setup 另建一条软链让索引随规则一起载入（见「dsh 会话开头的记忆索引」）；pi 同样不照做，由 install 链入的全局扩展载入（见「pi 会话开头的记忆索引」）。

搭建本身由 `setup.sh` / `setup.ps1` 一次做完，脚本写下什么、为什么那样写见脚本各步骤的注释；它顺带装一个 post-checkout 钩子，让之后建的每个 worktree 与根工作区效果一致（见「worktree 里效果不变」）。本 skill 的主体是脚本之后的部分：怎么验证各工具真的生效、生效不了通常卡在哪。

## 机制对照

| | Claude Code | Codex | Antigravity CLI | dsh | opencode | pi |
|---|---|---|---|---|---|---|
| 读项目指令 | 有 `CLAUDE.md` 时只读它；v2.1.277 起仓库及上级目录没有 `CLAUDE.md` / `CLAUDE.local.md` 时才直接读 `AGENTS.md` | 只读 `AGENTS.md` | `AGENTS.md` 或 `GEMINI.md`，从工作目录到仓根逐级累加；不读 `CLAUDE.md` | `AGENTS.md` 与 `CLAUDE.md` 都加载（内容相同只留一份），另加载本地 overlay `AGENTS.local.md`、`CLAUDE.local.md`；从项目根到工作目录逐级累加 | 只读 `AGENTS.md` | 每个目录取 `AGENTS.override.md`、`AGENTS.md`、`CLAUDE.md` 里先找到的一个，从文件系统根到工作目录逐级累加；同一文件经软链重复出现只算一次；不受项目信任限制 |
| 自带跨会话记忆 | 有；目录可改：`autoMemoryDirectory` | 有；目录**不可改**，固定 `$CODEX_HOME/memories`，由 `memory-sync` 按 cwd 同步为仓内 `.memory/` 普通条目 | 未观察到（1.5.16） | 无 | 无 | 无 |
| 会话开头的记忆索引 | 自动载入 | 靠规则里的「先读索引」 | 靠规则 | setup 建的 `AGENTS.local.md` 软链，随规则载入（0.2.2-rc.5 实测） | 靠规则 | install 链入的全局扩展，随系统提示载入（1.10.0 实测） |
| 记忆读写规则来源 | 自身系统提示 + `AGENTS.md` | 仅 `AGENTS.md` | 仅 `AGENTS.md` | 仅 `AGENTS.md` | 仅 `AGENTS.md` | 仅 `AGENTS.md` |
| 用户级指令 | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` | `~/.gemini/GEMINI.md` | `$DSH_HOME/AGENTS.md`（默认 `~/.dsh/`） | `~/.config/opencode/AGENTS.md` | `$PI_CODING_AGENT_DIR/AGENTS.md`（默认 `~/.pi/agent/`） |
| 项目级配置 | `.claude/settings.local.json` | `.codex/config.toml`（**需项目被信任**） | 无需 | 无 | 无需 | `.pi/`（**需项目被信任**） |
| 全局 Skill 发现根 | `~/.claude/skills/` | `~/.agents/skills/`；旧位置 `~/.codex/skills/` 仍读（0.160.1 实测两处都扫） | `~/.gemini/config/skills/`、`~/.gemini/antigravity-cli/skills/`、`~/.gemini/skills/`；1.5.16 实测也读 `~/.agents/skills/`（官方未列） | `~/.agents/skills/` | `~/.config/opencode/skills/`、`~/.claude/skills/`、`~/.agents/skills/` | `~/.agents/skills/`、`~/.pi/agent/skills/` |

「记忆读写规则来源」一行是关键：只有 Claude 自带「先读索引、按 frontmatter 写」的系统提示，其他工具只有规则文件里写了才会做。规则放在**用户级**最省事：一份跨工具规则仓软链到上表「用户级指令」六处，写一次「仓内 `.memory/` 存在时怎么读写」，所有仓库生效（参考 [vvnocode/AGENTS.md](https://github.com/vvnocode/AGENTS.md) 的「项目记忆」节）。没有全局规则的仓库才需要把规则写进仓内 `AGENTS.md`（`setup.sh --with-rule`）。

## 一键执行

macOS / Linux，在目标仓库根目录运行或传路径：

```bash
./setup.sh [仓库路径] [--with-rule]
```

Windows，系统自带的 PowerShell 5.1 即可：

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.agents\skills\agent-memory-setup\setup.ps1" [仓库路径] [-WithRule]
```

参数含义、不装 skill 直接用 curl / irm 执行的写法见同目录 README.md。跑完按输出做两件人工事：往 `~/.codex/config.toml` 追加信任片段（用 Codex 才需要），然后按下一节逐工具验证。脚本只告警不动的冲突要人工处理，最常见的是 `AGENTS.md` 与 `CLAUDE.md` 都是普通文件且内容不同：把 `CLAUDE.md` 并入 `AGENTS.md`，再把 `CLAUDE.md` 改为只含引用行。

## 验证

- Claude：在仓库目录开会话，问「不用工具，复述项目指令里关于记忆写入位置的那条」；答不出就是 `CLAUDE.md` 没加载。
- Codex：`./codex-effective-config.py <仓库绝对路径>`（Windows：`python codex-effective-config.py <路径>`）。它走 app-server 的 `config/read` 按 cwd 解析项目层，并抓 stderr 里的未信任警告。结论行三选一：`√` 项目层已加载、`×` 该目录未被信任所以项目级 `.codex/` 整体没加载、`·` 该目录压根没有项目级 `.codex/config.toml`（打印的是全局层的值）。`memories` 的取值只作参考，别拿「三项是否为 false」当判据（Codex 自带记忆现在照常开启）。**不要用 `codex doctor`**，它只报全局值。
- dsh / opencode / pi：开会话问同一问题，它们读 `AGENTS.md`。
- dsh 的记忆索引：在仓库目录开一个会话、发一句话，再回读最新的会话记录，输出大于 0 即索引已随规则载入，0 即没有（记录是多帧 zstd，要用命令行的 `zstd` 解）：

  ```bash
  zstd -dc "$(ls -t ~/.dsh/sessions/*/*/session*.jsonl.zstd | head -1)" | grep -c 'Instructions from: AGENTS.local.md'
  ```
- pi 的规则与记忆索引：交互界面启动时，`[Context]` 下列出加载的规则文件，`[Extensions]` 下有 `agent-memory-setup`。要看实际注入的内容，发一句话再回读最新的会话记录。第一条命令列出实际注入的规则文件，第二条输出大于 0 即索引已载入：

  ```bash
  f=$(ls -t ~/.pi/agent/sessions/*/*.jsonl | head -1)
  grep -o '<project_instructions path=\\"[^"\\]*' "$f" | sort -u
  grep -c '<memory_index>' "$f"
  ```
- Antigravity CLI：同样开会话问。要看它实际注入了什么，读会话库 `~/.gemini/antigravity-cli/conversations/<会话 id>.db`（SQLite），系统提示原文在 `gen_metadata.data` 里；交互界面的 `/skills` 也按来源列出 skill。规则全文是否完整要按字节截出 `<RULE[...]>` 块体与源文件比对，`strings` 会丢中文。

  ```bash
  mkdir -p /tmp/agy && cp ~/.gemini/antigravity-cli/conversations/<id>.db* /tmp/agy/ && cd /tmp/agy   # 连同 -wal、-shm 复制，不动原库
  sqlite3 <id>.db "select writefile('g'||idx||'.bin', data) from gen_metadata"
  grep -a -o -h '^<RULE\[[^]]*\]>' g*.bin | sort -u                            # user_global 是全局规则，其余是项目规则的路径；锚定行首，避开会话正文里引用的同名字样
  grep -a -o -h -E '^- [a-z0-9_-]+ \(/[^)]*SKILL\.md\)' g*.bin | sort -u      # 每个 skill 的名字与来源路径
  ```

- 记忆可见性：在 `MEMORY.md` 放一条带口令的索引行，问各工具读到几条。
- Codex 记忆同步：`memory-sync.sh <仓根>`（Windows：`memory-sync.ps1`）后 `ls .memory/codex-*.md`，`MEMORY.md` 末尾出现 `<!-- codex-sync:begin -->` 段。无输出、无文件多半是 Codex 还没生成，见陷阱表。
- 全局钩子：Codex 里 `/hooks` 应列出 memory-sync 且已信任；`codex exec "ok"` 启动时逐行打印 `hook: <事件>`，出现 `hook: SessionStart` 与 `Completed` 即生效（未信任的钩子不出现在这些行里）。Claude Code：`/hooks` 在 User Settings 下列出该条，`claude --debug` 的日志 `~/.claude/debug/latest` 记 `hook_execution_start`。

## 陷阱

| 陷阱 | 后果 | 应对 |
|---|---|---|
| 没有 `CLAUDE.md` | v2.1.277 之前的 Claude Code 完全不读项目规则，**无任何提示**；之后的版本会直接读 `AGENTS.md`，但加一份 `CLAUDE.local.md` 又会让它不再读，部分会话（升级后的首个会话等）也读不到 | 保留一行 `@AGENTS.md`：各版本都生效，官方说明引用行不会让 `AGENTS.md` 被加载两次 |
| `CLAUDE.md` 是入库的软链 | Windows 检出后变成只含 `AGENTS.md` 的文本文件，Claude 读到的是这四个字 | 改为 `@AGENTS.md` 引用行，脚本会自动迁移 |
| Codex 项目未被信任 | `.codex/` 的 config、hooks、exec policies **整体**不加载（skills 仍加载），**静默失效**，只在 app-server 的 stderr 报一行 | `~/.codex/config.toml` 的 `[projects."<仓库绝对路径>"]` 下加 `trust_level = "trusted"`，脚本收尾按实际路径打印；仓库改路径要重做 |
| 拿 `codex doctor` 当证据 | 只报全局配置，得出反向结论 | 用 `codex-effective-config.py` |
| 刚说完就去查 `.memory/codex-*.md` | Codex 记忆是后台异步生成：会话空闲数小时后才总结，配额低于门限还会跳过；同步只能搬已生成的 | 先看 `~/.codex/memories/rollout_summaries/` 有没有本会话的文件：没有就是 Codex 还没生成，不是同步问题 |
| 手改 `codex-*.md` 或它的索引行 | 索引段每次整段重生成，手改的索引行会被覆盖；正文改了会留下（已存在的文件不重写），但它不再是 frontmatter 登记的那句 Codex 原话，文件名也对不上 | 要修正就删掉该文件另写一条正常记忆，删掉的条目不会重建（见「工具记忆同步」的删除一项）；索引段之外的行不会被动 |
| Codex 钩子未信任 | 新加或改过的钩子定义在 `/hooks` 信任前**静默**不执行，`codex exec` 的 `hook:` 行里没有它 | 启动 Codex 按提示打开 `/hooks` 审核并信任；信任按定义哈希记在全局 `config.toml` 的 `[hooks.state]`，命令变了要重新信任 |
| 全局 `[features] hooks = false` | Codex 不加载任何钩子 | 钩子默认开启，去掉该行；install 只告警不代开。旧名 `codex_hooks` 已弃用，install 会改成 `hooks` 并保留原值 |
| Codex Memories 没开 | 全局 `[features] memories = true` 缺失（默认关，EEA / 英国 / 瑞士不可用），`~/.codex/memories` 为空，同步永远无内容 | setup 收尾会提示；在全局 `config.toml` 或 App 设置里开，脚本不代开 |
| 接线前建的 worktree | 没经过钩子，根工作区未入库的规则文件、`.memory`、项目级 skills、`.codex/config.toml` 都不在 | `git worktree add` 只检出入库文件：手动执行一次 `worktree-share.sh link <worktree路径>`（Windows 用 `.ps1`），见下节 |
| 仓库设了 `core.hooksPath` 或已有别人的 `post-checkout` | setup 不覆盖，钩子没装，新 worktree 不共享 | 按 setup 输出的接入指引，在那份钩子的 flag=1 分支末尾追加一行调用 `worktree-share.sh` |
| `.git/hooks/post-checkout` 是悬空软链（如旧版 llm-wiki bootstrap 链到后来被删除的 `scripts/hooks/post-checkout`） | setup 只告警、不写入，钩子没装；照常写入会跟随软链，在工作区建出未跟踪的钩子文件 | 确认该软链无用后删除，再重跑 setup |
| 团队仓里接线文件未入库也未忽略（`git status` 里是 `??`） | 脚本视为待提交、不共享，只告警 | 要么提交，要么写进仓库本地的 `.git/info/exclude`（不碰团队 `.gitignore`）再建 worktree |
| Windows 没开开发者模式、也不是管理员 | 建不了目录符号链接：`.memory`、skills 目录不共享，脚本逐项告警；`.claude` 等工具配置目录退回到只复制其下的文件（如 `.codex/config.toml`），子目录仍不共享。`AGENTS.local.md` 是文件符号链接，同样建不出来，setup 与共享脚本都只告警、不退回复制 | 设置 → 开发者选项 → 开发者模式，或提权后重跑 setup 与共享脚本。不要手工建目录联接顶上：git 2.37.3 实测 `git worktree remove` 会穿过联接删掉根工作区的内容；符号链接则安全（`git worktree remove`、`rm -rf`、`rmdir /s` 都只删链接） |
| 仓根已有自己的 `AGENTS.local.md` | setup 不覆盖、只告警，dsh 会话开头不带记忆索引 | dsh 只认这个文件名：把原内容并到 `AGENTS.md` 或别处，删掉后重跑 setup。不要改用 `CLAUDE.local.md`，Claude Code 也读它，索引会进它的上下文两遍 |
| 仓根 `AGENTS.md`、`CLAUDE.md` 与记忆索引合计超过 65,536 字节 | dsh 每条指令链有字节预算，超出时先丢最宽泛的文件，即仓根 `AGENTS.md`，只在给模型的规则消息里留一行 `Workspace instruction budget 65536 bytes: omitted AGENTS.md`（0.2.2-rc.5 实测） | setup 在超预算时不建软链；建好之后才长过预算的要自己留意：`cat AGENTS.md CLAUDE.md .memory/MEMORY.md \| wc -c`，索引保持一行一条，超了就精简后重跑 setup |
| 2026-12 之前接线的仓库 | 没有 `AGENTS.local.md` 这条软链，dsh 会话开头仍然不带记忆索引 | 重跑一次 setup（幂等，只补缺）；已有的 worktree 再跑一次 `worktree-share.sh link <worktree路径>` |
| pi 的项目没被信任 | 仓内 `.pi/` 与 `.agents/skills/` 不加载；`pi -p`、JSON、RPC 模式不会弹确认，默认**静默跳过**，同名 skill 退回用全局那份。规则文件和记忆索引不受影响 | 在该仓库的 pi 里执行 `/trust`，或启动时加 `-a`；想全部放行就在 `~/.pi/agent/settings.json` 设 `"defaultProjectTrust": "always"` |
| 仓内 `.agents/skills/` 与全局有同名 skill（如 llm-wiki 的专项实例） | pi 每次启动在 `[Skill warnings]` 下各列一条 `collision`，项目已信任时用仓内那份，全局的标 `skipped` | 预期行为，不用处理 |
| pi 用 `-ne`（`--no-extensions`）启动，或安装时设了 `RULES_NO_HOOKS=1` | 扩展没加载，会话开头不带记忆索引 | 去掉该参数；或不带该变量重跑根目录 `install.sh` |
| 规则只写在 Claude 那侧 | Codex / Antigravity CLI / dsh / opencode / pi 不知道 `.memory/` 存在，各写各的或不写 | 不能省：全局规则或 `--with-rule` 二选一 |
| 规则文件超过 24,000 字节 | Antigravity CLI 按行截断单个规则文件，丢的是文件末尾；终端**不提示**，只在系统提示里留 `<truncated N bytes>`、在 `~/.gemini/antigravity-cli/cli.log` 记一行 `Rule file … truncated` 告警。全局与常驻规则合计超过 2 万 token 时，最大的文件降级为一行路径指针 | 控制规则正本体积；改大后 `grep truncated ~/.gemini/antigravity-cli/cli.log`，或按「验证」里的会话库方法比对注入全文 |
| 全局规则只挂了部分工具 | 漏挂的工具（常见是 opencode 的 `~/.config/opencode/AGENTS.md`）永远读不到规则 | 按上表「用户级指令」六处逐一核对软链 |

## dsh 会话开头的记忆索引

规则里那句「会话开始先读 `.memory/MEMORY.md`」在 dsh 里没有被照做：2026-12 核对本机近 30 天的会话，工作目录带记忆索引且有用户轮次的 16 个会话，没有一个在第一轮读了它。规则是加载了的，会话的工作目录也就是项目根。dsh 把规则文件放进一条用户消息，排在首条用户消息之后，包装语是「适用时作为参考」；模型拿到任务就直接去搜仓库。这几个因素里哪一个起决定作用没有做对照，所以没有去改规则的措辞，而是让索引自己进上下文。

setup 第 6 步在仓根建一条相对软链 `AGENTS.local.md -> .memory/MEMORY.md`，并让它被 git 忽略。忽略规则写在仓库本地的 `.git/info/exclude`，不改入库的 `.gitignore`：这条软链只在本机有意义，而 `.gitignore` 在团队仓里是别人的文件；仓库已有规则能忽略它（如 `*.local.md`）时什么都不写。dsh 默认把项目根到工作目录各级的 `AGENTS.local.md` 当本地 overlay 随规则一起加载，并跟随软链，索引于是出现在基线规则消息里，早于第一次模型请求。别的工具不受影响：Claude Code 与 Grok Build 的文档写明不读这个文件名，Codex、opencode、Antigravity CLI 的可执行文件里没有这个文件名。

- **为什么是软链**：副本在索引更新后就过期。目标写成相对路径，仓库换路径后仍有效，在 worktree 里按同一文本重建就指向那里的 `.memory`。Windows 建文件软链需要开发者模式或管理员权限，没有时不建、只告警，不退回复制。
- **没走的两条路**：dsh 的钩子桥接插件 `@deepseek-ai/dsh-hooks-claude-code` 不随默认安装分发，要装进用户的全局 profile，配置是进程级的、不按项目发现，而且按它自己的说明，`SessionStart` 钩子脱离运行，给出的上下文可能赶不上第一次请求。加载候选的文件名不允许带路径分隔符，没法把 `.memory/MEMORY.md` 直接配成候选。
- **预算**：dsh 给每条指令链 65,536 字节（默认值），超出时先丢最宽泛的文件，也就是仓根 `AGENTS.md`。三个文件合计超过这个数时 setup 不建软链；建好之后索引才长过预算的，重跑 setup 时告警，见陷阱表。
- **重复载入**：会话从根工作区读写到某个 worktree 目录下的文件时，dsh 会把那里的规则文件连同索引再载入一次。
- **实测范围**：dsh 0.2.2-rc.5，macOS，经 ACP 起的会话；本机 web 与桌面端的会话记录里候选文件名的配置与它相同。Windows 上的两个 `.ps1` 只在 macOS 的 pwsh 上跑过契约测试。升级 dsh 后按「验证」里的命令复查。

## pi 会话开头的记忆索引

pi 把规则文件放进系统提示，但「会话开始先读 `.memory/MEMORY.md`」这一句同样没有被照做。2026-12 在一个 122 个文件的仓库里做过对照，任务是加一个函数，记忆里有一条会影响函数命名的约定：只挂规则时 gpt-sol 与 gpt-astra 各跑 3 次，6 次都没有读记忆；把索引放进系统提示后，有效的 5 次都去读了对应条目并照着命名。仓库很小时模型列目录会顺带看到 `.memory`，看起来像是照做了，不能当证据。

补法是一个只读文件的全局扩展 `pi-extension/index.ts`，由根目录 `install.sh` / `install.ps1` 链到 `~/.pi/agent/extensions/agent-memory-setup`（`RULES_NO_HOOKS=1` 跳过）。它在会话开始时从工作目录向上找到 git 仓根，把那里的 `.memory/MEMORY.md` 作为 `memory_index` 一节加进系统提示。装一次对所有已接线的仓库生效，仓库不用重跑 setup；子目录和附属 worktree 里启动也有效。

- **每个会话只读一次**：新建、恢复会话或 `/reload` 时重读。会话中途索引变了不跟，否则系统提示跟着变，提示缓存会失效。
- **没走的路**：在仓内建 `.pi/APPEND_SYSTEM.md` 软链指向索引，与 dsh 的做法更像，但它要项目先被信任，只在仓根启动时有效，还会顶掉用户自己的全局 `APPEND_SYSTEM.md`。`AGENTS.override.md` 是替换同目录的 `AGENTS.md`，不是追加，不能用。
- **不做**：扩展不触发 `memory-sync`。Codex 记忆仍由 Claude 与 Codex 的会话开始钩子同步，pi 读到的是上一次同步后的结果。
- **实测范围**：pi 1.10.0，macOS，交互界面、`-p` 与 RPC 三种模式。Windows 侧的 `install.ps1` 只在 macOS 的 pwsh 上跑过契约测试。扩展依赖 pi 的 `session_start`、`before_agent_start` 事件与可写的 `systemPromptOptions.sections`；最后一项更新日志没写明从哪版开始，最早在 1.2.0 提到，更早的版本不保证可用。升级 pi 后按「验证」里的命令复查。

## 工具记忆同步

有自带记忆的工具照常写它的默认位置，不关闭；`memory-sync` 把其中属于本仓库的部分同步成 `.memory/` 下与 Claude 自动记忆**同形**的条目，任何只会读 `.memory/` 的 Agent 不必知道 Codex 的存在。目前只有 Codex 需要同步：Claude 已由 `autoMemoryDirectory` 直接写进项目，dsh、opencode 与 pi 没有自带记忆，Antigravity CLI 也未观察到。

- **来源与归属**：`$CODEX_HOME/memories/raw_memories.md`（按线程分块）与 `rollout_summaries/*.md`（按会话一文件），每条带 `cwd`；`cwd` 等于仓根、等于该仓任一现存 worktree、或位于 `<仓根>/.worktrees/`、`<仓根>/.claude/worktrees/` 之下的算本仓。
- **粒度与格式**：Codex 的每个列表项就是一条记忆，一条一文件平铺在 `.memory/` 根下，frontmatter 只有 `name`、`description`、`metadata.type` 加溯源字段 `source: codex`、`thread_id`、`observed_at`；正文是 Codex 原句加一行来源。**只收做事方式**：`Preference signals` 与 `Failures and how to do differently` → `feedback`；`Reusable knowledge` 是事实结论，按「记忆记做事方式、结论进 wiki / docs」的分工**不落地**（原文仍在 Codex 自己的记忆里，有新增时在同步输出里报跳过条数）。`References` 与 `rollout_path` 丢弃。
- **文件名** `codex-<句子开头 12 字>-<hash6>.md`，`hash6` 是句子归一后的 sha256 前 6 位：文件名能一眼看出内容、与手写条目同风格，去重仍靠哈希——同一句子跨来源、跨线程只一条，Codex 重排列表项不产生重复文件，已存在的文件不重写。既有条目按**归一句子**认领：命名方案变了就改名，不会留下两份（旧的 `codex-<task_group>-<hash10>` 会在下次同步时自动改名）。线程有 raw 块时它的会话摘要整份不取（raw 块是 Codex 对同一 rollout 做的记忆提取，摘要是叙事复述，换个说法的同一事实按句子去重抓不到），没有 raw 块的线程才用摘要。不删除来源已消失的条目。
- **索引**：`MEMORY.md` 末尾 `<!-- codex-sync:begin -->` / `<!-- codex-sync:end -->` 之间每条一行，与普通索引行同形，按日期倒序，封顶 60 行（Claude 开局只读索引前 200 行，用户自己的条目排前面）；段外内容一字不动。
- **删除**：要丢掉某条同步条目，直接删文件。脚本在 `.memory/.codex-synced` 里记下同步过的句子（一行一个 sha256 前 16 位；只存哈希、不存原句，否则删了等于没删），台账里有而文件已不在的句子视为用户删除，不再重建，索引段下次同步收敛到现存文件。台账放在 `.memory/` 里：`.memory` 入库的仓里它随记忆一起提交，换机器或重新克隆后删除仍然有效。想让删掉的条目回来，删掉台账再同步一次：仍在 Codex 记忆里的条目会全部重建。旧版没有台账，升级前删过哪些无从得知：升级后首次同步会把仍在 Codex 记忆里的条目补齐并记进台账，此后再删一次即生效。
- **掩码**：私钥块、`ghp_` / `glpat-` / `sk-` 前缀 token、`password|token|secret = …` 赋值形态替换为 `[已掩码]`，stderr 计数。Codex 自己会脱敏，这是入库前的第二道闸。
- **触发**：全局安装写 Claude 与 Codex 的 `SessionStart` 钩子（`RULES_NO_HOOKS=1` 跳过），命令不带参数、按会话 cwd 找仓库，没有 `.memory/` 静默退出；`worktree-share.sh link` 末尾也调一次；手动 `memory-sync.sh [仓根]`。Codex 钩子默认开启（`[features] hooks`；旧名 `codex_hooks` 已弃用，install 改成正名并保留原值，写了 `false` 的只告警），但每条非托管钩子都要人工信任：首次启动 Codex 会提示打开 `/hooks`，在里面审核并信任这条定义，之后 `codex exec "ok"` 打印 `hook: SessionStart` 即生效；Claude Code 的用户级钩子不需批准。Codex 桌面端（ChatGPT.app）自带内核，与 CLI 共用 `~/.codex`：记忆、`hooks.json` 与 `[hooks.state]` 信任记录都是同一份，在 CLI 里信任过的钩子桌面端直接生效。不想装全局钩子的，在仓内 `.claude/settings.local.json` 与 `.codex/hooks.json` 写同样的 `SessionStart` 条目即可（Codex 侧需项目被信任）。
- **自动提交**：同步后若仓内 `.memory` **已入库**，用 pathspec 偏提交 `.memory`（`git commit -- .memory`），顺带把上次会话遗留的记忆改动一并提交；偏提交不会带走 index 里别人已暂存的改动。未入库（如规则仓自身把 `.memory` gitignore）不提交；合并 / cherry-pick / 变基进行中、HEAD 游离时跳过并告警；`RULES_NO_MEMORY_COMMIT=1` 整个关掉。
- **不做**：不反向写 Codex 存储；不动全局 `[features] memories` 开关；不解析 Codex 的 `MEMORY.md` 任务组与 `memory_summary.md`（再汇总、跨项目混写）；不进 llm-wiki（工具产物是原料，要进 wiki 走 ingest 编译）。

## worktree 里效果不变

`git worktree add` 只检出入库文件。接线写下的本机文件（团队仓里不入库的 `CLAUDE.md` / `AGENTS.md`、`.codex/config.toml`、项目级 skills、未入库的 `.memory`）在新 worktree 里全部缺失，会话就在裸仓里跑。setup 第 8 步往仓库共用的 hooks 目录装 `post-checkout` 钩子，任何方式建的 worktree（`git worktree add`、Claude Code 的 `--worktree` / `EnterWorktree`、superpowers，仓内或仓外）都触发，由 `worktree-share.sh`（Windows：钩子按 `$OSTYPE` 分派到 `worktree-share.ps1`）把根工作区的本机资产共享进去。

- **共享什么**：内置清单 `CLAUDE.md`、`AGENTS.md`、`GEMINI.md`、`.mcp.json`、`opencode.json`、`.env`、`.env.*`、`.memory`，以及七个工具配置目录 `.claude`、`.codex`、`.agents`、`.gemini`、`.opencode`、`.cursor`、`.pi`。工具目录按整目录列入：整目录被忽略就整目录软链（commands、hooks、skills、agents、settings 一并可见，不必逐项枚举）；目录含入库文件（如 `.claude/skills` 入库）或目录本身未被忽略（只有其下某些项被忽略）时，展开为其下被忽略的条目逐条共享。通配项在根工作区展开后逐项处理。只共享「根工作区有、未入库、已被忽略」的项；已入库的检出自带，未忽略的视为待提交只告警。
- **怎么共享**：文件复制，目录软链（`.memory` 必须只有一份，skills 只读）。清单之外另有一项单独处理：setup 建的记忆索引入口 `AGENTS.local.md -> .memory/MEMORY.md`，worktree 里读得到 `.memory/MEMORY.md` 时按同一文本重建成软链，读不到（如 `.worktree-share` 里写了 `!.memory`）就不建并告警；它不复制，因为索引的副本一更新就过期。只认这一条：别的相对软链目标未必在 worktree 里，仍按文件复制。Windows 目录只用符号链接（需开发者模式或管理员权限），建不出来时七个工具配置目录退回到只复制其下的文件、子目录不共享，其余目录整项不共享，均告警；不退回目录联接，见下表。
- **展开时跳过** `.claude/settings.local.json` 与 `.claude/worktrees`：前者 Claude Code v2.1.211 起在 worktree 里直接读主工作区那份，`autoMemoryDirectory` 与已授权限自动跟过来，复制出去反而会分叉；后者是 Claude 自建 worktree 的容器。`.claude` 整目录软链时两者随目录可见，是同一份文件，不分叉。Codex 没有这种回读，所以 `.codex/config.toml` 必须共享；Codex 的项目信任按主仓库判定，worktree 不用另登记。
- **自定义**：仓根放 `.worktree-share`，一行一项，`#` 注释，`!` 前缀剔除内置项（如 `!.env`），可带通配。目录本身含入库文件（如 `repos/.gitkeep` 入库、其下克隆被忽略）时展开为其下被忽略的条目逐条共享。
- **尾斜杠规则**：`.gitignore` 里 `.memory/` 这类带尾斜杠的规则只匹配真实目录、不匹配软链。脚本共享后复核，未被忽略就往仓库共用的 `.git/info/exclude` 补一行不带尾斜杠的路径，不碰团队 `.gitignore`。
- **手动**：接线前建的 worktree，或钩子没装的仓库：`bash ~/.agents/skills/agent-memory-setup/worktree-share.sh link <worktree路径>`；Windows `pwsh -File "$env:USERPROFILE\.agents\skills\agent-memory-setup\worktree-share.ps1" link <worktree路径>`。钩子里写的也是这个全局发现根路径（两种安装方式都有，不随开发 clone 或临时 worktree 移动）。对根工作区执行只提示不动作。
- **删 worktree 前先回收**：共享只在 link 那一刻做一次，展开也只看根工作区当时已有的被忽略条目。之后在 worktree 里新建、又不在软链目录之下的被忽略目录或文件（如只入库了 `repos/.gitkeep` 的目录里新 clone 进去的仓库）是 worktree 自己的真实文件，对复制文件的改动（如 `.env`）也只留在 worktree，`git status` 都看不到。`git worktree remove` 只拦已跟踪文件的修改和未被忽略的未跟踪文件，**不检查被忽略文件**：不加 `--force` 也执行成功并把它们一并删除（软链只删链接，根工作区不受影响）。经软链写进根工作区的状态与只留在 worktree 的数据会就此脱节，例如软链目录里的进度游标已推进，游标指向的产物却随 worktree 删掉，按游标做的增量处理补不回来。删之前先列出，逐条确认后回收（`WT`、`ROOT` 为绝对路径；macOS / Linux）：

  ```bash
  # 列出 worktree 里被忽略的真实条目，软链除外。-z 取原样路径：不加时含空格、引号、反斜杠的路径会被加引号转义
  git -C "$WT" status --ignored=matching --porcelain -z | tr '\0' '\n' | sed -n 's/^!! //p' | sed 's#/$##' | while IFS= read -r p; do [ -L "$WT/$p" ] || printf '%s\n' "$p"; done
  # 回收一条 p。--safe-links 跳过绝对路径软链（共享建的软链都是）：macOS 自带的 openrsync 即使加了 --ignore-existing，
  # 遇到根工作区的同名目录也会拿软链去替换，空目录被静默换掉，非空目录报错
  mkdir -p "$(dirname "$ROOT/$p")" && rsync -a --safe-links --ignore-existing "$WT/$p" "$(dirname "$ROOT/$p")/"
  ```

  `--ignore-existing` 带不回对根工作区已有副本的改动，这类要人工比对；列表里 `.claude/settings.local.json`、`.DS_Store` 这类通常无需回收。worktree 未删或分支未合入时 `git branch -d` 会拒绝，顺序是回收、删 worktree、再删分支。

## 常见错误

- 只做了 Claude 一侧，以为「别的工具本来就读 AGENTS.md 所以没问题」：它们读到的规则文件里根本没有记忆规则。
- 装了全局规则又每仓 `--with-rule`：两份同义规则并存，不出错但多余。
- 自己发明一个 `MEMORY.md` 约定但没设 `autoMemoryDirectory`：Claude 的自动记忆仍写在仓库外。
- 把 `autoMemoryDirectory` 写进入库的 `settings.json`：被忽略，且带上了本机绝对路径。
- 在未被信任的临时目录里测 Codex 项目配置，得出「项目级配置无效」的错误结论。
- 以为 `.codex/config.toml` 里关三项能挡住 Codex 记忆：它的后台管线只读全局配置；旧接线写的关闭块现由 setup 迁移删除，Codex 记忆改为同步回 `.memory/`。

## 与 llm-wiki 的关系

[llm-wiki](https://github.com/vvnocode/llm-wiki)（个人知识工作台）的 `bootstrap.sh` / `bootstrap.ps1` 直接调用本 skill 的 setup 脚本完成接线（未装先装 [vvnocode/AGENTS.md](https://github.com/vvnocode/AGENTS.md)），自己只保留 Skill 全局挂载等工作台特有步骤；它原有的 worktree 共享脚本与钩子由本 skill 的机制替代，工作台特有的共享项（`repos`、采集游标、私有区）写进其仓根 `.worktree-share`。两者分工：本 skill 管**接线**（一份指令、一份仓内记忆、各工具指过来、worktree 等效），llm-wiki 管**知识**（跨项目的机制、决策、案例）。内容层面 `.memory/` 记做事方式（偏好、纠正、约束、指针），wiki 记事实结论（对象、机制、决策、案例），判据与机械规则见 llm-wiki 的 `docs/schemas/分区与共享.md`「与 `.memory/` 的分工」。

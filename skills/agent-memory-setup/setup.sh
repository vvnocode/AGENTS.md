#!/usr/bin/env bash
# agent-memory-setup：让 Claude Code / Codex / dsh / opencode / pi 在同一仓库共用一份指令（AGENTS.md）与一份仓内记忆（.memory/）。
#
# 用法见 --help。不需要 clone 本仓，可直接 curl | bash 执行；也可从已安装的 skill 目录运行。
set -euo pipefail

RAW_BASE="https://raw.githubusercontent.com/vvnocode/AGENTS.md/main/skills/agent-memory-setup"
usage() {
    cat <<USAGE
用法：setup.sh [仓库路径] [--with-rule]

  仓库路径     缺省为当前所在 git 仓库根
  --with-rule  往 AGENTS.md 追加「项目记忆」节。跨工具全局规则（如 vvnocode/AGENTS.md 的「项目记忆」节）已经约束
               「仓内 .memory/ 存在时怎么读写」，装了它的机器不必每仓再写一份；只给没有全局规则的协作者用的仓库才需要。

不需要 clone 本仓，在目标仓库目录下直接执行：
  curl -fsSL $RAW_BASE/setup.sh | bash -s -- [仓库路径] [--with-rule]

幂等：已就位的项不动、只补缺；不删除、不覆盖已有内容。无法自动裁定的冲突（如 AGENTS.md 与 CLAUDE.md 都是
普通文件且内容不同）只告警交人工，其余步骤照做。Windows 用同目录 setup.ps1。
USAGE
}

# 脚本所在目录须在 cd 之前解析：$0 可能是相对路径；管道运行时 $0 是 bash，解析结果无意义，后面按文件是否存在兜底
SCRIPT_DIR=$(cd "$(dirname "$0")" 2>/dev/null && pwd -P || true)
WRITE_RULE=0
ROOT=""
for arg in "$@"; do
    case "$arg" in
        --with-rule) WRITE_RULE=1 ;;
        -h|--help) usage; exit 0 ;;
        *) ROOT="$arg" ;;
    esac
done
if [ -z "$ROOT" ]; then
    ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "✗ 当前目录不在 git 仓库内，请显式传仓库路径"; exit 1; }
fi
ROOT=$(cd "$ROOT" && pwd -P)
cd "$ROOT"
command -v python3 >/dev/null || { echo "✗ 需要 python3（用于安全合并 settings.local.json）"; exit 1; }

WARN=0
ok()   { echo "· $*"; }
warn() { echo "⚠ $*"; WARN=$((WARN + 1)); }

echo "═══ agent-memory-setup：$ROOT ═══"

# ── 1) 指令合一：AGENTS.md 为正本，CLAUDE.md 只含一行 @AGENTS.md 引用 ──
# Claude Code 有 CLAUDE.md 时只读它（v2.1.277 起没有 CLAUDE.md / CLAUDE.local.md 才直接读 AGENTS.md）；Codex / dsh / opencode / pi 读 AGENTS.md。
# 两份都要有、且必须是同一份：引用行对新旧版本都生效，也不受日后添加 CLAUDE.local.md 影响。
# 用引用行而不是软链：不需要任何权限，检出到 Windows 也有效；软链入库后在 Windows 默认 core.symlinks=false 下
# 会变成只含 "AGENTS.md" 四个字的文本文件。旧做法留下的软链在这里自动改为引用行。
IMPORT_LINE='@AGENTS.md'
write_import() { printf '%s\n' "$IMPORT_LINE" > CLAUDE.md; }
if [ -L AGENTS.md ]; then
    warn "AGENTS.md 本身是软链（指向 $(readlink AGENTS.md)），未改动：请把正本改为 AGENTS.md 后重跑"
elif [ -L CLAUDE.md ]; then
    if [ "$(readlink CLAUDE.md)" = "AGENTS.md" ]; then
        rm CLAUDE.md && write_import
        ok "CLAUDE.md 由软链改为引用行 @AGENTS.md（旧做法迁移）"
    else
        warn "CLAUDE.md 是指向 $(readlink CLAUDE.md) 的软链，未改动：请确认它最终指向 AGENTS.md"
    fi
elif [ -f CLAUDE.md ] && [ -f AGENTS.md ]; then
    if grep -qx "$IMPORT_LINE" CLAUDE.md; then
        ok "CLAUDE.md 已引用 AGENTS.md"
    elif cmp -s CLAUDE.md AGENTS.md; then
        write_import
        ok "CLAUDE.md 与 AGENTS.md 同内容：已改为引用行"
    else
        warn "AGENTS.md 与 CLAUDE.md 都是普通文件且内容不同，未改动：请人工把 CLAUDE.md 内容并入 AGENTS.md，再把 CLAUDE.md 改为只含一行 @AGENTS.md"
    fi
elif [ -f CLAUDE.md ]; then
    mv CLAUDE.md AGENTS.md && write_import
    ok "只有 CLAUDE.md：已改名为 AGENTS.md，并写 CLAUDE.md 引用行"
elif [ -f AGENTS.md ]; then
    write_import
    ok "已写 CLAUDE.md 引用行 @AGENTS.md"
else
    printf '# AGENTS.md\n\n项目指令正本；`CLAUDE.md` 只含一行 `@AGENTS.md` 引用本文件，两者永远同一份。\n' > AGENTS.md
    write_import
    ok "已新建 AGENTS.md 与 CLAUDE.md 引用行"
fi

# ── 2) 仓内记忆目录 ──
mkdir -p .memory
if [ -f .memory/MEMORY.md ]; then
    ok ".memory/MEMORY.md 已存在"
else
    printf '# 记忆索引\n\n' > .memory/MEMORY.md
    ok "已建 .memory/MEMORY.md"
fi

# ── 3) Claude Code：autoMemoryDirectory 指向仓内 .memory（绝对路径，写在不入库的 settings.local.json）──
# 只能写 settings.local.json：官方文档标明该项在入库的 settings.json 里会因安全被忽略。
mkdir -p .claude
python3 - "$ROOT" <<'PY'
import json, pathlib, sys
root = sys.argv[1]
path = pathlib.Path(".claude/settings.local.json")
want = f"{root}/.memory"
cur = {}
if path.exists():
    try:
        cur = json.loads(path.read_text(encoding="utf-8") or "{}")
    except json.JSONDecodeError:
        sys.exit(f"✗ {path} 不是合法 JSON，请先修复")
if cur.get("autoMemoryDirectory") == want:
    print(f"· {path} 已指向 {want}")
else:
    cur["autoMemoryDirectory"] = want          # 只改这一个键，其余本机配置原样保留
    path.write_text(json.dumps(cur, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"· 已写 {path}（autoMemoryDirectory → {want}）")
PY

# ── 4) .gitignore：settings.local.json 含本机绝对路径，不入库 ──
if [ -f .gitignore ] && grep -qxF '.claude/settings.local.json' .gitignore; then
    ok ".gitignore 已含 .claude/settings.local.json"
else
    [ -f .gitignore ] && [ -n "$(tail -c1 .gitignore)" ] && echo >> .gitignore   # 补末尾换行
    printf '# Claude 本机配置，含绝对路径，不入库（agent-memory-setup）\n.claude/settings.local.json\n' >> .gitignore
    ok "已在 .gitignore 追加 .claude/settings.local.json"
fi

# ── 5) Codex：自带记忆照常开启，属于本仓的部分由 memory-sync 同步回 .memory/ ──
# 2026-09-09 之前的接线在这里写 [memories] 三项 false 把 Codex 记忆关掉，措辞有过几版。用户 2026-09-09 改变立场：工具记忆照常写
# 默认路径，再按 cwd 同步进项目（memory-sync.sh）。旧块按结构识别：[memories] 节只含这三项 = false，且紧邻其前的注释块提到
# .memory —— 满足即视为接线产物整块删除；其他 [memories] 视为用户手写，不动、只告警。
CODEX_NOTE='# 本项目的记忆统一存放在仓库内 .memory/（agent-memory-setup）。
# Codex 自带记忆照常开启；属于本仓库的部分由 memory-sync 同步为 .memory/codex-*.md，不在这里关闭。'
mkdir -p .codex
if [ ! -f .codex/config.toml ]; then
    printf '%s\n' "$CODEX_NOTE" > .codex/config.toml
    ok "已写 .codex/config.toml（不关闭 Codex 记忆）"
else
    # 退出码：0 正常，2 = 含用户自定义 [memories]（shell 侧计入告警）
    python3 - <<'PY' || warn ".codex/config.toml 含自定义 [memories] 节，未改动：Codex 记忆现由 memory-sync 同步，请自行决定是否恢复默认"
import pathlib, re, sys
path = pathlib.Path(".codex/config.toml")
text = path.read_text(encoding="utf-8")
lines = text.split("\n")
heads = [i for i, l in enumerate(lines) if l.strip() == "[memories]"]
if not heads:
    print("· .codex/config.toml 无 [memories] 节，不改动")
    sys.exit(0)
i = heads[0]
j = i + 1                                             # 节尾：下一个 [section] 或文件末
while j < len(lines) and not lines[j].startswith("["):
    j += 1
allowed = re.compile(r"^\s*(generate_memories|use_memories|dedicated_tools)\s*=\s*false\s*$")
found = set()
for l in lines[i + 1:j]:
    if not l.strip() or l.strip().startswith("#"):
        continue
    m = allowed.match(l)
    if not m:
        sys.exit(2)                                   # 节里有别的键：用户手写
    found.add(m.group(1))
k = i                                                 # 紧邻其前的连续注释块
while k - 1 >= 0 and lines[k - 1].startswith("#"):
    k -= 1
if len(heads) > 1 or not found or ".memory" not in "\n".join(lines[k:i]):
    sys.exit(2)
new = "\n".join(lines[:k] + lines[j:]).rstrip("\n") + "\n"
if new.strip():
    path.write_text(new, encoding="utf-8")
    print("· 已删除 .codex/config.toml 里旧接线写的 [memories] 关闭块")
else:
    path.unlink()
    print("· 已删除只含旧关闭块的 .codex/config.toml")
PY
    # 只含旧块的文件被删后补一个注释文件，让下次重跑「已就位」
    if [ ! -f .codex/config.toml ]; then
        printf '%s\n' "$CODEX_NOTE" > .codex/config.toml
        ok "已写 .codex/config.toml（不关闭 Codex 记忆）"
    fi
fi

# ── 6) dsh：记忆索引随规则一起进会话开头的上下文 ──
# Claude Code 开局自动载入索引，别的工具只有规则里那句「会话开始先读 .memory/MEMORY.md」。dsh 把规则当作「适用时参考」的
# 用户消息、排在首条用户消息之后注入：2026-12 核对本机近 30 天的会话，16 个适用会话没有一个在第一轮读了索引。
# dsh 默认把项目根到工作目录各级的 AGENTS.local.md 当本地 overlay 一并加载，并跟随软链（0.2.2-rc.5 实测；Claude Code 与
# Grok Build 的文档写明不读这个文件名，Codex、opencode、Antigravity CLI 的可执行文件里没有这个文件名）。把它做成指向索引的
# 相对软链，索引就在第一次请求之前进了 dsh 的上下文。用软链不用副本：副本在索引更新后就过期；用相对目标：仓库换路径仍有效，
# worktree 里按同一文本重建就指向那里的 .memory。
# 没走的两条路：dsh 的钩子桥接插件不随默认安装分发、要改用户的全局 profile，且按它自己的说明 SessionStart 钩子脱离运行、
# 给出的上下文可能赶不上第一次请求；加载候选的文件名不许带路径分隔符，没法直接配成 .memory/MEMORY.md。
# 已有的 AGENTS.local.md（真实文件，或指向别处的软链）是用户自己的，只告警不动。
# 预算：dsh 给每条指令链 65536 字节（默认值），超了先丢最宽泛的文件，也就是仓根 AGENTS.md，会话里只留一行
# 「Workspace instruction budget」提示（0.2.2-rc.5 实测）。规则文件加索引已经超过时不建这条软链：拿项目规则换索引不划算；
# 软链建好之后索引才长过预算的，重跑时告警。
INDEX_LINK='AGENTS.local.md'
INDEX_TARGET='.memory/MEMORY.md'
DSH_CHAIN_BUDGET=65536
CHAIN_BYTES=0
for f in AGENTS.md CLAUDE.md "$INDEX_TARGET"; do
    [ -f "$f" ] && CHAIN_BYTES=$((CHAIN_BYTES + $(wc -c < "$f")))
done
OVER_BUDGET="AGENTS.md、CLAUDE.md 与 $INDEX_TARGET 合计 $CHAIN_BYTES 字节，超过 dsh 每条指令链 $DSH_CHAIN_BUDGET 字节的默认预算，dsh 会把仓根 AGENTS.md 整个丢掉。精简索引（一行一条）或规则文件后重跑"
if [ -L "$INDEX_LINK" ] && [ "$(readlink "$INDEX_LINK")" = "$INDEX_TARGET" ]; then
    if [ "$CHAIN_BYTES" -gt "$DSH_CHAIN_BUDGET" ]; then warn "$INDEX_LINK 已指向 ${INDEX_TARGET}，但 $OVER_BUDGET"; else ok "$INDEX_LINK 已指向 $INDEX_TARGET"; fi
elif [ -L "$INDEX_LINK" ] || [ -e "$INDEX_LINK" ]; then
    warn "$INDEX_LINK 已存在且不是指向 $INDEX_TARGET 的软链，未改动：dsh 会话开头不会带上记忆索引。dsh 只认这个文件名，要启用就把它的内容并到别处、删掉后重跑"
elif [ "$CHAIN_BYTES" -gt "$DSH_CHAIN_BUDGET" ]; then
    warn "未建 ${INDEX_LINK}：$OVER_BUDGET"
else
    ln -s "$INDEX_TARGET" "$INDEX_LINK"
    ok "已建 $INDEX_LINK → ${INDEX_TARGET}（dsh 会话开头随规则载入记忆索引）"
fi
# 这条软链是本机入口，不入库，忽略规则也只写在仓库本地的 .git/info/exclude 里（不入库，对该仓库的所有 worktree 生效）：
# 不为一条只在本机有意义的链接去改入库的 .gitignore——那在团队仓里是别人的文件，在 llm-wiki 实例里是要走模板发布的骨架。
# 已被忽略（例如仓库有 *.local.md 规则）就什么都不写；已入库的由团队自己管，也不动
if [ -L "$INDEX_LINK" ] && [ "$(readlink "$INDEX_LINK")" = "$INDEX_TARGET" ] \
    && [ -z "$(git ls-files -- "$INDEX_LINK")" ] && ! git check-ignore -q -- "$INDEX_LINK"; then
    EXCLUDE=$(git rev-parse --git-path info/exclude)
    mkdir -p "$(dirname "$EXCLUDE")"
    [ -s "$EXCLUDE" ] && [ -n "$(tail -c1 "$EXCLUDE")" ] && echo >> "$EXCLUDE"   # 补末尾换行
    printf '# dsh 的记忆索引入口：指向 .memory/MEMORY.md 的本机软链，不入库（agent-memory-setup）\n%s\n' "$INDEX_LINK" >> "$EXCLUDE"
    ok "已在 $EXCLUDE 追加 $INDEX_LINK"
fi

# ── 7) AGENTS.md 写死记忆规则（仅 --with-rule）：没有全局规则时，这是 Codex / dsh / opencode / pi 侧唯一的约束手段 ──
# Claude 的记忆格式与「先读索引」由它自己的系统提示注入，别的工具没有这一层，只能靠规则文件——全局的或仓内的。
if [ "$WRITE_RULE" -eq 0 ]; then
    ok "未传 --with-rule：不改 AGENTS.md（读写规则由全局规则仓承担）"
elif [ -f AGENTS.md ] && grep -q '\.memory/' AGENTS.md; then
    ok "AGENTS.md 已提及 .memory/，不重复追加"
elif [ -f AGENTS.md ] && [ ! -L AGENTS.md ]; then
    [ -n "$(tail -c1 AGENTS.md)" ] && echo >> AGENTS.md
    cat >> AGENTS.md <<'RULE'

## 项目记忆（所有 Agent 共用）

本项目的跨会话记忆一律存在仓内 `.memory/`，随代码提交；不使用各工具自带的仓外记忆。

- 会话开始先读 `.memory/MEMORY.md` 索引，命中再读对应条目；索引每条一行：`- [标题](文件.md) — 摘要`。
- 只记换个会话仍有用、且代码与 Git 历史读不出来的事：用户偏好、纠正过的做法、外部资源指针、非显然约束。不记代码结构、已修的 bug、本次会话的临时结论。
- 一条记忆一个 `.md`：frontmatter 含 `name`（短横线 slug）、`description`（一句话，供判断相关性）、`metadata.type`（`user` | `feedback` | `project` | `reference`）；正文一个事实，`feedback` / `project` 类附 **Why** 与 **How to apply**。
- 写入前先查已有条目：已覆盖就更新，不新建重复；发现错误的记忆直接删除。
RULE
    ok "已在 AGENTS.md 追加「项目记忆」节"
fi

# ── 8) worktree 共享钩子：git worktree add 后把根工作区的本机资产共享进新 worktree ──
# git worktree add 只检出入库文件，接线写下的本机文件（团队仓里的 CLAUDE.md / AGENTS.md、.codex/config.toml、项目级 skills、
# 未入库的 .memory）在新 worktree 里全部缺失。钩子装在仓库共用的 hooks 目录，任何方式建的 worktree（git、Claude --worktree、
# superpowers）都触发；模板见同目录 hooks/post-checkout，__SKILL_DIR__ 替换为本 skill 的绝对路径，Windows 上钩子按 $OSTYPE 分派到 .ps1。
# 钩子里烤进去的路径必须长期有效：优先全局 Skill 发现根 ~/.agents/skills/agent-memory-setup（两种安装方式都建它，且不随
# 开发 clone 或临时 worktree 移动——在 worktree 里跑本脚本时 SCRIPT_DIR 就是 worktree 路径，worktree 删了钩子就失效）；
# 其次脚本自身目录；管道运行时 SCRIPT_DIR 无意义，按托管位置兜底。
GLOBAL_SKILL_DIR="$HOME/.agents/skills/agent-memory-setup"
if [ -f "$GLOBAL_SKILL_DIR/worktree-share.sh" ]; then
    SKILL_DIR="$GLOBAL_SKILL_DIR"
elif [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/worktree-share.sh" ]; then
    SKILL_DIR="$SCRIPT_DIR"
else
    SKILL_DIR="$HOME/.vvnocode/rules/skills/agent-memory-setup"
fi
HOOK_MARK='# agent-memory-setup post-checkout'
HOOK_HINT="bash \"$SKILL_DIR/worktree-share.sh\" link \"\$PWD\" || true"
if [ ! -f "$SKILL_DIR/worktree-share.sh" ]; then
    warn "未找到 $SKILL_DIR/worktree-share.sh，跳过钩子安装：请先运行全局安装（vvnocode/AGENTS.md 的 install.sh）再重跑"
elif [ -n "$(git config --get core.hooksPath || true)" ]; then
    warn "本仓已设 core.hooksPath=$(git config --get core.hooksPath)，.git/hooks 不生效，未写钩子：请在该目录 post-checkout 的 flag=1 分支末尾追加：$HOOK_HINT"
else
    HOOK="$(git rev-parse --git-path hooks)/post-checkout"
    mkdir -p "$(dirname "$HOOK")"
    if [ -L "$HOOK" ] && [ ! -e "$HOOK" ]; then
        # 悬空软链（如旧版 llm-wiki bootstrap 链到后来被删除的 scripts/hooks/post-checkout）：[ -f ] 对它为假，
        # 而下面的 > 重定向会跟随软链、在目标位置建出文件（落在工作区里就是未跟踪文件），所以不写、只告警
        warn "$HOOK 是悬空软链（指向 $(readlink "$HOOK")），未改动：确认无用后删除（rm \"$HOOK\"）再重跑本脚本"
    elif [ -f "$HOOK" ] && ! head -5 "$HOOK" | grep -qxF "$HOOK_MARK"; then
        warn "$HOOK 已存在且不是本 skill 写的，未覆盖：请在其 flag=1 分支末尾追加：$HOOK_HINT"
    else
        sed "s|__SKILL_DIR__|$SKILL_DIR|" "$SKILL_DIR/hooks/post-checkout" > "$HOOK"
        chmod +x "$HOOK"
        ok "已写 ${HOOK}（worktree 共享钩子）"
    fi
fi

# ── 9) 收尾：需要人工做的两件事 ──
echo
echo "── Codex 信任（用 Codex 才需要；项目未被信任时 .codex/ 整体静默不加载）──"
echo "把下面这段追加到 ~/.codex/config.toml："
echo
echo "[projects.\"$ROOT\"]"
echo "trust_level = \"trusted\""
echo
echo "── 验证 ──"
echo "Claude：在本目录开 Claude Code，问「不用工具，复述项目指令里关于记忆写入位置的那条」"
PROBE="$SCRIPT_DIR/codex-effective-config.py"
if [ -f "$PROBE" ]; then
    echo "Codex ：确认 trusted 后运行 $PROBE \"$ROOT\""
else
    echo "Codex ：确认 trusted 后运行 curl -fsSL $RAW_BASE/codex-effective-config.py | python3 - \"$ROOT\""
fi
echo "dsh / opencode / pi：在本目录开会话，问同一问题；它们读 AGENTS.md，答得出即生效"
GLOBAL_CODEX_CFG="${CODEX_HOME:-$HOME/.codex}/config.toml"
if [ ! -f "$GLOBAL_CODEX_CFG" ] || ! grep -qE '^[[:space:]]*memories[[:space:]]*=[[:space:]]*true' "$GLOBAL_CODEX_CFG"; then
    echo "Codex 记忆：全局 $GLOBAL_CODEX_CFG 未见 [features] memories = true——Codex Memories 默认关闭（EEA / 英国 / 瑞士不可用），开启后 memory-sync 才有内容；本脚本不代开"
fi
echo "Codex 记忆：照常开启，属于本仓的部分由 $SKILL_DIR/memory-sync.sh 同步为 .memory/codex-*.md（会话开始由全局钩子触发；首次可手动执行一次）"
echo "worktree：新建的 worktree 由钩子自动共享本机资产（规则文件、.memory、项目级 skills、Codex 配置）；接线前已有的 worktree 手动执行一次："
echo "         bash \"$SKILL_DIR/worktree-share.sh\" link <worktree路径>（Windows：pwsh -File \"$SKILL_DIR/worktree-share.ps1\" link <worktree路径>）"
[ "$WARN" -gt 0 ] && echo && echo "⚠ 共 $WARN 条告警，见上文，需人工处理"
exit 0

/**
 * agent-memory-setup 的 pi 扩展：会话开始时把当前仓库的记忆索引（.memory/MEMORY.md）放进系统提示。
 *
 * 为什么需要：pi 会加载规则文件，但实测不照「会话开始先读记忆索引」那句去做，它也没有可配置的记忆目录或命令钩子。
 * 由根目录 install.sh / install.ps1 链到 pi 的全局扩展目录，装一次对所有已接线的仓库生效；没有 .memory 的仓库不受影响。
 * 只读文件，不改规则、不写记忆。取舍与核对方法见 SKILL.md「pi 会话开头的记忆索引」。
 */
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

/**
 * 从 cwd 向上找最近的 git 仓根；不在仓库里返回 undefined。
 * 只看 .git 在不在：附属 worktree 的 .git 是文件，同样算仓根，.memory 由共享钩子链进去。
 */
function findRepoRoot(cwd: string): string | undefined {
	let dir = cwd;
	while (!existsSync(join(dir, ".git"))) {
		const parent = dirname(dir);
		if (parent === dir) return undefined;
		dir = parent;
	}
	return dir;
}

export default function (pi: ExtensionAPI) {
	let section = "";

	// 每个会话只读一次（新建、恢复、/reload 都会重新触发）：会话中途索引变了也不跟，免得系统提示跟着变、提示缓存失效
	pi.on("session_start", (_event, ctx) => {
		const root = findRepoRoot(ctx.cwd);
		const file = root && join(root, ".memory", "MEMORY.md");
		section =
			file && existsSync(file)
				? `本仓库的记忆索引 ${file}，条目链接相对于它所在的目录，与当前任务相关的先读对应条目：\n\n${readFileSync(file, "utf8")}`
				: "";
	});

	// pi 每轮都从基础提示重建各节，所以每轮都要放；内容不变时 pi 不会重复发送
	pi.on("before_agent_start", (event) => {
		if (section) event.systemPromptOptions.sections.memory_index = section;
	});
}

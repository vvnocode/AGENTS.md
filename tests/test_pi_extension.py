#!/usr/bin/env python3
"""pi 扩展（skills/agent-memory-setup/pi-extension/index.ts）的离线回归测试：node 直接加载扩展，用桩对象代替 pi 触发事件，不启动 pi、不联网。

覆盖：
- 仓根、子目录、附属 worktree（.git 是文件）里启动，都把 .memory/MEMORY.md 的全文与路径放进 memory_index 一节
- 没有 .memory、不在 git 仓库里、内层仓库没有 .memory（外层有）：不加这一节
- 会话中途索引被改：本会话沿用开始时的内容（每次都重读会让系统提示变化、缓存失效），下一次 session_start 才更新

桩对象只固定扩展用到的接口（session_start 的 ctx.cwd、before_agent_start 的 systemPromptOptions.sections）；
pi 升级后接口是否还在，要按 SKILL.md「验证」用真实 pi 复查。node 需能直接加载 .ts（22.18 起默认支持），否则跳过。
"""
from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

EXTENSION = Path(__file__).resolve().parents[1] / "skills" / "agent-memory-setup" / "pi-extension" / "index.ts"
NODE = shutil.which("node")
# 依次执行 steps：{"start": cwd} 触发 session_start，{"write": [路径, 内容]} 改文件，{"run": true} 触发 before_agent_start 并记下各节
DRIVER = """
import { writeFileSync } from "node:fs";
const [ext, steps] = [process.argv[1], JSON.parse(process.argv[2])];
const handlers = {};
(await import(ext)).default({ on: (name, fn) => { handlers[name] = fn; } });
const out = [];
for (const s of steps) {
  if (s.start) await handlers.session_start({ reason: "startup" }, { cwd: s.start });
  if (s.write) writeFileSync(s.write[0], s.write[1]);
  if (s.run) { const sections = {}; await handlers.before_agent_start({ systemPromptOptions: { sections } }, {}); out.push(sections); }
}
console.log(JSON.stringify(out));
"""


def node_loads_ts() -> bool:
    """本机 node 能否不加参数直接加载 .ts。"""
    if not NODE:
        return False
    with tempfile.TemporaryDirectory() as tmp:
        probe = Path(tmp) / "probe.ts"
        probe.write_text("export const x: number = 1;\n", encoding="utf-8")
        return subprocess.run([NODE, "--input-type=module", "-e", "await import(process.argv[1])", probe.as_uri()],
                              capture_output=True, check=False).returncode == 0


@unittest.skipUnless(node_loads_ts(), "需要能直接加载 .ts 的 node")
class PiExtensionTest(unittest.TestCase):
    """扩展行为契约。"""

    def setUp(self) -> None:
        self.temp_dir = tempfile.TemporaryDirectory()
        self.tmp = Path(self.temp_dir.name).resolve()
        self.repo = self.tmp / "repo"
        (self.repo / ".git").mkdir(parents=True)          # 扩展只看 .git 在不在，不需要真仓库
        (self.repo / "src" / "deep").mkdir(parents=True)

    def tearDown(self) -> None:
        self.temp_dir.cleanup()

    def write_index(self, root: Path, text: str) -> Path:
        index = root / ".memory" / "MEMORY.md"
        index.parent.mkdir(parents=True, exist_ok=True)
        index.write_text(text, encoding="utf-8")
        return index

    def drive(self, *steps: dict) -> list[dict]:
        proc = subprocess.run([NODE, "--input-type=module", "-e", DRIVER, EXTENSION.as_uri(), json.dumps(steps)],
                              capture_output=True, encoding="utf-8", check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        return json.loads(proc.stdout)

    def test_index_is_injected_from_root_and_subdir(self) -> None:
        index = self.write_index(self.repo, "# 记忆索引\n- [口令](x.md) — XYZZY\n")
        for cwd in (self.repo, self.repo / "src" / "deep"):
            [sections] = self.drive({"start": str(cwd)}, {"run": True})
            self.assertEqual(list(sections), ["memory_index"])
            self.assertIn("- [口令](x.md) — XYZZY", sections["memory_index"])
            self.assertIn(str(index), sections["memory_index"], "给出索引路径，条目的相对链接才解析得了")

    def test_worktree_uses_its_own_root(self) -> None:
        """附属 worktree 的 .git 是文件：以它为仓根，读它自己的 .memory（由共享钩子链到根工作区），不越到外层。"""
        self.write_index(self.repo, "OUTER\n")
        wt = self.repo / ".worktrees" / "t"
        wt.mkdir(parents=True)
        (wt / ".git").write_text("gitdir: elsewhere\n", encoding="utf-8")
        self.write_index(wt, "INNER\n")
        [sections] = self.drive({"start": str(wt)}, {"run": True})
        self.assertIn("INNER", sections["memory_index"])
        self.assertNotIn("OUTER", sections["memory_index"])

    def test_nothing_is_added_without_memory(self) -> None:
        plain = self.tmp / "plain"
        plain.mkdir()
        nested = self.repo / "repos" / "other"             # 外层有记忆、内层仓库没有：不串用外层的
        (nested / ".git").mkdir(parents=True)
        self.assertEqual(self.drive({"start": str(self.repo)}, {"run": True}), [{}])
        self.write_index(self.repo, "OUTER\n")
        for cwd in (plain, nested):
            self.assertEqual(self.drive({"start": str(cwd)}, {"run": True}), [{}], str(cwd))

    def test_index_is_read_once_per_session(self) -> None:
        index = self.write_index(self.repo, "OLD\n")
        first, second, third = self.drive(
            {"start": str(self.repo)}, {"run": True}, {"write": [str(index), "NEW\n"]}, {"run": True},
            {"start": str(self.repo)}, {"run": True})
        self.assertEqual(first, second)
        self.assertIn("NEW", third["memory_index"])


if __name__ == "__main__":
    unittest.main()

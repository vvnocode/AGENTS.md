#!/usr/bin/env python3
"""worktree-share.sh 的离线回归测试：临时 git 仓库里建真实 worktree，跑真实脚本，不触碰用户主目录。

覆盖：
- 根工作区被忽略的项：文件成副本、目录成软链，worktree 内 git status 为空
- 工具配置目录（.claude / .codex / .agents / .gemini / .opencode / .cursor / .pi）整体被忽略时整目录软链，其下 commands、hooks、settings.local.json 全部经链接可见
- 目录只有部分被忽略（如 .claude/skills 入库、.claude/commands 被忽略）：展开为其下被忽略的条目逐条共享
- .claude/settings.local.json 与 .claude/worktrees 在展开时静默跳过；写进 .worktree-share 显式要求时不共享并告警
- .env.* 通配：被忽略的 .env.local 成副本，入库的 .env.example 由检出自带
- 未入库也未忽略的项：视为待提交，不共享，告警
- 已入库的项：跳过、无输出，worktree 检出自带
- 忽略规则带尾斜杠（.memory/）：软链后 .git/info/exclude 补一行 .memory，worktree 内 status 仍为空
- worktree 里已有真实文件：不覆盖，告警
- 对根工作区执行：只提示，退出 0，不产生文件
- 二次执行：全部计「已就位」，无新建
- dsh 的记忆索引入口（setup 建的 AGENTS.local.md -> .memory/MEMORY.md）：worktree 里按同一文本重建软链、不复制成副本；
  worktree 里已有同名真实文件时不覆盖、告警；.memory 没有共享进来时不建（不留悬空软链）、告警；.memory 入库时指向
  worktree 自己的检出；跑过 setup 后由钩子自动重建
- 别的相对软链不走这条路：目标不在共享范围内的（.env -> envs/dev.env）照旧复制成读得到内容的真实文件；
  旧脚本留下的副本重跑时仍计「已就位」
- .worktree-share：追加自定义目录与文件、! 剔除内置项、只在 worktree 分支里新增也生效、前缀含入库文件时展开其下被忽略条目
- 跑过 setup.sh 后 git worktree add：钩子自动共享
"""
from __future__ import annotations

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SKILL = ROOT / "skills" / "agent-memory-setup"
SHARE = SKILL / "worktree-share.sh"
SETUP = SKILL / "setup.sh"
GIT_CONFIG = ["-c", "user.name=test", "-c", "user.email=test@example.com", "-c", "core.autocrlf=false"]


class WorktreeShareTest(unittest.TestCase):
    """worktree-share.sh 行为契约；.ps1 子类只替换运行器与输出标记。"""

    # 输出标记；worktree-share.ps1 全 ASCII，子类覆盖
    COPIED = "· 已复制"
    LINKED = "· 已链"
    WARN_MARK = "⚠"
    PENDING = "待提交"
    MAIN_NOOP = "根工作区"

    def summary(self, new: int, kept: int, warn: int) -> str:
        return f"✓ 新建 {new}，已就位 {kept}，告警 {warn}"

    # 本类跑 bash 版脚本；Windows 走 .ps1（钩子按 $OSTYPE 分派），.sh 不是 Windows 的支持路径，整类跳过。.ps1 子类覆盖为 False
    USES_BASH = True

    def setUp(self) -> None:
        """一个有一次空提交的临时仓库作为根工作区。"""
        if self.USES_BASH and os.name == "nt":
            self.skipTest("Windows 走 .ps1，.sh 套件不在支持范围")
        self.temp_dir = tempfile.TemporaryDirectory()
        self.root = Path(self.temp_dir.name).resolve() / "root"
        self.root.mkdir()
        self.git("init", "-q", "-b", "main")
        self.git("commit", "-q", "--allow-empty", "-m", "init")

    def tearDown(self) -> None:
        self.temp_dir.cleanup()

    # ── 夹具 ──
    def git(self, *args: str, cwd: Path | None = None) -> str:
        proc = subprocess.run(["git", *GIT_CONFIG, *args], cwd=cwd or self.root, capture_output=True, text=True, check=True)
        return proc.stdout

    def write(self, rel: str, text: str, cwd: Path | None = None) -> Path:
        path = (cwd or self.root) / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def commit_all(self, cwd: Path | None = None) -> None:
        self.git("add", "-A", cwd=cwd)
        self.git("commit", "-q", "-m", "fixture", cwd=cwd)

    def add_worktree(self, name: str) -> Path:
        """在 .worktrees/<name> 建附属 worktree（新分支）。.worktrees/ 须已被忽略。"""
        wt = self.root / ".worktrees" / name
        self.git("worktree", "add", "-q", str(wt), "-b", name)
        return wt

    def status(self, cwd: Path) -> str:
        return self.git("status", "--short", cwd=cwd)

    def env(self) -> dict[str, str]:
        env = {**os.environ, "HOME": self.temp_dir.name, "USERPROFILE": self.temp_dir.name}
        if os.name != "nt":
            env["LC_ALL"] = "en_US.UTF-8"
        return env

    def run_share(self, path: Path, expect_ok: bool = True, env: dict[str, str] | None = None) -> subprocess.CompletedProcess:
        proc = subprocess.run(["bash", str(SHARE), "link", str(path)], cwd=self.temp_dir.name,
                              capture_output=True, text=True, env=env or self.env(), check=False)
        if expect_ok:
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        return proc

    def run_setup_on_root(self) -> subprocess.CompletedProcess:
        proc = subprocess.run(["bash", str(SETUP), str(self.root)], cwd=self.temp_dir.name,
                              capture_output=True, text=True, env=self.env(), check=False)
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        return proc

    def assert_link_to(self, path: Path, target: Path) -> None:
        """path 是指向 target 的目录链接。"""
        self.assertTrue(path.is_symlink(), f"{path} 应为软链")
        self.assertEqual(os.path.normcase(os.readlink(path)), os.path.normcase(str(target)))

    def exclude_file(self) -> Path:
        return self.root / ".git" / "info" / "exclude"

    def make_standard_fixture(self) -> None:
        """四个被忽略的接线项：两个文件、两个目录。"""
        self.write(".gitignore", ".worktrees/\nAGENTS.md\n.codex/\n.memory\n.claude/skills\n")
        self.commit_all()
        self.write("AGENTS.md", "# 规则 XYZZY\n")
        self.write(".codex/config.toml", "[memories]\n")
        self.write(".memory/MEMORY.md", "# 索引\n")
        self.write(".claude/skills/demo/SKILL.md", "---\nname: demo\n---\n")

    # ── 内置清单 ──
    def test_ignored_items_are_shared(self) -> None:
        """文件项成副本、目录项成软链，worktree 内 status 为空。"""
        self.make_standard_fixture()
        wt = self.add_worktree("t1")
        proc = self.run_share(wt)
        self.assertEqual((wt / "AGENTS.md").read_text(encoding="utf-8"), "# 规则 XYZZY\n")
        self.assertFalse((wt / "AGENTS.md").is_symlink())
        self.assertEqual((wt / ".codex" / "config.toml").read_text(encoding="utf-8"), "[memories]\n")
        self.assert_link_to(wt / ".codex", self.root / ".codex")          # .codex/ 整体被忽略：整目录软链
        self.assert_link_to(wt / ".memory", self.root / ".memory")
        self.assert_link_to(wt / ".claude" / "skills", self.root / ".claude" / "skills")   # .claude 只有 skills 被忽略：展开
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.COPIED, proc.stdout)
        self.assertIn(self.LINKED, proc.stdout)
        self.assertIn(self.summary(4, 0, 0), proc.stdout)

    def test_settings_local_is_never_shared(self) -> None:
        """根工作区有被忽略的 .claude/settings.local.json：worktree 里不出现。"""
        self.write(".gitignore", ".worktrees/\n.claude/settings.local.json\n")
        self.commit_all()
        self.write(".claude/settings.local.json", '{"autoMemoryDirectory": "x"}\n')
        wt = self.add_worktree("t2")
        proc = self.run_share(wt)
        self.assertFalse((wt / ".claude" / "settings.local.json").exists())
        # .claude 目录本身未被忽略、内容全是被忽略项：展开后静默跳过，不能报「待提交」
        self.assertIn(self.summary(0, 0, 0), proc.stdout)

    def test_whole_tool_dir_is_linked(self) -> None:
        """.claude/ 整体被忽略：worktree 里 .claude 是指向根工作区的软链，commands、hooks、settings.local.json 全部经链接可见。"""
        self.write(".gitignore", ".worktrees/\n.claude/\n")
        self.commit_all()
        self.write(".claude/commands/review.md", "# cmd\n")
        self.write(".claude/hooks/pre.sh", "#!/bin/sh\n")
        self.write(".claude/settings.local.json", "{}\n")
        wt = self.add_worktree("d1")
        proc = self.run_share(wt)
        self.assert_link_to(wt / ".claude", self.root / ".claude")
        self.assertTrue((wt / ".claude" / "commands" / "review.md").is_file())
        self.assertTrue((wt / ".claude" / "hooks" / "pre.sh").is_file())
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(1, 0, 0), proc.stdout)

    def test_pi_project_dir_is_linked(self) -> None:
        """pi 的项目级目录 .pi/（settings.json、extensions、prompts 等）被忽略时，与其他工具目录一样整目录软链。"""
        self.write(".gitignore", ".worktrees/\n.pi/\n")
        self.commit_all()
        self.write(".pi/settings.json", "{}\n")
        wt = self.add_worktree("pi")
        proc = self.run_share(wt)
        self.assert_link_to(wt / ".pi", self.root / ".pi")
        self.assertTrue((wt / ".pi" / "settings.json").is_file())
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(1, 0, 0), proc.stdout)

    def test_env_glob_copies_ignored_variants(self) -> None:
        """.env.* 通配：被忽略的 .env.local 成副本，入库的 .env.example 由检出自带，不告警。"""
        self.write(".gitignore", ".worktrees/\n.env\n.env.*\n!.env.example\n")
        self.write(".env.example", "KEY=\n")
        self.commit_all()
        self.write(".env", "KEY=1\n")
        self.write(".env.local", "KEY=2\n")
        wt = self.add_worktree("d2")
        proc = self.run_share(wt)
        self.assertEqual((wt / ".env").read_text(encoding="utf-8"), "KEY=1\n")
        self.assertEqual((wt / ".env.local").read_text(encoding="utf-8"), "KEY=2\n")
        self.assertFalse((wt / ".env.local").is_symlink())
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(2, 0, 0), proc.stdout)

    def test_partially_tracked_tool_dir_expands_and_skips_never_items(self) -> None:
        """.claude/skills 入库、其余被忽略：commands 成软链；settings.local.json 与 worktrees 静默跳过，不告警。"""
        self.write(".gitignore", ".worktrees/\n.claude/settings.local.json\n.claude/worktrees/\n.claude/commands/\n")
        self.write(".claude/skills/demo/SKILL.md", "---\nname: demo\n---\n")
        self.commit_all()
        self.write(".claude/settings.local.json", "{}\n")
        self.write(".claude/worktrees/x/.git", "gitdir: nowhere\n")
        self.write(".claude/commands/review.md", "# cmd\n")
        wt = self.add_worktree("d3")
        proc = self.run_share(wt)
        self.assertTrue((wt / ".claude").is_dir() and not (wt / ".claude").is_symlink())
        self.assert_link_to(wt / ".claude" / "commands", self.root / ".claude" / "commands")
        self.assertFalse((wt / ".claude" / "settings.local.json").exists())
        self.assertFalse(os.path.lexists(wt / ".claude" / "worktrees"))
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(1, 0, 0), proc.stdout)

    def test_untracked_unignored_dir_is_warned_not_shared(self) -> None:
        """.codex 未入库也未忽略（内容也不被忽略）：不共享，一条「待提交」告警。"""
        self.write(".gitignore", ".worktrees/\n")
        self.commit_all()
        self.write(".codex/config.toml", "[memories]\n")
        wt = self.add_worktree("d4")
        proc = self.run_share(wt)
        self.assertFalse(os.path.lexists(wt / ".codex"))
        self.assertIn(self.PENDING, proc.stdout)
        self.assertIn(self.summary(0, 0, 1), proc.stdout)

    def test_untracked_unignored_is_warned_not_shared(self) -> None:
        """AGENTS.md 未入库也未忽略：不共享，告警含「待提交」。"""
        self.write(".gitignore", ".worktrees/\n")
        self.commit_all()
        self.write("AGENTS.md", "# 未提交\n")
        wt = self.add_worktree("t3")
        proc = self.run_share(wt)
        self.assertFalse((wt / "AGENTS.md").exists())
        self.assertIn(self.WARN_MARK, proc.stdout)
        self.assertIn(self.PENDING, proc.stdout)
        self.assertIn(self.summary(0, 0, 1), proc.stdout)

    def test_tracked_item_is_skipped_silently(self) -> None:
        """AGENTS.md 已入库：脚本不提它，worktree 检出自带。"""
        self.write(".gitignore", ".worktrees/\n")
        self.write("AGENTS.md", "# 入库\n")
        self.commit_all()
        wt = self.add_worktree("t4")
        proc = self.run_share(wt)
        self.assertEqual((wt / "AGENTS.md").read_text(encoding="utf-8"), "# 入库\n")
        self.assertNotIn("AGENTS.md", proc.stdout)
        self.assertIn(self.summary(0, 0, 0), proc.stdout)

    def test_trailing_slash_rule_gets_exclude_line(self) -> None:
        """.gitignore 写 .memory/（尾斜杠，不匹配软链）：脚本往 info/exclude 补一行 .memory，worktree status 为空。"""
        self.write(".gitignore", ".worktrees/\n.memory/\n")
        self.commit_all()
        self.write(".memory/MEMORY.md", "# 索引\n")
        wt = self.add_worktree("t5")
        proc = self.run_share(wt)
        self.assert_link_to(wt / ".memory", self.root / ".memory")
        self.assertIn(".memory", self.exclude_file().read_text(encoding="utf-8").splitlines())
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(1, 0, 0), proc.stdout)

    def test_existing_real_target_is_kept(self) -> None:
        """worktree 里已有内容不同的真实 AGENTS.md：不覆盖，告警。"""
        self.make_standard_fixture()
        wt = self.add_worktree("t6")
        self.write("AGENTS.md", "# worktree 自己的\n", cwd=wt)
        proc = self.run_share(wt)
        self.assertEqual((wt / "AGENTS.md").read_text(encoding="utf-8"), "# worktree 自己的\n")
        self.assertIn(self.WARN_MARK, proc.stdout)
        self.assertIn(self.summary(3, 0, 1), proc.stdout)

    def test_main_worktree_is_noop(self) -> None:
        """对根工作区执行：退出 0，提示是根工作区，不产生任何文件。"""
        self.make_standard_fixture()
        before = sorted(p.relative_to(self.root) for p in self.root.rglob("*") if ".git" not in p.parts)
        proc = self.run_share(self.root)
        self.assertIn(self.MAIN_NOOP, proc.stdout)
        after = sorted(p.relative_to(self.root) for p in self.root.rglob("*") if ".git" not in p.parts)
        self.assertEqual(before, after)

    def test_second_run_is_all_kept(self) -> None:
        """二次执行：新建 0，已就位 4。"""
        self.make_standard_fixture()
        wt = self.add_worktree("t7")
        self.run_share(wt)
        proc = self.run_share(wt)
        self.assertIn(self.summary(0, 4, 0), proc.stdout)

    # ── dsh 的记忆索引入口 AGENTS.local.md（只有这一条相对软链按文本重建） ──
    def make_index_link_fixture(self) -> None:
        """setup 接线后的形态：.memory 与 AGENTS.local.md 都被忽略，后者是指向 .memory/MEMORY.md 的相对软链。
        本机建不了文件软链（Windows 未开开发者模式）就跳过。"""
        self.write(".gitignore", ".worktrees/\n.memory\nAGENTS.local.md\n")
        self.commit_all()
        self.write(".memory/MEMORY.md", "# 索引\n")
        try:
            os.symlink(os.path.join(".memory", "MEMORY.md"), self.root / "AGENTS.local.md")
        except OSError as exc:
            self.skipTest(f"本机无权建文件软链：{exc}")

    def test_index_link_is_recreated_as_link(self) -> None:
        """根工作区有 setup 建的 AGENTS.local.md -> .memory/MEMORY.md：worktree 里按同一文本重建软链，而不是复制成会过期的副本；
        它经 worktree 自己的 .memory 链接解析，读到的是根工作区那份索引。二次执行计已就位，不告警。"""
        self.make_index_link_fixture()
        wt = self.add_worktree("idx")
        proc = self.run_share(wt)
        link = wt / "AGENTS.local.md"
        self.assertTrue(link.is_symlink(), proc.stdout)
        self.assertEqual(os.readlink(link).replace("\\", "/"), ".memory/MEMORY.md")
        self.write(".memory/MEMORY.md", "# 索引\n- 口令 FROTZ\n")      # 根工作区里索引更新
        self.assertIn("FROTZ", link.read_text(encoding="utf-8"), "worktree 里读到的必须是当前索引")
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(2, 0, 0), proc.stdout)               # .memory 与 AGENTS.local.md
        again = self.run_share(wt)
        self.assertIn(self.summary(0, 2, 0), again.stdout)

    def test_index_link_does_not_replace_real_file(self) -> None:
        """worktree 里已有同名真实文件，哪怕内容与索引相同：那是会过期的副本，不算已就位，也不覆盖，告警。"""
        self.make_index_link_fixture()
        wt = self.add_worktree("idx2")
        self.write("AGENTS.local.md", "# 索引\n", cwd=wt)
        proc = self.run_share(wt)
        self.assertFalse((wt / "AGENTS.local.md").is_symlink())
        self.assertTrue(any("AGENTS.local.md" in line for line in proc.stdout.splitlines() if line.startswith(self.WARN_MARK)),
                        proc.stdout)
        self.assertIn(self.summary(1, 0, 1), proc.stdout)               # .memory 新建，AGENTS.local.md 告警

    def test_index_link_is_not_created_when_memory_is_not_shared(self) -> None:
        """.worktree-share 用 !.memory 把记忆剔出了共享：worktree 里读不到索引，这时不建入口——建了也是悬空软链——
        只留一条点名它的告警。"""
        self.make_index_link_fixture()
        self.write(".worktree-share", "!.memory\n")
        self.commit_all()
        wt = self.add_worktree("nomem")
        proc = self.run_share(wt)
        self.assertFalse(os.path.lexists(wt / "AGENTS.local.md"), "不应留下指向不存在目标的软链")
        self.assertFalse(os.path.lexists(wt / ".memory"))
        self.assertTrue(any("AGENTS.local.md" in line for line in proc.stdout.splitlines() if line.startswith(self.WARN_MARK)),
                        proc.stdout)
        self.assertIn(self.summary(0, 0, 1), proc.stdout)
        self.assertEqual(self.status(wt), "")

    def test_index_link_resolves_to_checkout_when_memory_is_tracked(self) -> None:
        """.memory 入库的仓库：worktree 检出自带一份 .memory，重建的入口指向 worktree 自己那份索引。"""
        self.write(".gitignore", ".worktrees/\nAGENTS.local.md\n")
        self.write(".memory/MEMORY.md", "# 索引\n")
        self.commit_all()
        try:
            os.symlink(os.path.join(".memory", "MEMORY.md"), self.root / "AGENTS.local.md")
        except OSError as exc:
            self.skipTest(f"本机无权建文件软链：{exc}")
        wt = self.add_worktree("tracked")
        proc = self.run_share(wt)
        link = wt / "AGENTS.local.md"
        self.assertTrue(link.is_symlink(), proc.stdout)
        self.assertTrue(os.path.samefile(link, wt / ".memory" / "MEMORY.md"))
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(1, 0, 0), proc.stdout)

    # ── 别的相对软链照旧按文件复制 ──
    def test_other_relative_file_link_is_still_copied(self) -> None:
        """根工作区的 .env 是指向 envs/dev.env 的相对软链，envs/ 不在共享清单里：worktree 里得到的是读得到内容的真实文件，
        不是目标不存在的悬空软链。按文本重建只属于记忆索引入口那一条。"""
        self.write(".gitignore", ".worktrees/\n.env\nenvs/\n")
        self.commit_all()
        self.write("envs/dev.env", "DEMO_FLAG=1\n")
        try:
            os.symlink(os.path.join("envs", "dev.env"), self.root / ".env")
        except OSError as exc:
            self.skipTest(f"本机无权建文件软链：{exc}")
        wt = self.add_worktree("env")
        proc = self.run_share(wt)
        env_file = wt / ".env"
        self.assertFalse(env_file.is_symlink(), proc.stdout)
        self.assertEqual(env_file.read_text(encoding="utf-8"), "DEMO_FLAG=1\n")
        self.assertIn(self.COPIED, proc.stdout)
        self.assertIn(self.summary(1, 0, 0), proc.stdout)

    def test_copy_of_relative_link_left_by_older_script_counts_as_kept(self) -> None:
        """旧脚本把相对软链复制成了真实文件：升级后重跑，这些副本仍计「已就位」，不多出告警。"""
        self.write(".gitignore", ".worktrees/\n.env\n.env.*\n")
        self.commit_all()
        self.write(".env.shared", "SHARED=1\n")
        try:
            os.symlink(".env.shared", self.root / ".env.local")
        except OSError as exc:
            self.skipTest(f"本机无权建文件软链：{exc}")
        wt = self.add_worktree("old")
        self.write(".env.shared", "SHARED=1\n", cwd=wt)       # 旧脚本留下的两份副本
        self.write(".env.local", "SHARED=1\n", cwd=wt)
        proc = self.run_share(wt)
        self.assertFalse((wt / ".env.local").is_symlink())
        self.assertIn(self.summary(0, 2, 0), proc.stdout)

    # ── .worktree-share 配置 ──
    def test_conf_adds_custom_dir_and_file(self) -> None:
        """配置追加被忽略的目录 cache 与文件 local.toml：目录软链、文件副本。"""
        self.write(".gitignore", ".worktrees/\ncache/\nlocal.toml\n")
        self.write(".worktree-share", "# 本仓额外共享\ncache/\n./local.toml\n")
        self.commit_all()
        self.write("cache/blob", "b")
        self.write("local.toml", "k = 1\n")
        wt = self.add_worktree("c1")
        proc = self.run_share(wt)
        self.assert_link_to(wt / "cache", self.root / "cache")
        self.assertEqual((wt / "local.toml").read_text(encoding="utf-8"), "k = 1\n")
        self.assertFalse((wt / "local.toml").is_symlink())
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(2, 0, 0), proc.stdout)

    def test_conf_bang_removes_builtin(self) -> None:
        """配置写 !.env：根工作区被忽略的 .env 不出现在 worktree。"""
        self.write(".gitignore", ".worktrees/\n.env\n")
        self.write(".worktree-share", "!.env\n")
        self.commit_all()
        self.write(".env", "SECRET=1\n")
        wt = self.add_worktree("c2")
        proc = self.run_share(wt)
        self.assertFalse((wt / ".env").exists())
        self.assertIn(self.summary(0, 0, 0), proc.stdout)

    def test_conf_only_in_worktree_branch_counts(self) -> None:
        """根工作区没有 .worktree-share，worktree 分支里提交了一份：该项照样共享。"""
        self.write(".gitignore", ".worktrees/\ncache/\n")
        self.commit_all()
        self.write("cache/blob", "b")
        wt = self.add_worktree("c3")
        self.write(".worktree-share", "cache\n", cwd=wt)
        self.commit_all(cwd=wt)
        self.run_share(wt)
        self.assert_link_to(wt / "cache", self.root / "cache")

    def test_tracked_prefix_expands_ignored_children(self) -> None:
        """repos/.gitkeep 入库、repos/a 被忽略：worktree 里 repos 是真实目录，repos/a 是软链，.gitkeep 是检出文件。"""
        self.write(".gitignore", ".worktrees/\nrepos/*\n!repos/.gitkeep\n")
        self.write("repos/.gitkeep", "")
        self.write(".worktree-share", "repos\n")
        self.commit_all()
        self.write("repos/a/file", "x")
        wt = self.add_worktree("c4")
        proc = self.run_share(wt)
        self.assertTrue((wt / "repos").is_dir() and not (wt / "repos").is_symlink())
        self.assertTrue((wt / "repos" / ".gitkeep").is_file())
        self.assert_link_to(wt / "repos" / "a", self.root / "repos" / "a")
        self.assertEqual(self.status(wt), "")
        self.assertIn(self.summary(1, 0, 0), proc.stdout)

    def test_settings_local_in_conf_is_refused(self) -> None:
        """配置里写 .claude/settings.local.json：不共享，告警。"""
        self.write(".gitignore", ".worktrees/\n.claude/settings.local.json\n")
        self.write(".worktree-share", ".claude/settings.local.json\n")
        self.commit_all()
        self.write(".claude/settings.local.json", "{}\n")
        wt = self.add_worktree("c5")
        proc = self.run_share(wt)
        self.assertFalse((wt / ".claude" / "settings.local.json").exists())
        self.assertIn(self.WARN_MARK, proc.stdout)
        self.assertIn("settings.local.json", proc.stdout)

    # ── 末尾同步 Codex 记忆 ──
    def test_link_runs_memory_sync_when_codex_memories_exist(self) -> None:
        """link 末尾调一次同步：根工作区有 .memory 且伪 CODEX_HOME 里有本仓 cwd 的记忆，link 后主工作区多出 codex-*.md。"""
        self.write(".gitignore", ".worktrees/\n.memory\n")
        self.commit_all()
        self.write(".memory/MEMORY.md", "# 索引\n")
        codex = Path(self.temp_dir.name) / ".codex" / "memories"
        codex.mkdir(parents=True)
        (codex / "raw_memories.md").write_text(
            "## Thread `dddddddd-0000-0000-0000-000000000004`\nupdated_at: 2026-09-05T00:00:00+00:00\ncwd: "
            + str(self.root) + "\n\n---\ndescription: d\ntask_group: g\n---\n\n### Task 1: t\n\nPreference signals:\n- 句子 DDDD。\n",
            encoding="utf-8")
        wt = self.add_worktree("sync")
        proc = self.run_share(wt, env={**self.env(), "CODEX_HOME": str(Path(self.temp_dir.name) / ".codex")})
        files = list((self.root / ".memory").glob("codex-*.md"))
        self.assertTrue(files, proc.stdout + proc.stderr)
        self.assertIn("句子 DDDD", files[0].read_text(encoding="utf-8"))

    # ── 钩子集成 ──
    def test_git_worktree_add_triggers_sharing(self) -> None:
        """跑 setup.sh 后 git worktree add：钩子自动共享，无需手动调脚本。"""
        self.write(".gitignore", ".worktrees/\n.codex/\n")
        self.commit_all()
        self.run_setup_on_root()                     # 写 .memory、.codex/config.toml、settings.local.json、钩子
        self.commit_all()                            # .memory、AGENTS.md、CLAUDE.md 入库；.codex 与 settings.local.json 被忽略
        wt = self.add_worktree("hook")
        self.assertEqual((wt / ".codex" / "config.toml").read_text(encoding="utf-8"),
                         (self.root / ".codex" / "config.toml").read_text(encoding="utf-8"))
        self.assertFalse((wt / ".claude" / "settings.local.json").exists())
        self.assertEqual(self.status(wt), "")

    def test_hook_recreates_index_link_in_new_worktree(self) -> None:
        """跑 setup 后 git worktree add：钩子在新 worktree 里重建 AGENTS.local.md 软链，dsh 在那里起会话同样带上记忆索引。"""
        self.write(".gitignore", ".worktrees/\n.memory\n")
        self.commit_all()
        try:
            os.symlink("x", self.root / "probe.lnk")
        except OSError as exc:      # Windows 无符号链接特权
            self.skipTest(f"本机无权建文件软链：{exc}")
        os.unlink(self.root / "probe.lnk")
        self.run_setup_on_root()
        self.commit_all()                            # setup 往 .gitignore 追加的行入库；AGENTS.local.md 由 .git/info/exclude 忽略
        wt = self.add_worktree("hookidx")
        link = wt / "AGENTS.local.md"
        self.assertTrue(link.is_symlink(), "钩子应在 worktree 里重建记忆索引入口")
        self.assertTrue(os.path.samefile(link, self.root / ".memory" / "MEMORY.md"))
        self.assertEqual(self.status(wt), "")


if __name__ == "__main__":
    unittest.main()

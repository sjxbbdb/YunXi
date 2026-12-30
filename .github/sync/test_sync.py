"""Real local Git repos only. Run with python3 -B .github/sync/test_sync.py."""
import json
import subprocess
import tempfile
import unittest
from contextlib import chdir
from pathlib import Path

from sync import plan


def git(repo, *args):
    return subprocess.check_output(["git", "-C", repo, *args], text=True).strip()


def init(repo):
    git(repo.parent, "init", "-q", "-b", "main", str(repo))
    git(repo, "config", "user.name", "test")
    git(repo, "config", "user.email", "test@example.invalid")


def write(repo, name, value):
    file = repo / name
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(value)


def commit(repo):
    git(repo, "add", "-A")
    git(repo, "commit", "-qm", "fixture")
    return git(repo, "rev-parse", "HEAD")


class SyncTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.hub = self.base / "hub"
        init(self.hub)
        self.state = {}
        for name in ("Bot", "Voice"):
            repo = self.base / name
            init(repo)
            for path, text in [("notes", "base\n"), ("old", "before"), ("gone", "delete")]:
                write(repo, path, text)
                write(self.hub / "repos" / name, path, text)
            self.state[name] = {"main": commit(repo)}
        self.bot = self.base / "Bot"
        git(self.bot, "branch", "codex/desktop")
        self.state["Bot"]["codex/desktop"] = self.state["Bot"]["main"]
        write(self.hub, "repos/Bot/native/dsh", "only here")
        write(self.hub, ".github/workflows/sync.yml", "protected")
        write(self.hub, "SOURCES.json", json.dumps({"repos": [
            {"repo": "Bot", "branch": "codex/desktop"}, {"repo": "Voice", "branch": "main"}]}))
        write(self.hub, "SYNC.json", json.dumps(self.state))
        self.start = commit(self.hub)
        self.logs = []

    def run_plan(self, head=None):
        with chdir(self.hub):
            return plan(head or self.start, lambda n: (self.base / n).as_uri(), self.logs.append)

    def read(self, sha, path):
        return git(self.hub, "show", sha + ":" + path)

    def test_idle_is_noop(self):
        self.assertEqual(self.run_plan(), (None, []))

    def test_two_branches_rename_delete_mode_and_nested_workflow(self):
        (self.bot / "old").rename(self.bot / "new")
        (self.bot / "gone").unlink()
        write(self.bot, "memory-lab/start", "executable")
        (self.bot / "memory-lab/start").chmod(0o755)
        write(self.bot, ".github/workflows/sync.yml", "nested")
        sha = commit(self.bot)
        git(self.bot, "switch", "-q", "codex/desktop")
        write(self.bot, "native/ui", "ui")
        commit(self.bot)
        git(self.bot, "switch", "-q", "main")
        candidate, issues = self.run_plan()
        self.assertFalse(issues)
        files = git(self.hub, "ls-tree", "-r", candidate)
        self.assertNotIn("repos/Bot/gone", files)
        self.assertNotIn("repos/Bot/old", files)
        self.assertRegex(files, r"100755 blob .*repos/Bot/memory-lab/start")
        self.assertEqual(self.read(candidate, "repos/Bot/new"), "before")
        self.assertEqual(self.read(candidate, "repos/Bot/native/dsh"), "only here")
        self.assertEqual(self.read(candidate, "repos/Bot/native/ui"), "ui")
        self.assertEqual(self.read(candidate, ".github/workflows/sync.yml"), "protected")
        self.assertEqual(self.read(candidate, "repos/Bot/.github/workflows/sync.yml"), "nested")
        self.assertEqual(json.loads(self.read(candidate, "SYNC.json"))["Bot"]["main"], sha)
        self.assertEqual(self.run_plan(candidate), (None, []))

    def test_conflict_leaves_old_cursor_and_other_repo_can_advance(self):
        write(self.hub, "repos/Bot/notes", "hub")
        head = commit(self.hub)
        write(self.bot, "notes", "upstream")
        commit(self.bot)
        write(self.base / "Voice", "notes", "updated")
        commit(self.base / "Voice")
        result, issues = self.run_plan(head)
        self.assertEqual(issues, ["Bot/main"])
        self.assertIn("notes", str(self.logs))
        self.assertEqual(self.read(result, "repos/Bot/notes"), "hub")
        self.assertEqual(self.read(result, "repos/Voice/notes"), "updated")
        self.assertEqual(json.loads(self.read(result, "SYNC.json"))["Bot"], self.state["Bot"])
        self.assertEqual(self.run_plan(result), (None, ["Bot/main"]))

    def test_deleted_branch_and_rewritten_history_cannot_erase_hub(self):
        git(self.bot, "branch", "-D", "codex/desktop")
        git(self.bot, "switch", "--orphan", "rewrite", "-q")
        write(self.bot, "unrelated", "other history")
        commit(self.bot)
        git(self.bot, "branch", "-M", "main")
        self.assertEqual(self.run_plan(), (None, ["Bot/main", "Bot/codex/desktop"]))

    def test_push_rejects_racing_update_to_main(self):
        remote = self.base / "bare"
        git(self.base, "clone", "-q", "--bare", self.hub, remote)
        write(self.bot, "notes", "upstream")
        commit(self.bot)
        candidate, issues = self.run_plan()
        self.assertFalse(issues)
        write(self.hub, "README.md", "concurrent")
        head = commit(self.hub)
        git(self.hub, "push", "-q", remote, "HEAD:refs/heads/main")
        with self.assertRaises(subprocess.CalledProcessError):
            subprocess.run(["git", "-C", self.hub, "push", remote, candidate + ":refs/heads/main"],
                           check=True, capture_output=True)
        self.assertEqual(git(remote, "rev-parse", "HEAD"), head)
        retry, issues = self.run_plan(head)
        self.assertFalse(issues)
        git(self.hub, "push", "-q", remote, retry + ":refs/heads/main")
        self.assertEqual(self.read(retry, "README.md"), "concurrent")
        self.assertEqual(self.read(retry, "repos/Bot/notes"), "upstream")


if __name__ == "__main__":
    unittest.main()

"""Real process crashes at Goal checkpoints; no provider credentials required."""
from __future__ import annotations

import os
import shutil
import sqlite3
import subprocess
import sys
from pathlib import Path
from types import SimpleNamespace

import pytest

from gigaforge.core.continuity import inspect_cursor, tree_identity
from gigaforge.core.goal import GoalStore
from gigaforge.core.goal_workspace import GoalWorkspace
from gigaforge.core.langgraph_goal import run_goal_graph
from gigaforge.native_runtime import NativeExecutionError, inspect_journal

IDENTITY = "1" * 64
GOAL = "continuity-test"


class Author:
    def __init__(self, path):
        self.path = path
        self.budgets = []

    def run(self, prompt, **kwargs):
        self.budgets.append(kwargs["budget_tokens"])
        (self.path / "calc.txt").write_text("correct\n")
        return SimpleNamespace(accepted=True, status="succeeded", changed_files=["calc.txt"],
                               final_diff="test diff", tokens=7, calls=1, summary="fixed")


class Verifier:
    def __init__(self, passed=True):
        self.passed = passed
        self.calls = 0

    def verify(self, root, changed, goal):
        self.calls += 1
        assert (root / "calc.txt").read_text() == "correct\n"
        return SimpleNamespace(passed=self.passed, to_dict=lambda: {"passed": self.passed, "checks": []},
                               feedback=lambda: "verification failed" if not self.passed else "")


def invocation(root, *, author=None, verifier=None, resume=False, **kwargs):
    ws = GoalWorkspace(root, GOAL)
    if not resume:
        ws.prepare()
    return run_goal_graph(author or Author(ws.root), repo_root=ws.root, workspace=ws,
                          store=GoalStore(root), goal_id=GOAL, goal="fix", engine="native",
                          verifier=verifier or Verifier(), resume=resume, **kwargs)


def crash_child(root, phase):
    # The event is emitted only after the durable transition commit.
    def emit(event, payload):
        if event == "forgeflow.transition" and payload["node"] == phase:
            os._exit(73)
        if phase == "pending" and event == "goal.verify_start":
            os._exit(73)
    invocation(root, budget_tokens=20, max_cycles=3, approve=lambda _: True, emit=emit)
    raise AssertionError("expected process exit")


@pytest.fixture
def project(tmp_path, monkeypatch):
    monkeypatch.setenv("GIGAFORGE_CONTINUITY_ID", IDENTITY)
    root = tmp_path / "repo"
    root.mkdir()
    (root / "calc.txt").write_text("wrong\n")
    (root / "dependency.txt").write_text("unchanged\n")
    return root


def interrupt(root, phase="author"):
    repo = Path(__file__).resolve().parents[1]
    result = subprocess.run([sys.executable, str(Path(__file__).resolve()), str(root), phase],
                            cwd=repo, env={**os.environ, "PYTHONPATH": str(repo)},
                            capture_output=True, timeout=30)
    assert result.returncode == 73, result.stderr.decode(errors="replace")
    return GoalStore(root).root / f"{GOAL}.native.sqlite3"


def test_real_crash_resume_without_author_and_fresh_approval(project):
    journal = interrupt(project)
    initial, state, node, seq = inspect_cursor(journal, GOAL)
    assert (node, seq, state["tokens"], initial["budget_tokens"]) == ("verify", 1, 7, 20)
    assert GoalStore(project).load(GOAL)["tokens"] == 0  # projection deliberately stale
    author = Author(GoalWorkspace(project, GOAL).root)
    verifier = Verifier()
    approvals = []
    result = invocation(project, author=author, verifier=verifier, resume=True,
                        budget_tokens=900, max_cycles=8, approve=lambda diff: approvals.append(diff) or True)
    assert result.status == "completed" and result.tokens == 7 and result.budget_tokens == 20
    assert author.budgets == [] and verifier.calls == 1 and len(approvals) == 1
    assert (project / "calc.txt").read_text() == "correct\n"
    assert [t["node"] for t in inspect_journal(journal)["episodes"][0]["transitions"]] == ["author", "verify", "approve", "publish"]


@pytest.mark.parametrize("mutation", ["staged", "destination", "manifest", "new-file", "missing", "mode", "symlink"])
def test_refuses_changed_environment(project, mutation):
    journal = interrupt(project)
    ws = GoalWorkspace(project, GOAL)
    if mutation == "staged":
        (ws.root / "dependency.txt").write_text("different")
    elif mutation == "destination":
        (project / "dependency.txt").write_text("different")
    elif mutation == "manifest":
        ws.manifest_path.write_text(ws.manifest_path.read_text() + "\n")
    elif mutation == "new-file":
        (ws.root / "new.txt").write_text("new")
    elif mutation == "missing":
        shutil.rmtree(ws.root)
    elif mutation == "mode":
        if os.name != "posix": pytest.skip("POSIX mode check")
        (ws.root / "dependency.txt").chmod(0o700)
    else:
        try: (ws.root / "link").symlink_to(project / "dependency.txt")
        except OSError: pytest.skip("symlink creation unavailable")
    before = inspect_journal(journal)
    verifier = Verifier()
    with pytest.raises(RuntimeError, match="reconciliation"):
        invocation(project, resume=True, verifier=verifier, approve=lambda _: True)
    assert verifier.calls == 0 and inspect_journal(journal) == before
    assert (project / "calc.txt").read_text() == "wrong\n"
    if mutation == "missing": assert not ws.root.exists()


def test_approval_policy_cannot_be_removed(project):
    interrupt(project)
    with pytest.raises(NativeExecutionError, match="approval policy changed"):
        invocation(project, resume=True)


def test_environment_id_must_match(project, monkeypatch):
    interrupt(project)
    monkeypatch.setenv("GIGAFORGE_CONTINUITY_ID", "2" * 64)
    with pytest.raises(NativeExecutionError, match="environment identity changed"):
        invocation(project, resume=True, approve=lambda _: True)


@pytest.mark.parametrize("phase", ["verify", "approve", "pending"])
def test_no_replay_after_verification_approval_or_pending_action(project, phase):
    journal = interrupt(project, phase)
    before = inspect_journal(journal)
    with pytest.raises(NativeExecutionError, match="resumable|outcome unknown"):
        invocation(project, resume=True, approve=lambda _: True)
    assert inspect_journal(journal) == before
    assert (project / "calc.txt").read_text() == "wrong\n"


def test_terminal_projection_repaired_without_workspace_or_publication(project):
    journal = interrupt(project, "publish")
    assert not GoalWorkspace(project, GOAL).root.exists()
    assert GoalStore(project).load(GOAL)["status"] == "running"
    (project / "calc.txt").write_text("user change after completed publication\n")
    verifier = Verifier()
    result = invocation(project, resume=True, verifier=verifier)
    assert result.status == "completed" and result.tokens == 7 and verifier.calls == 0
    assert GoalStore(project).load(GOAL)["status"] == "completed"
    assert (project / "calc.txt").read_text().startswith("user change")
    assert inspect_journal(journal)["episodes"][0]["state"] == "completed"


def test_corrupt_initial_payload_rejected(project):
    journal = interrupt(project)
    with sqlite3.connect(journal) as db:
        db.execute("UPDATE forgeflow_initial_v1 SET state_json='{}'")
    with pytest.raises(NativeExecutionError, match="initial checkpoint integrity"):
        invocation(project, resume=True, approve=lambda _: True)


def test_no_opt_in_cannot_recover(project, monkeypatch):
    monkeypatch.delenv("GIGAFORGE_CONTINUITY_ID")
    interrupt(project)
    monkeypatch.setenv("GIGAFORGE_CONTINUITY_ID", IDENTITY)
    with pytest.raises(NativeExecutionError, match="no retained initial"):
        invocation(project, resume=True, approve=lambda _: True)


def test_retry_after_recovery_preserves_lifetime_budget(project):
    interrupt(project)
    author = Author(GoalWorkspace(project, GOAL).root)
    class Flaky(Verifier):
        def verify(self, root, changed, goal):
            self.passed = self.calls > 0
            return super().verify(root, changed, goal)
    verifier = Flaky()
    result = invocation(project, resume=True, author=author, verifier=verifier, approve=lambda _: True)
    assert result.status == "completed" and author.budgets == [13] and result.tokens == 14
    assert verifier.calls == 2


def test_tree_limits_and_special_files(project, monkeypatch):
    from gigaforge.core import continuity
    monkeypatch.setattr(continuity, "MAX_BYTES", 1)
    with pytest.raises(ValueError, match="byte limit"):
        tree_identity(project)
    monkeypatch.setattr(continuity, "MAX_BYTES", 1000)
    monkeypatch.setattr(continuity, "MAX_ENTRIES", 1)
    with pytest.raises(ValueError, match="entry limit"):
        tree_identity(project)


@pytest.mark.parametrize("degraded", [False, True])
def test_usage_report_must_not_be_missing_or_degraded(project, degraded):
    ws = GoalWorkspace(project, GOAL)
    class Unconfirmed(Author):
        def run(self, *args, **kwargs):
            result = super().run(*args, **kwargs)
            if degraded:
                result.degraded = [{"what": "subagent_usage"}]
            else:
                del result.tokens
            return result
    class Crash(BaseException): pass
    def emit(event, payload):
        if event == "forgeflow.transition" and payload["node"] == "author":
            raise Crash()
    with pytest.raises(Crash):
        invocation(project, author=Unconfirmed(ws.root), emit=emit)
    with pytest.raises(NativeExecutionError, match="usage report"):
        invocation(project, resume=True)


def _runtime(root, provider=True):
    from gigaforge.runtime import Runtime
    client = object() if provider else None
    return Runtime(pipeline=SimpleNamespace(client=client), client=client,
                   core_config=SimpleNamespace(repo_root=root), settings=None,
                   store=None, l0_store=None, firewall=None, indexer=None)


def test_runtime_dispatch_without_projection(project, monkeypatch):
    from gigaforge import runtime as mod
    interrupt(project)
    GoalStore(project)._path(GOAL).unlink()
    runtime = _runtime(project)
    author = Author(GoalWorkspace(project, GOAL).root)
    monkeypatch.setattr(mod, "build_runtime", lambda **kw: SimpleNamespace(
        can_run=True, pipeline=author, aclose=lambda: None))
    result = runtime.run_goal(goal_id=GOAL, engine="native", resume=True,
                              verifier=Verifier(), approve=lambda _: True)
    assert result.status == "completed" and not author.budgets
    assert GoalStore(project).load(GOAL)["tokens"] == 7


def test_runtime_repairs_terminal_projection_without_provider(project, monkeypatch):
    from gigaforge import runtime as mod
    interrupt(project, "publish")
    GoalStore(project)._path(GOAL).write_text("invalid json")
    monkeypatch.setattr(mod, "build_runtime", lambda **kw: pytest.fail("must not build provider"))
    result = _runtime(project, provider=False).run_goal(goal_id=GOAL, engine="native", resume=True)
    assert result.status == "completed" and result.tokens == 7
    assert GoalStore(project).load(GOAL)["status"] == "completed"


def test_context_change_rejected(project):
    interrupt(project)
    with pytest.raises(ValueError, match="cannot change objective or conversation context"):
        invocation(project, resume=True, conversation_context="changed task", approve=lambda _: True)


def test_concurrent_recovery_runs_verification_once(project):
    journal = interrupt(project)
    repo = Path(__file__).resolve().parents[1]
    command = [sys.executable, str(Path(__file__).resolve()), str(project), "race"]
    env = {**os.environ, "PYTHONPATH": str(repo)}
    processes = [subprocess.Popen(command, cwd=repo, env=env, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE) for _ in range(2)]
    try:
        results = [(p.communicate(timeout=30), p.returncode) for p in processes]
    finally:
        for p in processes:
            if p.poll() is None:
                p.kill()
                p.communicate()
    assert all(code in {0, 74} for _, code in results), results
    assert any(code == 0 for _, code in results), results
    assert (project.parent / "verify.log").read_text().splitlines() == ["verified"]
    assert inspect_journal(journal)["episodes"][0]["state"] == "completed"


def race_child(root):
    import time
    class SlowVerifier(Verifier):
        def verify(self, *args):
            with (root.parent / "verify.log").open("a") as f:
                f.write("verified\n")
            time.sleep(0.35)
            return super().verify(*args)
    try:
        result = invocation(root, resume=True, verifier=SlowVerifier(), approve=lambda _: True)
    except (NativeExecutionError, sqlite3.IntegrityError, OSError, RuntimeError):
        sys.exit(74)
    assert result.status == "completed"


if __name__ == "__main__":
    if sys.argv[2] == "race":
        race_child(Path(sys.argv[1]))
    else:
        crash_child(Path(sys.argv[1]), sys.argv[2])

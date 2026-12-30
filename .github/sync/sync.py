"""Prepare a one-way YunXi update in the object database. Never check out child code."""
import json
import os
import re
import subprocess
from pathlib import Path


def git(*args, data=None):
    return subprocess.run(["git", *args], input=data, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE, check=True).stdout


def oid(*args, data=None):
    return git(*args, data=data).decode().strip()


def public_git(*args):
    # Refuse repository redirects and do not use the runner's login to read a private source.
    return git("-c", "http.followRedirects=false", "-c", "credential.helper=", *args)


def replace_entry(tree, name, kind, sha):
    """Rebuild just one existing entry, preserving unrelated paths byte for byte."""
    entries = git("ls-tree", "-z", tree).split(b"\0")
    for i, entry in enumerate(entries):
        meta, _, path = entry.partition(b"\t")
        if path == name.encode() and meta.split()[1] == kind.encode():
            entries[i] = meta.rsplit(b" ", 1)[0] + b" " + sha.encode() + b"\t" + path
            return oid("mktree", "--missing", "-z", data=b"\0".join(entries))
    raise ValueError(f"总库缺失 {name} 或类型改变")


def upstream(url):
    refs = public_git("ls-remote", "--symref", url, "HEAD", "refs/heads/*").decode()
    heads, default = {}, None
    for line in refs.splitlines():
        value, ref = line.split("\t")
        if ref == "HEAD" and value.startswith("ref: refs/heads/"):
            default = value.removeprefix("ref: refs/heads/")
        if ref.startswith("refs/heads/"):
            heads[ref.removeprefix("refs/heads/")] = value
    return default, heads


def merge(current, old, new, url):
    # Fetch only changed sources. A rewritten history must not look like a mass deletion.
    public_git("fetch", "--quiet", "--no-tags", "--no-recurse-submodules",
               "--no-write-fetch-head", url, new)
    try:
        git("merge-base", "--is-ancestor", old, new)
    except subprocess.CalledProcessError as e:
        raise ValueError("旧版本不在上游历史中，请检查是否改写了历史") from e
    try:
        out = git("merge-tree", "--write-tree", "--name-only", "--no-messages", "-z",
                  "--merge-base=" + old, current, new)
    except subprocess.CalledProcessError as e:
        if e.returncode != 1:
            raise
        paths = [p.decode(errors="replace") for p in e.stdout.split(b"\0")[1:] if p]
        # Don't print untrusted filenames as Actions commands or Markdown.
        raise ValueError("合并冲突 " + json.dumps(paths[:12], ensure_ascii=False)) from e
    return out.split(b"\0", 1)[0].decode()


def plan(head, url_for, report):
    state = json.loads(git("show", head + ":SYNC.json"))
    sources = json.loads(git("show", head + ":SOURCES.json"))["repos"]
    if set(state) != {r["repo"] for r in sources}:
        raise ValueError("SYNC.json 与 SOURCES.json 的仓库列表不一致")
    root = oid("rev-parse", head + "^{tree}")
    repos = oid("rev-parse", head + ":repos")
    changes, blocked = [], []

    def stop(label, error):
        if isinstance(error, subprocess.CalledProcessError):
            error = error.stderr.decode(errors="replace").strip()[:450] or "Git 操作失败"
        blocked.append(label)
        report(f"暂停 {label} · {error}")

    for row in sources:
        name = row["repo"]
        branches = state[name]
        if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]+", name) or row["branch"] not in branches:
            raise ValueError("请检查仓库名和导入分支")
        url = url_for(name)
        try:
            default, tips = upstream(url)
            current = oid("rev-parse", head + ":repos/" + name)
        except (ValueError, subprocess.CalledProcessError) as e:
            stop(name, e)
            continue
        if default not in branches:
            stop(name, "默认分支发生变化，请检查 SYNC.json")
        for branch, old in branches.items():
            label = f"{name}/{branch}"
            new = tips.get(branch)
            if not new:
                stop(label, "来源分支已删除或改名")
                continue
            if not all(re.fullmatch("[0-9a-f]{40}", h) for h in (old, new)):
                raise ValueError("提交号格式错误")
            if new == old:
                report(f"未变 {label} · {new[:10]}")
                continue
            try:
                merged = merge(current, old, new, url)
                repos = replace_entry(repos, name, "tree", merged)
            except (ValueError, subprocess.CalledProcessError) as e:
                stop(label, e)
                continue
            current = merged
            branches[branch] = new
            changes.append(f"{label} {old[:10]} -> {new[:10]}")
            report("待推送 " + changes[-1])

    if not changes:
        return None, blocked
    lock = (json.dumps(state, indent=2, ensure_ascii=False) + "\n").encode()
    blob = oid("hash-object", "-w", "--stdin", data=lock)
    root = replace_entry(root, "repos", "tree", repos)
    root = replace_entry(root, "SYNC.json", "blob", blob)
    message = "同步云熙子库的增量更新\n\n" + "\n".join(changes) + "\n"
    return oid("commit-tree", root, "-p", head, data=message.encode()), blocked


def main():
    rows = []

    def report(message):
        # Indented code in the summary, prefixed single lines in the log.
        line = " ".join(message.splitlines())
        print("sync | " + line, flush=True)
        rows.append("    " + line)

    commit, blocked = plan(oid("rev-parse", "HEAD"),
                           lambda name: f"https://github.com/sjxbbdb/{name}.git", report)
    if "GITHUB_STEP_SUMMARY" in os.environ:
        with Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a") as file:
            print("## 云熙子库检查\n\n" + "\n".join(rows), file=file)
    if "GITHUB_OUTPUT" in os.environ:
        with Path(os.environ["GITHUB_OUTPUT"]).open("a") as file:
            print("commit=" + (commit or ""), file=file)
            print("blocked=" + ("yes" if blocked else "no"), file=file)
    elif blocked:
        raise SystemExit(1)
    if commit:
        print("候选提交 " + commit)


if __name__ == "__main__":
    main()

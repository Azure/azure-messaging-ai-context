#!/usr/bin/env python3
"""Decides the review round of a GitHub review workflow run.

Usage: github_review_round.py

The review workflows run it before the agent, in the checkout of the pull request. It reads GITHUB_REPOSITORY,
PR_NUMBER, HEAD_SHA, GH_TOKEN and GH_AW_WORKFLOW_ID_SANITIZED (set by gh-aw) from the environment.

The last review is the newest review on the pull request that the same workflow submitted, found by the gh-aw marker
in its body. The push is the change from that review's commit to the head. Both counts cover only the files the
reviews read: the files the pull request changes, except `deps/` and files that .gitattributes marks
`linguist-generated`. So a rebase doesn't count the base branch's changes, and generated files don't hide a rewrite.
Prints {"round", "pushLines", "pullRequestLines", "lastReviewCommit", "headCommit", "reason"}. "round" is "first"
when there is no earlier review or when its commit can't be fetched; then pushLines and lastReviewCommit are null.
"""

import json
import os
import re
import subprocess
import sys
import urllib.request

from review_round import decide_round

MARKER = re.compile(r"<!-- gh-aw-agentic-workflow:[^>]*?\bworkflow_id: ([\w.-]+)")


def sanitize(workflow_id):
    return re.sub(r"[^a-z0-9]", "", workflow_id.lower())


def get(path):
    api = os.environ.get("GITHUB_API_URL", "https://api.github.com")
    request = urllib.request.Request(
        api + path,
        headers={
            "Authorization": "Bearer " + os.environ["GH_TOKEN"],
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
        },
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def get_all(path):
    items = []
    page = 1
    while True:
        batch = get(f"{path}?per_page=100&page={page}")
        items += batch
        if len(batch) < 100:
            return items
        page += 1


def last_review_commit(repo, pr, workflow):
    last = None
    for review in get_all(f"/repos/{repo}/pulls/{pr}/reviews"):
        match = MARKER.search(review.get("body") or "")
        if (review.get("user") or {}).get("type") != "Bot" or not match or sanitize(match.group(1)) != workflow:
            continue
        if last is None or review["id"] > last["id"]:
            last = review
    return last["commit_id"] if last else None


def fetch(sha):
    return subprocess.run(["git", "fetch", "--quiet", "--no-tags", "--depth=1", "origin", sha]).returncode == 0


def generated(paths):
    """Returns the paths that .gitattributes marks linguist-generated."""
    if not paths:
        return set()
    output = subprocess.run(
        ["git", "check-attr", "-z", "--stdin", "linguist-generated"],
        input="\0".join(paths) + "\0",
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
    ).stdout
    fields = output.split("\0")
    # Output is path, attribute, value, repeated.
    return {fields[i] for i in range(0, len(fields) - 2, 3) if fields[i + 2] in ("set", "true")}


def reviewed_files(repo, pr):
    """Returns {path: changed lines} for the files the reviews read; a renamed file's old path maps to 0."""
    files = {}
    for changed in get_all(f"/repos/{repo}/pulls/{pr}/files"):
        files[changed["filename"]] = changed["additions"] + changed["deletions"]
        if changed.get("previous_filename"):
            files.setdefault(changed["previous_filename"], 0)
    skipped = generated(list(files)) | {path for path in files if path.startswith("deps/")}
    return {path: lines for path, lines in files.items() if path not in skipped}


def push_lines(base, head, files):
    # -z leaves paths unquoted, so that they match the API's file names.
    numstat = subprocess.run(
        ["git", "diff", "--numstat", "-z", "--no-renames", base, head],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
    ).stdout
    count = 0
    for record in numstat.split("\0"):
        if not record:
            continue
        added, removed, path = record.split("\t", 2)
        # Binary files show "-" for both counts.
        if path in files and added != "-":
            count += int(added) + int(removed)
    return count


def review_round(repo, pr, head, workflow):
    files = reviewed_files(repo, pr)
    result = {
        "round": "first",
        "pushLines": None,
        "pullRequestLines": sum(files.values()),
        "lastReviewCommit": None,
        "headCommit": head,
    }
    last = last_review_commit(repo, pr, workflow)
    if last is None:
        return dict(result, reason="no earlier review by this workflow")
    if not (fetch(last) and fetch(head)):
        return dict(result, reason=f"could not fetch the last reviewed commit {last} or the head {head}")
    lines = push_lines(last, head, files)
    return dict(
        result,
        round=decide_round(lines, result["pullRequestLines"]),
        pushLines=lines,
        lastReviewCommit=last,
        reason="changes since the last review by this workflow",
    )


def main():
    head = os.environ["HEAD_SHA"]
    try:
        result = review_round(
            os.environ["GITHUB_REPOSITORY"], os.environ["PR_NUMBER"], head, os.environ["GH_AW_WORKFLOW_ID_SANITIZED"]
        )
    except Exception as error:  # noqa: BLE001 - any failure falls back to a full review
        result = {
            "round": "first",
            "pushLines": None,
            "pullRequestLines": None,
            "lastReviewCommit": None,
            "headCommit": head,
            "reason": f"could not decide the round: {error}",
        }
    print(json.dumps(result))
    print(f"review round: {json.dumps(result)}", file=sys.stderr)


if __name__ == "__main__":
    main()

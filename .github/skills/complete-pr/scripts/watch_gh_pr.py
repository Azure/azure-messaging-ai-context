#!/usr/bin/env python3
"""Watches a GitHub pull request and exits on the first event that needs the agent. Watch-Pr.ps1 runs it for
GitHub pull requests; the events, exit codes and last line ("RESULT: <EVENT> <json>") match Watch-Pr.ps1.

Usage: watch_gh_pr.py <owner/repo> <number> [--stop-when-green] [--timeout-minutes 1440] [--interval 300] [--once]
                      [--user <gh account>]

  0 MERGED, 1 FAILED (a check failed), 2 TIMEOUT, 3 GREEN (every check passed, or there are none; only with
  --stop-when-green), 4 CONFLICTS, 5 ABANDONED (closed without merging), 6 THREADS (an unresolved review thread, a
  comment-only review or a PR comment is new or changed), 7 VOTES (a review approved, requested changes or was
  dismissed), 8 ERROR (10 failed polls in a row).
"""

import argparse
import json
import os
import subprocess
import sys
import time

QUERY = """query($o:String!,$n:String!,$p:Int!){repository(owner:$o,name:$n){pullRequest(number:$p){
  state merged mergedAt mergeCommit{oid} isDraft title mergeable mergeStateStatus reviewDecision headRefName
  autoMergeRequest{mergeMethod}
  reviews(last:50){nodes{id state author{login} submittedAt}}
  comments(last:50){nodes{id author{login} createdAt}}
  reviewThreads(first:100){nodes{id isResolved path line comments(last:1){nodes{id author{login} createdAt}}}}
  commits(last:1){nodes{commit{oid statusCheckRollup{contexts(first:50){nodes{
    __typename ... on CheckRun{name conclusion status detailsUrl} ... on StatusContext{context state targetUrl}}}}}}}
}}}"""
PASSED = {"SUCCESS", "NEUTRAL", "SKIPPED"}
FAILED = {"FAILURE", "ERROR", "TIMED_OUT", "CANCELLED", "ACTION_REQUIRED", "STARTUP_FAILURE"}


def gh_env(user):
    if not user:
        return dict(os.environ)
    tok = subprocess.run(["gh", "auth", "token", "--user", user], capture_output=True, text=True, timeout=60)
    return {**os.environ, "GH_TOKEN": tok.stdout.strip()} if tok.returncode == 0 else dict(os.environ)


def snapshot(repo, number, user):
    owner, name = repo.split("/")
    r = subprocess.run(["gh", "api", "graphql", "-f", f"query={QUERY}", "-F", f"o={owner}", "-F", f"n={name}",
                        "-F", f"p={number}"], capture_output=True, text=True, timeout=120, env=gh_env(user))
    if r.returncode:
        raise RuntimeError(r.stderr.strip()[:300])
    pr = json.loads(r.stdout)["data"]["repository"]["pullRequest"]
    rollup = pr["commits"]["nodes"][0]["commit"]["statusCheckRollup"] if pr["commits"]["nodes"] else None
    checks = []
    for c in ((rollup or {}).get("contexts") or {}).get("nodes", []):
        if c["__typename"] == "CheckRun":
            checks.append({"name": c["name"], "result": (c["conclusion"] or c["status"]).upper(), "url": c["detailsUrl"]})
        else:
            checks.append({"name": c["context"], "result": c["state"].upper(), "url": c["targetUrl"]})
    return {
        "state": pr["state"], "merged": pr["merged"], "mergedAt": pr["mergedAt"],
        "mergeCommit": (pr["mergeCommit"] or {}).get("oid"), "title": pr["title"], "isDraft": pr["isDraft"],
        "mergeable": pr["mergeable"], "mergeStateStatus": pr["mergeStateStatus"],
        "reviewDecision": pr["reviewDecision"], "autoMerge": bool(pr["autoMergeRequest"]),
        "headRefName": pr["headRefName"],
        "reviews": {n["id"]: {"state": n["state"], "author": (n["author"] or {}).get("login"),
                              "at": n["submittedAt"]} for n in pr["reviews"]["nodes"]},
        "comments": {n["id"]: (n["author"] or {}).get("login") for n in pr["comments"]["nodes"]},
        "threads": {n["id"]: {"resolved": n["isResolved"], "path": n["path"], "line": n["line"],
                              "last": (n["comments"]["nodes"] or [{}])[0].get("id"),
                              "author": ((n["comments"]["nodes"] or [{}])[0].get("author") or {}).get("login")}
                    for n in pr["reviewThreads"]["nodes"]},
        "checks": checks,
    }


def branch_exists(repo, branch, user):
    r = subprocess.run(["gh", "api", f"repos/{repo}/branches/{branch}"], capture_output=True, text=True, timeout=60,
                       env=gh_env(user))
    return r.returncode == 0


def summary(s):
    return {k: s[k] for k in ("state", "title", "isDraft", "mergeable", "mergeStateStatus", "reviewDecision",
                              "autoMerge", "checks")} | {
        "approvals": sorted({r["author"] for r in s["reviews"].values() if r["state"] == "APPROVED"}),
        "activeThreads": sum(1 for t in s["threads"].values() if not t["resolved"])}


def status_line(s):
    checks = "; ".join(f"{c['name']}={c['result']}" for c in sorted(s["checks"], key=lambda c: c["name"]))
    sm = summary(s)
    return (f"{checks or 'no checks'} | {s['mergeStateStatus']} | review {s['reviewDecision']}, approvals: "
            f"{', '.join(sm['approvals']) or '-'} | active threads: {sm['activeThreads']}")


def now():
    return time.strftime("%Y-%m-%d %H:%M:%SZ", time.gmtime())


def result(event, data, code):
    print(f"{now()} RESULT: {event} {json.dumps(data)}", flush=True)
    sys.exit(code)


def check(s, base, repo, user, stop_when_green):
    if s["merged"]:
        result("MERGED", {"mergedAt": s["mergedAt"], "mergeCommit": s["mergeCommit"], "title": s["title"],
                          "approvals": summary(s)["approvals"], "sourceBranch": s["headRefName"],
                          "sourceBranchDeleted": not branch_exists(repo, s["headRefName"], user)}, 0)
    if s["state"] == "CLOSED":
        result("ABANDONED", {"title": s["title"]}, 5)
    if s["mergeable"] == "CONFLICTING":
        result("CONFLICTS", summary(s), 4)
    failed = [c for c in s["checks"] if c["result"] in FAILED]
    if failed:
        result("FAILED", {"failed": failed} | summary(s), 1)
    if stop_when_green and all(c["result"] in PASSED for c in s["checks"]):
        result("GREEN", {"checks": s["checks"], "noChecks": not s["checks"]} | summary(s), 3)
    reviews = {k: v for k, v in s["reviews"].items()
               if k not in base["reviews"] or base["reviews"][k]["state"] != v["state"]}
    threads = {k: v for k, v in s["threads"].items()
               if not v["resolved"] and (k not in base["threads"] or base["threads"][k]["last"] != v["last"])}
    comments = {k: v for k, v in s["comments"].items() if k not in base["comments"]}
    if threads or comments or any(v["state"] == "COMMENTED" for v in reviews.values()):
        result("THREADS", {"threads": threads, "comments": comments, "reviews": reviews} | summary(s), 6)
    if reviews:
        result("VOTES", {"reviews": reviews} | summary(s), 7)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("repo")
    ap.add_argument("number", type=int)
    ap.add_argument("--stop-when-green", action="store_true")
    ap.add_argument("--timeout-minutes", type=int, default=1440)
    ap.add_argument("--interval", type=int, default=300)
    ap.add_argument("--once", action="store_true")
    ap.add_argument("--user", help="gh account to act as (default: the active one)")
    a = ap.parse_args()

    base = snapshot(a.repo, a.number, a.user)
    if a.once:
        print(json.dumps(summary(base) | {"headRefName": base["headRefName"], "mergeCommit": base["mergeCommit"]},
                         indent=1))
        return
    deadline = time.time() + a.timeout_minutes * 60
    errors, last, s = 0, "", base
    while True:
        if s is None:
            try:
                s = snapshot(a.repo, a.number, a.user)
                errors = 0
            except Exception as e:  # noqa: BLE001
                errors += 1
                print(f"{now()} poll error {errors}: {e}", flush=True)
                if errors >= 10:
                    result("ERROR", {"message": str(e)}, 8)
        if s is not None:
            line = status_line(s)
            if line != last:
                print(f"{now()} {line}", flush=True)
                last = line
            check(s, base, a.repo, a.user, a.stop_when_green)
        if time.time() >= deadline:
            result("TIMEOUT", {"summary": last}, 2)
        time.sleep(a.interval)
        s = None


if __name__ == "__main__":
    main()

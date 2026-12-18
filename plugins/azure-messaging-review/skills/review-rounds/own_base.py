#!/usr/bin/env python3
"""Finds where a strict rules review starts: after its own last review, not Agency Review's.

Usage: own_base.py <prepare output directory>

`agency review prepare` infers the base iteration from every earlier review it trusts on the pull request, so the
strict rules review would start after Agency Review's last review too, and skip a push that Agency Review finished
first. Each run summary Agency posts carries the digest of the review configuration that produced it. This script
reads the run summaries that prepare lists in `review-prior-comments-pr-<id>.json`, keeps the completed ones whose
configuration digest is the current run's, and takes the newest iteration among them as the review's own base.

Prints {"action", "ownBaseIteration", "inferredBaseIteration", "targetIteration", "configDigest"}, where action is:
- "keep": use this prepare run as it is (a full review, or one that already starts at the own base);
- "full": no earlier review with this configuration, so run prepare again with --full-review;
- "rebase": run prepare again with --base-iteration <ownBaseIteration>;
- "none": this configuration already reviewed the target iteration; nothing needs review.
"""

import base64
import glob
import json
import os
import re
import sys

SUMMARY_MARKER = re.compile(r"<!--\s*agency-review-run-summary:v1:\s*([A-Za-z0-9+/=_-]+)\s*-->")
REVIEWED_OUTCOMES = {"completed", "partial"}


def read_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def digest_hex(digest):
    """Returns the hex part of a digest such as "sha256:v1:<hex>" or "sha256:v1-native:<hex>"."""
    return digest.rsplit(":", 1)[-1].lower() if digest else None


def run_config_digest(run):
    """Returns the configuration digest of the prepare run in directory run, or None."""
    context = os.path.join(run, "terminal-summary-context.json")
    if os.path.exists(context):
        digest = read_json(context).get("config_digest")
        if digest:
            return digest_hex(digest)
    telemetry = os.path.join(run, "review-telemetry.json")
    if os.path.exists(telemetry):
        properties = (read_json(telemetry).get("started") or {}).get("properties") or {}
        return digest_hex(properties.get("resolved_config_digest"))
    return None


def decode_summary(content):
    """Returns the run summary payload in a comment, or None."""
    match = SUMMARY_MARKER.search(content or "")
    if not match:
        return None
    data = match.group(1).replace("-", "+").replace("_", "/")
    data += "=" * (-len(data) % 4)
    try:
        return json.loads(base64.b64decode(data).decode("utf-8"))
    except (ValueError, UnicodeDecodeError):
        return None


def own_reviewed_iterations(prior_comments, pull_request_id, config_digest):
    """Yields the iterations of the completed run summaries that the configuration with config_digest posted."""
    for thread in prior_comments.get("existingAgentComments") or []:
        comments = [thread.get("agentComment") or {}] + list(thread.get("replies") or [])
        for comment in comments:
            summary = decode_summary(comment.get("content"))
            if not summary or summary.get("outcome") not in REVIEWED_OUTCOMES:
                continue
            if summary.get("pull_request_id") not in (None, pull_request_id):
                continue
            if digest_hex(summary.get("resolved_config_digest")) != config_digest:
                continue
            if isinstance(summary.get("iteration"), int):
                yield summary["iteration"]


def decide(run):
    result = read_json(os.path.join(run, "prepare-result.json"))
    scope = result.get("pullRequestScope") or {}
    decision = {
        "action": "keep",
        "ownBaseIteration": None,
        "inferredBaseIteration": scope.get("baseIteration"),
        "targetIteration": scope.get("targetIteration"),
        "configDigest": run_config_digest(run),
    }
    if scope.get("reviewMode") != "incremental":
        return decision
    prior = glob.glob(os.path.join(run, "review-prior-comments-pr-*.json"))
    if not prior or not decision["configDigest"]:
        # Without the earlier reviews or this run's digest, prepare's own inference is the best there is.
        return decision
    iterations = list(own_reviewed_iterations(read_json(prior[0]), result.get("pullRequestId"),
                                              decision["configDigest"]))
    if not iterations:
        decision["action"] = "full"
        return decision
    own = max(iterations)
    decision["ownBaseIteration"] = own
    target = decision["targetIteration"]
    if isinstance(target, int) and own >= target:
        decision["action"] = "none"
    elif own != decision["inferredBaseIteration"] or result.get("status") != "ready":
        decision["action"] = "rebase"
    return decision


def main(argv):
    if len(argv) != 2:
        sys.exit(__doc__)
    print(json.dumps(decide(argv[1])))


if __name__ == "__main__":
    main(sys.argv)

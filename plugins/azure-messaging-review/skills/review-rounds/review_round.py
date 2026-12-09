#!/usr/bin/env python3
"""Decides the review round of an incremental Agency review.

Usage: review_round.py <incremental review bundle> <full review bundle>

Both bundles come from `agency review prepare` for the same pull request: the first without `--full-review`, the
second with it. Prints {"round": "first" | "later", "pushLines": n, "pullRequestLines": m}, where a line is an
added or removed line of a hunk. pullRequestLines counts the whole pull request at the new head, from its merge
base, not its first iteration. The round is "first" when the push changes more than a quarter of those lines.
"""

import json
import sys

REWRITE_SHARE = 0.25


def decide_round(push_lines, pull_request_lines):
    """Returns "first" when the push changes more than REWRITE_SHARE of the pull request's lines, else "later"."""
    if pull_request_lines == 0 or push_lines > REWRITE_SHARE * pull_request_lines:
        return "first"
    return "later"


def changed_lines(path):
    with open(path, encoding="utf-8") as f:
        bundle = json.load(f)
    count = 0
    for hunk in bundle.get("hunks") or []:
        for line in (hunk.get("diff") or "").splitlines():
            # Hunk diffs have no file headers, so every line starting with + or - is a change.
            if line.startswith(("+", "-")):
                count += 1
    return count


def main(argv):
    if len(argv) != 3:
        sys.exit(__doc__)
    push = changed_lines(argv[1])
    pull_request = changed_lines(argv[2])
    review_round = decide_round(push, pull_request)
    print(json.dumps({"round": review_round, "pushLines": push, "pullRequestLines": pull_request}))


if __name__ == "__main__":
    main(sys.argv)

---
name: review-rounds
description: How the azure-messaging-review reviews scale their findings to the review round - every violation in the first review of a pull request, then only the new changes, in proportion to their size - which lines count as changed, and how findings stay consistent with the pull request's earlier threads and with each other. Used by the strict-rules-review agent and the GitHub review workflows; not a rule family.
---

# Review rounds

A pull request is reviewed when it is published and again after each push. A person reviews the first round for
everything, down to the nits, and later rounds mostly for whether the new changes fix what was raised and are right
themselves. The reviews do the same, so a pull request that was reviewed thoroughly doesn't collect new nits on every
push.

## First round

The first review of a pull request, and any review whose changes since the last review are more than a quarter of
the lines the whole pull request changes at its new head, such as a rewrite. The whole pull request is measured from
its merge base, not from its first iteration: a 5-line push to a pull request that now changes 115 lines is a later
round, even when its first iteration changed only 10. Review everything the pull request adds or changes, and report
every violation the review's own instructions ask for.

## Later rounds

Every other review. Its changes are the lines added or changed since the last review, the push. Read them in the
context of the whole pull request, then:

1. For each existing thread the push responds to, check that the change fixes it without a new problem. Report a fix
   that is incomplete or wrong.
2. Report problems in the lines the push adds or changes, and in text the push makes wrong. Don't go back over text
   the push doesn't touch, even when it breaks a rule: earlier rounds reviewed it.
3. When the push adds or changes fewer than 10 lines, report only `blocking` and `suggestion` problems, not `info`
   ones. A small push rarely needs more than one or two findings.
4. On text the push writes to fix an earlier thread, report only `blocking` and `suggestion` problems: a wording
   (`info`) finding on fix text starts another round for little gain, and the prose rules always find one.

## Changed lines

Every review checks only the lines a pull request adds or changes. Text the pull request only moves counts as
unchanged:

- a block moved within a file or to another file, including a renamed or moved file, and a requirements doc whose
  requirement IDs changed only their module prefix;
- lines that are only re-indented or re-wrapped.

Review only what a move also edits, and text the move makes wrong. Requirements nested under a new lead keep their
wording but gain the lead's condition: review the lead, and whether each nested requirement still holds and keeps its
ID under it, not their wording. When a file looks new, check whether the pull request deletes or renames a file with
the same text.

## Earlier threads and other findings

In every round:

- Don't ask to undo what a thread of this pull request asked for, whether a person or a review raised it: don't ask
  to restore text a thread asked to remove, to remove text a thread asked for, or to restructure text a thread asked
  to write that way. A person's request settles the wording and structure of that text for this pull request. When a
  change a thread asked for is wrong (the code now misbehaves or leaks, or the doc now disagrees with the code), or no
  longer holds because the code changed since (a removed branch can be reached again), report it in a finding that
  names the thread and says what is wrong or what changed. A change that only conflicts with a rule isn't wrong when a
  person asked for it.
- The findings of one review agree with each other, across every rule document it applies. When one asks to remove
  a requirement, branch or section (it can't be reached, has no behavior, or is routine cleanup), don't also ask to
  reword, split or extend it.
- Text you suggest, as a replacement or in a finding's message, follows every rule itself. Before posting text for a
  requirements doc, check it against the rules that fixes most often break, with their exceptions: SRS-CASES,
  SRS-UNAMBIGUOUS, SRS-SELF-CONTAINED, SRS-NO-INTERNAL-STATE and SRS-THIS-MODULE-ONLY. When you can't write text that
  passes them, describe the change instead.

## Deciding the round

In Azure DevOps, `agency review prepare` reviews the changes since the last completed review when there was one: its
result has `pullRequestScope.reviewMode` set to `incremental`. Run prepare again with `--full-review` into another
directory, then `python review_round.py <incremental bundle> <full bundle>` from this skill's folder. It counts the
changed lines in each bundle and prints `{"round", "pushLines", "pullRequestLines"}`; `round` is `first` when the
push is more than a quarter of the pull request, and `later` otherwise.

On GitHub, the review workflows run `github_review_round.py` before the review. It finds the commit of the
workflow's last review on the pull request, counts the changed lines from that commit to the head, and decides the
round the same way. Both counts cover only the files the reviews read: not `deps/`, and not files that
`.gitattributes` marks `linguist-generated`. A review with no findings still submits a review, so that the next one
finds its commit; a strict review of a pull request that changes no file it covers submits none.

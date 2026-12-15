# Azure Messaging AI Context

Shared AI context files for Azure Messaging C repositories — copilot instructions, coding standards, skills, and helper scripts.

## Purpose

This repository decouples AI context (Copilot instructions, coding conventions, skills, scripts) from `c-build-tools` so that AI context updates don't trigger submodule propagation across all consuming repos.

## Structure

```
.github/
├── copilot-instructions.md          # Build infrastructure AI instructions
├── general_coding_instructions.md   # Coding standards and conventions
├── scripts/                         # Helper scripts
│   ├── parse_github_pr_comments.ps1
│   ├── parse_pr_threads.ps1
│   ├── run_coverage.ps1
│   └── watch_prs.ps1
└── skills/                          # Copilot skills
    ├── address-pr-comments/
    ├── apply-change-to-repo-hierarchy/
    ├── complete-pr/
    ├── create-new-task/
    ├── diagnose-blocked-pr/
    ├── document-existing-design/
    ├── extract-learnings/
    ├── review-design-doc/
    ├── run-coverage/
    ├── team-chat/
    ├── triage-gate-failure/
    ├── watch-multiple-pr-status/
    └── write-design-doc/
plugins/
└── azure-messaging-review/          # Agency Review rules and authoring skills (see its README)
```

## Usage

Consuming repos add this as a git submodule:
```bash
git submodule add https://github.com/Azure/azure-messaging-ai-context.git deps/azure-messaging-ai-context
```

Then reference the files in `.github/copilot-instructions.md`:
```markdown
#file:../deps/azure-messaging-ai-context/.github/copilot-instructions.md
#file:../deps/azure-messaging-ai-context/.github/general_coding_instructions.md
```

## Personal settings for the PR skills

`complete-pr` takes a self-reviewed draft pull request to merged: it publishes it, watches the gate (with
`triage-gate-failure` for failures), posts the review ask with `team-chat`, and hands review comments back.
Personal settings stay out of this public repository: each user keeps their team chats, gh account and Teams
personas in a personal `my-team-settings` skill. See [team-chat](.github/skills/team-chat/SKILL.md) and its
[settings template](.github/skills/team-chat/settings-template.md).

## Agency Review rules

[`plugins/azure-messaging-review`](plugins/azure-messaging-review/README.md) holds the review rules Agency Review applies to pull requests in the repositories that opt in. It also has the `write-requirements`, `implement-requirements` and `write-unit-tests` skills, which load in `agency copilot` sessions of those repositories and write requirements docs, code and unit tests that follow the rules.
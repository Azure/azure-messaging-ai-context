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
    ├── create-new-task/
    ├── diagnose-blocked-pr/
    ├── document-existing-design/
    ├── extract-learnings/
    ├── review-design-doc/
    ├── run-coverage/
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

## Agency Review rules

[`plugins/azure-messaging-review`](plugins/azure-messaging-review/README.md) holds the review rules Agency Review applies to pull requests in the repositories that opt in. It also has the `write-requirements`, `implement-requirements` and `write-unit-tests` skills, which load in `agency copilot` sessions of those repositories and write requirements docs, code and unit tests that follow the rules.
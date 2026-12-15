---
name: my-team-settings
description: My personal settings for the shared team-chat and complete-pr skills, with my team chats, the gh account for GitHub pull requests, and my Teams personas (<list the characters>). Load it with team-chat or complete-pr, and when I ask to post "as <character>" or in a persona.
---

# My team settings

Personal settings for the shared team-chat and complete-pr skills of azure-messaging-ai-context. Keep this
skill in your personal skills folder (`~/.copilot/skills/my-team-settings/SKILL.md`), not in a repository.

## Team chats

| Work | Chat id |
|---|---|
| Default: <team or repository>, and anything not below | `19:<id>@thread.v2` |
| <repository or area> | `19:<id>@thread.v2` |

## GitHub

Pass `-GhUser <account>` to the complete-pr scripts for GitHub pull requests. Leave this section out to use the
active gh account.

## Personas

Leave the table empty for no personas. See team-chat "Personas" for the rules, and "Adding a persona" for the
sections of a persona file.

| Persona | File | Prefix |
|---|---|---|
| <Character (Show)> | `personas/<name>.md` | <emoji> + `[<Name>Bot]` |

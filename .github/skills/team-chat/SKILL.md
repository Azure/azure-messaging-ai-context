---
name: team-chat
description: Post to the user's team Teams chats on their behalf and read the responses. Covers which chat to use (from the user's personal my-team-settings skill), the 🤖 [MrBot] prefix and the format of PR review and re-review asks, optional personas that restyle a post in a character's voice (persona files each user keeps in their own settings skill), and how to tell that a reviewer has looked (a reaction other than 👀, a reply, or a message about the PR). Use when posting a PR review ask, re-review ask, heads-up or question to the team, when the user asks to post "as <character>" or in a persona, or when checking whether the team responded.
---

# Team chat

Messages go out under the user's name, so every message starts with `🤖 [MrBot] `, or with the persona's
prefix when a persona is on (see "Personas").

## Personal settings

This repository is public, so the chats and the personas are not here. Each user keeps them in a personal skill
named `my-team-settings`, in their personal skills folder (`~/.copilot/skills/my-team-settings/`). Load it
before posting when it is available.

To create it, copy [settings-template.md](settings-template.md) to
`~/.copilot/skills/my-team-settings/SKILL.md` and fill it in; persona files go in `personas/` next to it.
Without it, ask the user which chat to use, and post without a persona.

## Which chat

Pick the chat from the settings' chat table by what the work is about, usually the PR's repository. To find a
chat's id, list the user's chats with `teams-ListChats` and match the topic or the members; suggest adding a
chat the user names to their settings.

A message addressed to one person (for example, letting a reviewer know their comment was addressed) goes to
them directly with `teams-SendMessageToUser` and their UPN.

## Sending

Use `teams-SendMessageToChat` with `contentType: html`. Keep it to one or two sentences: what the change
does, the PR link, and that the gate is green. Add context only when it helps a reviewer decide to look
(for example "cleanup for an earlier item" or "follow-up to !123").

- Review ask: `🤖 [MrBot] Small fix ready for review: <a href="URL">PR !N</a>. <what it does, one sentence>. Gate is green. Thanks!`
- Re-review ask, after addressing comments: `🤖 [MrBot] Addressed the comments on <a href="URL">PR !N</a> (<one line on what changed>). Could you take another look?` Mention the reviewers who commented.

Mentions need the person's Teams id: get it from `teams-ListChatMembers` by matching their email, then pass
`mentions` and write `@Display Name` in the content. With mentions the content is parsed as a regex, so write a
literal backslash as `&#92;`. No Markdown, since Teams renders HTML only. Post one message per review round,
not status chatter.

Save the returned message id with the chat id (for example in a worktrack note): the acknowledgement check
needs it.

## Personas

A persona restyles a Teams post in a character's voice, for fun. It is off unless the user asks for one ("as
<character>", "<character> mode") for a message or a PR; complete-pr records it so every later post for that
PR uses it. PR threads and work item comments never use a persona.

The user's personas are the rows of the personas table in their settings: the character, its file and its
prefix. If the user asks for a persona that is not there, say so and post without one. Read the persona file
before writing. It gives the prefix, the voice, how the character tells the facts, a bank of lines and what
that character must not say. The rules for every persona:

- **Shape:** `<prefix><b>"<one in-character line>"</b> <the facts, told in voice>. <optional short sign-off>`,
  a short paragraph (three to five short sentences). The facts are the same as without a persona: what the
  change does, the PR link, the gate result and the ask, all exactly right and easy to find. The character
  tells them, though: the sentences around the facts sound like the character (rhythm, framing, asides),
  lightly. Not every sentence needs a joke, but none should read like the plain MrBot template. Each persona
  file has a "Telling the facts" section showing how. For example, with a pirate persona:
  - Flat (avoid): `<b>"Arr, ahoy."</b> PR !N retries block store calls on a timer. Gate is green. Thanks!`
  - In voice: `<b>"Arr, no more sleepin' on watch."</b> <a>PR !N</a> stops block store retries from just
    sleepin'; each one gets its own timer now, like a proper ship's bell. The gate be green, I checked the
    rigging twice. Would a mate spare a look?`
- **One headline bit:** the bold opener carries the big joke; the rest is voice, not a second punchline. At
  most one verbatim quote per message.
- **Riff on the change.** The best lines react to what the PR actually does (the retry, the handle, the leak),
  not a generic catchphrase.
- **Don't repeat yourself:** read the chat's last 20 messages before posting and don't reuse a line or quote
  that is already there.
- **Kind to people:** the joke lands on the code, the build, the bot or the user, never on a named coworker.
  No profanity, innuendo, or offensive storylines from the source material.
- **Read the room:** skip the persona when the post is about an incident, an outage, on-call, or anything
  someone could read as serious.

### Adding a persona

A persona is one Markdown file in the settings skill's `personas/` folder, plus a row in its personas table.
The file has these sections:

- `## Prefix`: the exact HTML that starts every post, an emoji in place of 🤖 and a tag that still says it is
  the bot (for example `[PirateBot]`).
- `## Voice`: how the character talks, in bullets: openers, running gags, rhythm, what to stay away from.
- `## Writing the line`: how the character reacts to what a PR does, with example lines.
- `## Telling the facts`: how the character says what the change does, the scope, the gate and the ask, with a
  flat and an in-voice example of a whole message.
- `## Lines by situation`: openers for a review ask, a re-review ask, a fix, a cleanup, a series of PRs.
- `## Quote bank`: verified quotes of the character, kept short, used at most once per message.
- `## Avoid`: lines, topics and storylines the character must not use at work.
- `## Example`: one complete message.

Keep the research behind a persona (source URLs, every verified quote, misattributed lines) in
`personas/sources/`, and read it only when adding lines to the persona file.

A Teams custom emoji is sent as `<customemoji id="<id>" alt="<name>"></customemoji>`; Graph fills in the image
source for the new message. To find an emoji's id, post it in the self-chat (`48:notes`) and read that message
with `teams-ListChatMessages`.

## Has anyone looked?

A reviewer has looked when any of these is true:

- A reaction on the message from someone other than the user that is not 👀 (`eyes`). 👀 only means
  "looking". The user's Teams id is in `teams-ListChatMembers`, matched by their email.
- A reply to the message or a later message about the PR (it names the PR number, links it, or replies to the
  message) that says they looked, commented, approved or are done.
- (From the PR) the reviewer set a vote.

Check with `teams-GetChatMessage` (`include: reactions`) on the saved message. Its `reactions` list, absent when
there are none, gives each reaction's type and user. Then check `teams-ListChatMessages` (`top` 20) for later
messages. Graph throttles chat reads (HTTP 429, "retry after 1 minute"): wait at least a
minute before retrying, prefer the single-message call, and check no more often than every 30 minutes while
waiting.

If the `teams-*` tools are not loaded, send with `workiq-create_entity` on `/chats/{id}/messages`.

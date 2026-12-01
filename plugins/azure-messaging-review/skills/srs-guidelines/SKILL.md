---
name: srs-guidelines
description: Judgment rules for SRS requirements docs and the code they specify in the Azure Messaging C, C# and Rust repositories - naming the right calls and values, specifying only observable behavior, covering every path, and keeping requirements, markers and code in sync. Loaded by Agency Review as a guideline source.
---

# SRS requirements guidelines

The rules are in `reference/srs_guidelines.md`, for the requirements docs (`devdoc/<module>_requirements.md`), and
`reference/srs_traceability.md`, for the code those docs specify. The writing conventions for the same docs are in
the srs-conventions skill, which the strict rules review checks; don't report them here.

## Requirements docs

A doc has a `#` title, a summary (C and C# docs may add design notes, state machines or diagrams; Rust docs keep
those in the module's rustdoc), an `## Exposed API` code block, then one `###` section per function: a signature
block, a short synopsis, and the requirements. Each requirement is one line,
`**SRS_<MODULE>_<DEV>_<NNN>: [** <text> **]**`. The code carries `Codes_SRS_...` markers on the lines that implement
a requirement, and each unit test carries the `Tests_SRS_...` tags of the requirements it verifies, with the
requirement's text. Unit tests mock the functions a module calls in other modules, so a requirement is testable
when it names a call to expect, a value to return from a mock, or an outcome to assert.

C docs specify C functions; failures return an error value or terminate the process, and one "If there are any
failures" requirement covers the failures of the calls a function makes. C# docs follow the C wording. Rust docs
specify Rust items. A rule whose title starts with "C:" or "Rust:" applies only to those docs. A repository may
describe its spec conventions in more detail in its own docs, such as a `dev_spec_guide.md` or its
`.github/copilot-instructions.md`; read them when present. Where they disagree with these rules, follow these rules.

## Reviewing

Check the text and code the pull request adds or changes, and read the code a requirement specifies (and the
requirement a changed function implements) to judge it. Don't report text the pull request doesn't touch, except
text that the change makes wrong (SRS-MATCHES-CODE).

Each rule ends with a "Why:" line; a violation has that consequence for whoever implements, tests or reads the
requirement next. Rate a violation of a `Correctness` or `Testability` rule `suggestion`, and of a `Readability` or
`Maintainability` rule `info`, unless the rule gives another rating. Use `blocking` only when a requirement
contradicts the code it specifies.

---
name: srs-conventions
description: Writing conventions for SRS requirements docs (devdoc/*_requirements.md) in the Azure Messaging C, C# and Rust repositories - requirement shape and wording, what not to spec, document layout and SRS IDs. Checked by the strict rules review, which reports every violation.
---

# SRS requirements doc conventions

The conventions are in `reference/srs_conventions.md`. They apply to the requirements docs of the C, C# and Rust
modules (`devdoc/<module>_requirements.md`). The judgment rules for the same docs are in the srs-guidelines skill,
which Agency Review checks; don't report them here.

## Requirements docs

A doc has a `#` title, a summary (C and C# docs may add design notes, state machines or diagrams; Rust docs keep
those in the module's rustdoc), an `## Exposed API` code block, then one `###` section per function: a signature
block, a short synopsis, and the requirements. Each requirement is one line,
`**SRS_<MODULE>_<DEV>_<NNN>: [** <text> **]**`, where `<DEV>` is the author's developer number from
`deps/c-build-tools/dev/developer_numbers.md` (a repository's guide may define a provisional spelling, such as
`S_R_S_...`, for requirements whose code comes later). Nested requirements are `- ` list items under a lead
requirement. The code carries `Codes_SRS_...` markers and the tests `Tests_SRS_...` tags with the same text.

C docs specify C functions; failures return an error value ("`f` shall fail and return `NULL`") or terminate the
process. C# docs follow the C wording. Rust docs specify Rust items; failures return `Err` with a named variant. A
convention whose title starts with "C:", "C and C#:" or "Rust:" applies only to those docs. A repository may describe
its spec conventions in more detail in its own docs, such as a `dev_spec_guide.md` or its
`.github/copilot-instructions.md`; read them when present. Where they disagree with these conventions, follow these
conventions.

Repo validation and the traceability tools already check the requirement syntax, ID uniqueness, the filename, and
that marker text matches the requirement; don't report those.

## Reviewing

Report violations only in the text the pull request adds or changes; in a new doc, that's all of it. When one
requirement breaks several conventions, report it once, under the convention whose fix resolves the most. When a
section breaks one convention many times, report one finding on the first occurrence and list the others.

Rate a violation of a `Structure` convention `suggestion`: the requirement can't be mapped to one test and one place
in the code, or the doc misstates the API. Rate a violation of a `Readability` convention `info`: only the wording or
formatting is off.

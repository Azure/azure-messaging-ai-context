---
name: srs-traceability
description: Judgment rules for the code of modules with SRS requirements docs in the Azure Messaging C, C# and Rust repositories - every behavior has a requirement, markers belong to their own function, requirements change with the code, and new modules get requirements docs. Loaded by Agency Review as a guideline source.
---

# SRS traceability guidelines

The rules are in `reference/srs_traceability.md`, for the code of modules that have requirements docs
(`devdoc/<module>_requirements.md`). The rules for the docs themselves are in the srs-guidelines and srs-conventions
skills, including the ones this file names, such as SRS-BOTH-SIDES; don't report them here.

## Requirements and markers

Each requirement is one line in the doc, `**SRS_<MODULE>_<DEV>_<NNN>: [** <text> **]**`. The code carries
`Codes_SRS_...` markers on the lines that implement a requirement, and each unit test carries the `Tests_SRS_...` tags
of the requirements it verifies, with the requirement's text. Unit tests mock the functions a module calls in other
modules, so a test verifies a requirement by expecting its calls, returning values from mocks, or asserting its
outcome. A repository may describe its spec conventions in more detail in its own docs, such as a `dev_spec_guide.md`
or its `.github/copilot-instructions.md`; read them when present. Where they disagree with these rules, follow these
rules.

## Reviewing

Check the code and tests the pull request adds or changes, and read the requirements they implement or verify. Each
rule ends with a "Why:" line; a violation has that consequence for whoever implements, tests or reads the code next.
Rate a violation of a `Correctness` rule `suggestion`, and of a `Maintainability` rule `info`, unless the rule gives
another rating. Use `blocking` only when code contradicts the requirement its marker names.

---
name: srs-traceability
description: Judgment rules for code with SRS markers - every behavior has a requirement, markers belong to their own function, requirements change with the code, and modules have requirements docs.
applyTo:
  - "**/*.c"
  - "**/*.h"
  - "**/*.cpp"
  - "**/*.rs"
  - "**/*.cs"
  - "!**/deps/**"
---

# SRS traceability guidelines

These rules apply to code in modules that have a requirements doc (`devdoc/<module>_requirements.md`) or carry SRS
markers (`Codes_SRS_` or `Tests_SRS_`), and to new modules next to such modules. They don't apply to tools, samples,
or generated or vendored code, or to new modules whose neighbors have no requirements docs.

Each rule starts with a line of three dashes and its ID. Keep every rule in that form: Agency Review reads any other
top-level bullet in this file as a rule of its own.

---
# SRS-CODE-HAS-SPEC
- Title: Every behavior in the code has a requirement
- Category: Correctness
- Risk: Medium
- State: Enabled

  Each branch, early return, error arm, dispose or cancellation path, and timer or callback handler the pull request
  adds or changes in a specified module has a requirement and a `Codes_SRS` marker; check the code, not only the tests.
  This includes disposed-flag and `NULL` guards, C# `Dispose(bool)` and `IDisposable.Dispose` wrappers and
  `GC.SuppressFinalize`, catch blocks that swallow or rethrow, and the branches of private helpers (specified under each
  caller). It excludes what the doc rules leave unspecified: the side of a guard that only skips (SRS-BOTH-SIDES),
  routine cleanup (SRS-ROUTINE-CLEANUP), and C and C# branches that only log (SRS-NO-LOGGING). A unit test carries the
  `Tests_SRS` tag of each requirement it is written to verify, by arranging the case and asserting its outcome or
  expected calls, and several tests may carry the same tag. Integration tests (C `*_int` tests, C# `*.Tests.Int`
  projects, and any file in a Rust crate's `tests/` folder) need no `Tests_SRS` tags. A test that expects a call with
  `IGNORED_ARG` in place of an argument its requirement names still verifies the call and keeps the tag; suggest
  checking the argument instead, rated `info` and in one finding per test file that lists the tests, and accept
  `IGNORED_ARG` where the test can't easily know the value, such as an allocation size or the address of a local; when a
  tagged test doesn't verify its requirement, ask for the assertion or a test that does, not for removing the tag if
  that leaves the requirement untested, and report all such tags of a test file in one finding; a test that only expects
  a call through a shared setup helper doesn't need the tag when another test carries it. For code with no marker, first
  look for a requirement that already states its behavior, as in a pull request that adds the doc before the code, and
  ask for the marker. Otherwise, code with no marker, and a test tagged only with loosely related IDs, mean a
  requirement is missing: ask for the requirement, or for removing the code if it isn't needed, not for tagging the test
  with the nearest existing ID. A private helper's behavior is specified under the public function that calls it, or in
  its own section when SRS-NO-HELPER-SECTIONS gives it one (a large shared helper, a callback or a test seam); don't ask
  for requirements of any other helper itself. Don't ask for requirements of placeholder code (`todo!()`, stubs) or of
  trivial trait impls with no behavior of their own, such as a `Clone` that clones its fields. For a defensive branch,
  or an arm for a value that may never occur, first decide whether anything can reach it; if nothing can, ask to remove
  the branch, not for a requirement
  (SRS-NO-UNREACHABLE). A requirement an earlier thread removed as unreachable or as routine cleanup isn't missing while
  the code still can't reach the branch or still only cleans up.

  Why: behavior with no requirement has no agreed outcome and no test that guards it.

---
# SRS-NO-BORROWED-TAGS
- Title: Never tag code with another function's requirement
- Category: Correctness
- Risk: Medium
- State: Enabled

  A `Codes_SRS` or `Tests_SRS` marker names a requirement of the function or test it is in, or, in a private helper, a
  requirement of the specified function that calls it. Code in a closure is part of the function whose requirements spec
  it (SRS-LEAD in the srs-conventions skill). A `Codes_SRS` marker sits at the code that does what the requirement says
  (the call, the branch or the return), not on nearby code. A test that calls a helper directly doesn't carry the
  caller's `Tests_SRS` tag. When several specified functions, states or callers share logic, each gets its own
  requirement, or the logic moves into its own specified module.

  Why: a borrowed tag claims behavior is specified and tested where it isn't.

---
# SRS-SPEC-CHANGES-WITH-CODE
- Title: Update the requirements in the change that changes the code
- Category: Correctness
- Risk: Medium
- State: Enabled

  When the pull request changes a specified function's behavior, arguments, constants or algorithm, or its public
  declarations, it updates the affected requirements, the Exposed API and the markers in the same change.

  Why: a requirement that no longer matches the code misleads the next reader and the next agent that writes code
  from it.

---
# SRS-MODULE-HAS-DOC
- Title: A new module gets a requirements doc
- Category: Maintainability
- Risk: Medium
- State: Enabled

  A new module with behavior of its own, however small (a thin wrapper, an error module), gets a
  `<module>_requirements.md` that covers its whole API, in the same change as its code and tests. A module with no
  behavior of its own, such as one that only holds constants (SRS-NO-BEHAVIORLESS-ITEMS), needs none, and test-only
  support code, such as test helpers and test crates, may have a doc but doesn't need one.

  Why: code written without requirements gets markers and tests later, if ever, and its behavior is defined by
  whatever the code does.

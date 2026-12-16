---
name: implement-requirements
description: Write or change the code of a C, C# or Rust module that has an SRS requirements doc (devdoc/*_requirements.md), with Codes_SRS markers, so that it passes the strict rules review and Agency Review without comments. Use when implementing a module or function from its requirements, changing a specified function's behavior, or adding a new module (which needs a requirements doc first).
---

# Implement requirements

Code in a module with a requirements doc is reviewed for traceability as well as for bugs. Read these before you
write:

- [srs_traceability.md](../srs-traceability/reference/srs_traceability.md):
  every behavior has a requirement and a marker, markers belong to their own function, and requirements change with
  the code.
- The module's requirements doc. Write or update it first with [write-requirements](../write-requirements/SKILL.md):
  a new module gets a doc in the same change (SRS-MODULE-HAS-DOC), and a change in behavior changes the doc, the
  Exposed API and the markers together (SRS-SPEC-CHANGES-WITH-CODE).
- The language guide:
  - C: `deps/azure-messaging-ai-context/.github/general_coding_instructions.md`, in particular function and variable
    naming, result variables, parameter validation, `goto` and if/else rules, mockable declarations, memory
    management, error handling and "Codes_SRS Comment Placement".
  - Rust: the repository's style and spec guides when present, such as `rust_lib/doc/code_style_guide.md` and the
    "SRS comments in Rust source" section of `rust_lib/doc/dev_spec_guide.md`.
- The code of a similar module in the same repository, to copy its structure.

## Write the code

1. Implement the requirements in doc order, one at a time. Each requirement gets a marker on the line before the code
   that does what it says: the call, the branch or the return, inside the branch it belongs to, never grouped at the
   top of a function or block.
   - C: `/*Codes_SRS_<ID>: [ <requirement text> ]*/`, with the doc's text without backticks or other Markdown
     formatting, such as bold.
   - Rust: `// Codes_SRS_<ID>: [ <requirement text> ]`, with the doc's text copied exactly, Markdown formatting
     included.
   - A catch-all failure requirement gets a marker on every failure path it covers.
2. Every branch, early return, error arm, guard and callback the code has needs a requirement (SRS-CODE-HAS-SPEC).
   The rare exception is a defensive check that no test can reach, such as an overflow check on a value the API
   can't produce (SRS-NO-UNREACHABLE). When the code needs behavior the doc doesn't specify, add the requirement to the
   doc; don't tag the code with the nearest existing ID (SRS-NO-BORROWED-TAGS). Don't add code for cases the doc
   doesn't need, such as checking the result of a call that can't fail.
3. A private helper carries the markers of the specified functions that call it. When two of them call it, each
   function's requirements cover every branch of the helper, and the helper carries the markers of both. A large
   shared helper, a callback or a test seam that has its own section in the doc carries its own markers instead
   (SRS-NO-HELPER-SECTIONS).
4. Follow the doc exactly: call the functions it names, with the arguments it names, in its order. If the doc is
   wrong, fix the doc, then the code.
5. Review your own code the way a reviewer would:
   - every failure path releases what it acquired and leaves outputs as the doc says;
   - sizes, counts and time or rate arithmetic can't overflow, and rounding is right at the extreme values of each
     argument;
   - every pointer argument is checked where the doc says so;
   - shared state is protected where it can be reached from more than one thread;
   - errors are logged only for failures, not for results that are part of normal use, such as a full queue.
6. C: give each enum that the header declares with `MU_DEFINE_ENUM` its `MU_DEFINE_ENUM_STRINGS` in the source file,
   as the other modules do.
7. Build, and follow the repository's validation rules (for example the Rust pre-commit steps in its instructions, or
   repo validation and traceability for C).

## Check before you finish

- Every requirement in the doc has at least one `Codes_SRS` marker, and every marker's text matches its requirement.
- No code path lacks a requirement, and no marker names another function's requirement.
- The Exposed API in the doc still matches the header or the `pub` items.

Then load the [write-unit-tests](../write-unit-tests/SKILL.md) skill before you write the tests.

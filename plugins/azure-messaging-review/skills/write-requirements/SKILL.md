---
name: write-requirements
description: Write or update an SRS requirements doc (devdoc/*_requirements.md) for a C, C# or Rust module so that it passes the strict rules review and Agency Review without comments. Use for a new module, new or changed functions, specs written before the code, and review comments on a requirements doc. Use it before creating or editing any *_requirements.md file.
---

# Write requirements

The reviews check requirements docs against two rule files. Read both in full before you write, every time. They are
the source of truth; this skill only orders the work and points at the rules reviews flag most.

- [srs_conventions.md](../srs-conventions/reference/srs_conventions.md):
  the shape, wording, layout and IDs of requirements. The strict rules review reports every violation.
- [srs_guidelines.md](../srs-guidelines/reference/srs_guidelines.md):
  what to spec: the calls, their arguments, the failures and every output. Both reviews apply it.

Also read the repository's own spec guide when it has one, such as `rust_lib/doc/dev_spec_guide.md` in Rust code or
the "Requirements Traceability System" section of
`deps/azure-messaging-ai-context/.github/general_coding_instructions.md` in C code, and a recent
requirements doc of a similar module in the same repository. Where a guide disagrees with the rule files, follow the
rule files.

## Before writing

- Know what the doc specifies: the header or `pub` items and the implementation, or the design when the code doesn't
  exist yet. Every requirement must match what the code does, or will do (SRS-MATCHES-CODE).
- Use the developer number of the person you work for, from `deps/c-build-tools/dev/developer_numbers.md`
  (SRS-AUTHOR-ID), and don't copy a number from neighboring requirements. If you don't know the number, ask. Use `88`
  only when no person drives the work, such as an agent working on its own in a pipeline.
- Keep existing IDs. Number new requirements after the highest ID with your developer number in the doc, counting
  IDs you remove (SRS-ID-STABILITY).

## Write the doc

1. A `#` title that names the module and says "requirements", then a summary of what the module does, not who uses it
   or for what (SRS-THIS-MODULE-ONLY), in short sentences with one idea each (SRS-PLAIN-PROSE). C and C# docs may add
   design notes there; Rust docs keep to one to three sentences (SRS-DOC-TITLE).
2. `## Exposed API`: one code block with every declaration the module exposes, as the header (C) or the source (Rust,
   C#) declares it. Functions are signatures without bodies, and Rust items keep their `#[derive(...)]` and
   unconditional `#[automock]` attributes (SRS-EXPOSED-API).
3. One `###` section per item with behavior, in Exposed API order. Each has the signature in a code block, a synopsis
   of one sentence that says what the item does, not how, then the requirements (SRS-SECTIONS, SRS-SECTION-LAYOUT,
   SRS-BRIEF-PROSE). Private helpers get no section and no requirements; spec what they do in each function that calls
   them, including every branch. SRS-NO-HELPER-SECTIONS has four exceptions, each with its own section after the
   exposed items or right after the function that uses it: a helper that several functions share and that would take
   more than about five requirements under each of them, where each caller says where it runs it; a C static callback
   passed to another module, in an `internal_*` section; a Rust callback that the code registers with another module or
   the standard library (such as a panic hook passed to `std::panic::set_hook`): the named function that does its work,
   in a section named after it, which the registering requirement names; and a test seam, a private function that unit
   tests call directly because the public function that runs it can't be tested through mocks.
4. Write each function's requirements in execution order (SRS-EXECUTION-ORDER):
   - one requirement per argument check, condition first: "If `x` is `NULL` then `f` shall fail and return `NULL`."
     (SRS-ARGUMENTS, SRS-CONDITION-FIRST). A pointer or `Option` argument that may be `NULL` or `None` gets a
     requirement for that case too, whether `f` rejects it or accepts it (SRS-EDGE-INPUTS);
   - every call, by its exact name, with every argument and where each comes from: "`f` shall call `g` with `x` and
     the result of `h`." (SRS-NAME-THE-CALL, SRS-CALL-ARGUMENTS). A call whose result is an argument of another call
     gets its own requirement first (SRS-NESTED-CALL). Every value a requirement uses is produced by an earlier
     requirement, or by another function's requirement, such as a field that `new` sets (SRS-PRODUCING-STEPS);
   - what `f` does when a call fails (SRS-CALLEE-FAILURE). C: one catch-all, "If there are any failures then `f` shall
     fail and return ...", as the last requirement, after the success requirement (SRS-CATCH-ALL). Rust: which `Err`
     variant `f` returns (SRS-RUST-ERRORS);
   - the success outcome and every output: "`f` shall succeed and return ..." in C and C# (SRS-SUCCEED-AND-RETURN,
     SRS-EVERY-OUTPUT). Stores come before it, in their own requirements, not folded into the return
     (SRS-ONE-ACTION).
5. Each requirement is one line, `**SRS_<MODULE>_<DEV>_<NNN>: [** ... **]**`, with one action and one outcome and a
   blank line after it (SRS-ONE-LINE, SRS-ONE-ACTION, SRS-ONE-OUTCOME). A condition shared by two or more requirements
   is a lead, "If <condition> then:", with nested `- ` requirements (SRS-LEAD). A loop is a lead with one requirement
   per step (SRS-LOOP).
6. Write values in words, not code: "the value pointed to by `count`", not `*count`; "the sum of `a` and `b`", not
   `a + b` (SRS-PROSE-NOT-CODE). Word the same kind of outcome the same way in every function (SRS-ONE-TERM).
7. Spec what happens, never what doesn't (SRS-NO-NEGATIVE). No logging requirements in C and C# docs
   (SRS-NO-LOGGING), no notes or rationale inside requirement text (SRS-NOTES), and no references to other
   requirements beyond what the rule allows (SRS-SELF-CONTAINED).
8. Spec only what a test can observe through the API: the calls, the results and the state that later requirements
   use. The initial state that later requirements read, such as an empty list, a count of `0` or a start time, is
   such state: spec it where it's set (SRS-PRODUCING-STEPS). Leave out bookkeeping nothing depends on, such as a
   local or a field no requirement reads, or how a value is computed when a phrase can name it where it's used
   (SRS-NO-INTERNAL-STATE, SRS-OBSERVABLE). The order of a private collection is observable when a requirement walks it
   with a call per entry, such as `free`, because tests expect those calls in order: then say where new entries go and
   the order of that walk, and leave the order out of other walks. Leave out what the signature or conventions
   already say, and purpose clauses such as "to allocate the queue" after a call (SRS-NO-IMPLIED, SRS-NO-FILLER).

## Check before you finish

Go through both rule files rule by rule, check the doc against each rule, and fix what you find. Check these rules
twice:

| Rule                   | Check                                                                               |
|------------------------|-------------------------------------------------------------------------------------|
| SRS-NESTED-CALL        | A call whose result feeds another call gets its own requirement first               |
| SRS-NAME-THE-CALL      | Name the call instead of describing its effect                                      |
| SRS-BRIEF-PROSE        | Keep synopses brief, and design prose before the Exposed API                        |
| SRS-NO-NEGATIVE        | Spec what happens, not what doesn't                                                 |
| SRS-BACKTICKS          | Backtick identifiers and literals, but not section headings                         |
| SRS-NO-HELPER-SECTIONS | No helper sections, except a long shared helper, a callback or a test seam          |
| SRS-CALL-ARGUMENTS     | Give every argument and where each value comes from                                 |
| SRS-EXACT-NAMES        | Use the code's exact names                                                          |
| SRS-ONE-ACTION         | One action per requirement; stores and the return are separate                      |
| SRS-SECTIONS           | One section per item, in Exposed API order                                          |
| SRS-UNIT-TESTABLE      | Make requirements unit-testable                                                     |
| SRS-EVERY-OUTPUT       | State every output on every path                                                    |
| SRS-VOCABULARY         | Use the standard spec phrasing                                                      |
| SRS-LEAD               | Write a shared condition once, as a lead with nested requirements                   |
| SRS-PLAIN-PROSE        | One idea per sentence; short lists that name each item once                         |
| SRS-LOOP               | Write a loop as a lead with one requirement per step                                |
| SRS-PROSE-NOT-CODE     | Values in words: no `*x`, `&x`, `a + b` or casts                                    |
| SRS-NO-INTERNAL-STATE  | No bookkeeping that nothing depends on and no test can observe                      |
| SRS-OBSERVABLE         | Spec outcomes a test can tell apart, not the mechanism                              |
| SRS-PRODUCING-STEPS    | Every value a requirement uses was produced by an earlier requirement               |

Start a sub-agent, give it the doc, the code it specifies and the two rule files, and have it list every violation
with its rule ID. Fix them. Without sub-agents, make that pass yourself.

Then load the [implement-requirements](../implement-requirements/SKILL.md) skill before you write or change the code,
and the [write-unit-tests](../write-unit-tests/SKILL.md) skill before you write the tests.

---
name: srs-conventions
description: Conventions for SRS requirements docs - the shape and wording of requirements, what not to spec, document layout and SRS IDs.
applyTo:
  - "**/devdoc/*_requirements.md"
  - "**/devdoc/**/*_requirements.md"
---

# SRS requirements doc conventions

These conventions decide how a requirements doc and its requirements are written. A requirement is one line
`**SRS_<MODULE>_<DEV>_<NNN>: [** <text> **]**`, and `f` below is the function whose section the requirement is in.
The judgment rules in [srs_guidelines.md](../../srs-guidelines/reference/srs_guidelines.md) decide whether the
requirements are right and complete.

Each convention starts with a line of three dashes and its ID. Keep every convention in that form: Agency Review reads
any other top-level bullet in this file as a rule of its own.

---
# SRS-SUBJECT
- Title: Make the function the subject of every "shall"
- Category: Structure
- Risk: Medium
- State: Enabled

  Every requirement, including each nested one, reads "`f` shall <action>". The subject is never the object `f`
  produces, a value, the module, another function, "it", or missing (a bullet that starts with a verb). C# docs may
  write "the constructor shall", and "`Type` shall" for a class-level requirement. Requirements nested under a call
  that passes a closure have "the closure", or "the `x` closure" named by its parameter, as their subject (SRS-LEAD).
  Use "shall" only, not "will", "must" or "should". A lead holds only a condition or loop header and has no subject;
  its nested requirements do. Leads are "If <condition>, then:", "If the state is `X`:", "For each <item>:",
  "While <condition>:" and "Until <condition>:".

  Why: the subject names the function a test calls and the code that carries the `Codes_SRS` marker; any other
  subject leaves both to guesswork.

---
# SRS-CONDITION-FIRST
- Title: Put the condition first
- Category: Structure
- Risk: Medium
- State: Enabled

  Write a conditional requirement as "If <condition> then `f` shall ..."; a comma in place of "then" is fine too, but
  not both ("If `x` is `NULL`, then"). Don't start it with "When", "For", "On", "After", "Before" or "Once", and don't
  put the condition after the action ("`f` shall X if Y", "`f` shall return `Y` while X is in flight", "`f` shall return
  `Y` for X"). Loop leads ("For each <item>:", "While <condition>:", "Until <condition>:") follow SRS-LOOP instead.

  Why: a condition-first requirement maps to one test's arrange step and one branch in the code; a trailing or
  event-style condition hides which branch it covers.

---
# SRS-LEAD
- Title: Write a shared condition once, as a lead with nested requirements
- Category: Structure
- Risk: Medium
- State: Enabled

  When a condition leads to two or more actions, or two or more requirements share a condition or the start of a
  compound condition, write the condition once as its own requirement, "If <condition>, then:", and nest one requirement
  per action or sub-case under it as `- ` list items. A lead holds only its condition and ends with a colon, never with
  "`f` shall:" or "`f` shall do the following:". Nested requirements don't repeat the lead's condition. A lead's
  condition is a branch in the code; don't add a lead over requirements the code runs unconditionally. A condition with
  one action stays one requirement: "If <condition> then `f` shall ...", except the lead under a state's `####` heading
  (SRS-SPEC-AREA). A call that passes a closure, such as a lambda or an inline delegate, is the one action that may end
  with a colon: "`f` shall call `g` with `x`, the following closure and `ct`:", followed by the requirements for the
  work the closure's own body does, with "the closure" as their subject ("The closure shall call `h` with ...", "If `h`
  fails then the closure shall ..."). A closure may also be named by the parameter it is passed as ("the `x` closure"),
  and is named that way when the call passes more than one closure or a closure's body passes another: "`f` shall call
  `g` with the following `x` closure and the following `y` closure:", then "The `x` closure shall ..." and "The `y`
  closure shall ...". The call is a step, not a lead, and follows the usual rules, such as a condition around it. A
  closure that only forwards to a named function, such as a hook that calls `on_panic`, follows SRS-NO-HELPER-SECTIONS
  instead.

  Why: a condition repeated in every requirement is hard to follow and drifts when one copy changes, and a lead with
  a single nested requirement adds an ID with nothing to test.

---
# SRS-LOOP
- Title: Write a loop as a lead with one requirement per step
- Category: Structure
- Risk: Medium
- State: Enabled

  Write a loop as a lead that is only its header ("For each <item>:", "While <condition>:", "Until <condition>:"),
  then one nested requirement per step of an iteration: the call with the loop variable, each update and each
  outcome. Don't fold a loop and its steps into one requirement ("shall repeatedly call `g` to drain ...", "shall
  collect the names by asking every member").

  Why: a folded loop can't be tagged where each step happens, and its steps can't be tested one at a time.

---
# SRS-ONE-ACTION
- Title: One action per requirement
- Category: Structure
- Risk: Medium
- State: Enabled

  Give each call, store, state change, release and return its own requirement, including repeated calls to the same
  function with different arguments; don't chain them as "`f` shall X, Y and Z". Three exceptions: a call shares a
  requirement with storing or returning what it produces ("`f` shall call `g` with `x` and return its result", "`f`
  shall call `x_inc_ref` with `a` and store `a` in the context"), several plain stores into one context may share one
  requirement ("`f` shall store `a`, `b` and `c` in the context"), and on a path that returns early after one action,
  the return may join that action ("`f` shall call `callback` with `context` and return `0`"). Never put
  two calls in one requirement, such as an `inc_ref` folded into the requirement for another call.

  Why: each requirement maps to one expected call in a test and one `Codes_SRS` marker in the code; a chained
  requirement can only be tagged where its first part happens.

---
# SRS-ONE-OUTCOME
- Title: One outcome per requirement
- Category: Structure
- Risk: Medium
- State: Enabled

  Don't choose between outcomes inside one requirement ("...; otherwise ...", "X if A and Y otherwise", "shall return
  whether ...", "with `sealed` set to `true` only when ...", or a trailing "when ..." or "starting at `x` when ..."
  clause that changes the behavior for some inputs). Write one condition-first requirement per outcome. When one side
  does nothing, spec only the side that acts.

  Why: each outcome needs its own test and its own branch marker; an "otherwise" inside a requirement hides the
  second one.

---
# SRS-SEPARATE-RESULT
- Title: Spec a call and the handling of its result separately
- Category: Structure
- Risk: Medium
- State: Enabled

  Write "`f` shall call `g` ..." as one requirement and each outcome as its own requirement right after it ("If `g`
  fails then `f` shall ...", "If `g` returns `X` then ..."). Returning or storing the result unchanged stays in the
  call's requirement (SRS-ONE-ACTION). Don't attach the handling to the call (", and if it fails ...", ", returning `X`
  if that fails", ", wrapping any error"), and don't branch on the result of a call that no requirement makes ("If
  `cache_get` returns `NULL`" with no requirement that calls `cache_get`). A branch on a call no unit test can expect,
  such as a lookup in a standard library map, is written as the condition alone (SRS-NAME-THE-CALL in the srs-guidelines
  skill). When a failure of `g` ends `f` (the catch-all or its own failure requirement), don't put the steps after the
  call under a lead on its success ("If `g` succeeds, then:"): the requirements after the call already run only when it
  succeeds. In C, an attached failure clause that the catch-all covers may be deleted instead of split out
  (SRS-CATCH-ALL).

  Why: the call and each of its outcomes are separate expectations in tests and separate branches in the code.

---
# SRS-NESTED-CALL
- Title: A call whose result feeds another call gets its own requirement first
- Category: Structure
- Risk: Medium
- State: Enabled

  Don't hide a call inside another requirement's arguments ("with the result of `g`" when no earlier requirement
  calls `g`, "obtain X by calling `g` and pass it to `h`"). Write the inner call as its own requirement first, then
  the outer call, naming the inner call's result as an argument ("`f` shall call `h` with the result of `g`").

  Why: a hidden call is an expected call in every test, but no requirement says so and no marker shows where it
  happens.

---
# SRS-PER-VALUE
- Title: One requirement per mapped value
- Category: Structure
- Risk: Medium
- State: Enabled

  When `f` maps values, returned variants or errors to outcomes, or branches on them, write one requirement per value
  ("If `g` returns `A` then `f` shall ..."), then one for any other values, if any remain ("If `g` returns any other
  value then ..."). Values with exactly the same outcome may share a requirement ("If `g` returns `A` or `B` then ...").
  Don't put a whole mapping in one requirement ("shall map `A` to `B` and `C` to `D`", "shall classify `A` as `Io` and
  others as `Other`"), and don't write "neither `A` nor `B`" conditions. A complete mapping that generated code or one
  table makes one-to-one by name, with no fallback, payload change or side effect for any value, such as each variant
  to the variant of the same name in another enum, may be one requirement that states the rule ("`f` shall return the
  `Error` variant with the same name as `e`"); its test is data-driven and checks every source value against an
  expected result it doesn't take from that table. SRS-CONVERSIONS allows the same.

  Why: each value is its own test case and its own match arm or branch; a mapping in one requirement hides which
  values are covered.

---
# SRS-NO-SEQUENCING
- Title: No "after", "before" or "shall then" clauses
- Category: Readability
- Risk: Low
- State: Enabled

  Requirements run in the order they are listed, so don't add sequencing clauses ("After X, ...", "Before starting X,
  ...", "... after `g` completes", "Once it holds the lock, ...") or "shall then <verb>"; put the requirement at its
  place in the list instead. "If <condition>, then:" leads are fine, and so is a condition that marks which failures an
  unwind covers ("If there are any failures after `g`, then:").

  Why: a sequencing clause restates the order the list already gives, and it goes wrong when the requirement moves.

---
# SRS-NO-SELF-CONDITION
- Title: Don't condition a requirement on the function's own outcome
- Category: Structure
- Risk: Medium
- State: Enabled

  Condition requirements on inputs, state or what a callee returns, never on the outcome of `f` itself ("If `f`
  succeeds, it shall ...", "If `f` returns `X`, ...", "If `f` set a result, ..."). Write success-path actions without
  a condition, and don't spec result bookkeeping ("shall set the result to `X`", "shall not set a result"): state the
  outcome itself, such as "shall fail and return `X`" or the callback call with its arguments.

  Why: `f`'s own outcome is what the requirements define, so a condition on it is circular and maps to no branch.

---
# SRS-SUCCEED-AND-RETURN
- Title: C and C#: write the success outcome as "shall succeed and return"
- Category: Readability
- Risk: Low
- State: Enabled

  In C and C# docs, write the success outcome of a function that returns a value and has failure requirements or can
  throw as "`f` shall succeed and return <value>", matching "`f` shall fail and return <value>" for its failures. A
  function that can't fail, such as a property getter, may say "`f` shall return <value>", and a path that returns early
  after one action may end that action's requirement with "and return <value>" (SRS-ONE-ACTION). A function that returns
  nothing, and a constructor, spec their failures ("`f` shall throw `ArgumentNullException`", "`f` shall terminate the
  process") and leave their success implied.

  Why: the paired wording makes the success requirement easy to find and to tell from the failure requirements.

---
# SRS-CATCH-ALL
- Title: C: one catch-all failure requirement, after the success requirement
- Category: Structure
- Risk: Medium
- State: Enabled

  In C docs, for a function that returns a value, cover failures of the calls `f` makes with one requirement, "If there
  are any failures then `f` shall fail and return <value>.", as the last requirement of the section, after "`f` shall
  succeed and return <value>". Don't add an "If `g` fails then `f` shall fail and return <value>" requirement for each
  call; the failure paths carry the catch-all ID. The catch-all covers only failures that no other requirement handles;
  a failure `f` recovers from isn't one. When failing has more than one outcome, such as an output left unchanged and
  the return, the catch-all is a lead, "If there are any failures then:", with one nested requirement per outcome. Keep
  separate requirements for argument checks and for a failure with a different outcome or an extra action. A lead that
  lists the unwind for failures after a given step ("If there are any failures after `g`, then:") isn't a second
  catch-all; it goes just before the catch-all. A state-machine gate that refuses ("If `sm_exec_begin` does not return
  `SM_EXEC_GRANTED` then `f` shall fail and return ...") may have its own requirement right after the call or be left to
  the catch-all; don't report either form.

  Why: the negative-tests loop covers every call failure with one test, so per-call failure requirements add IDs that
  test nothing new, and a catch-all placed before the steps it covers reads as a precondition.

---
# SRS-REVERSE-CLEANUP
- Title: Release in the order the code must, usually the reverse of creation
- Category: Structure
- Risk: Low
- State: Enabled

  List destroy, close and release requirements in the order the code runs them, which is usually the reverse of the
  create, open and acquire requirements they undo. Report a different order only when nothing in the code requires it; a
  queue closed before the worker that drains it is joined, for example, is required.

  Why: releasing in an order the code doesn't need reads as a bug, or hides one, such as a member released after the
  object that owns it.

---
# SRS-LOCKS
- Title: Spec locks as acquire and release steps
- Category: Structure
- Risk: Medium
- State: Enabled

  Spec the locks `f` acquires as steps at each site: "`f` shall acquire <lock>", the requirements that run under it,
  then "`f` shall release <lock>". Don't write "shall be thread-safe", "shall serialize access" or "while holding the
  lock", and don't mention a lock `f` acquires only in prose. Locks a caller must hold or must not hold belong to the
  concurrency contract (SRS-CONCURRENCY-CONTRACT in the srs-guidelines skill).

  Why: a test can expect a lock call, but not a property; and without the steps, which work runs under the lock is
  undefined.

---
# SRS-ARGUMENTS
- Title: One requirement per argument check
- Category: Structure
- Risk: Medium
- State: Enabled

  Write one requirement per argument check at the entry point ("If `a` is `NULL` then `f` shall fail and return ...",
  "If `size` is `0` then ..."). This covers the checks `f`'s own code makes on its arguments, not the fields a parser
  reads from its input, whose errors follow SRS-CASES. Don't combine checks of different arguments or fields with "or"
  or commas, even when they share an outcome ("If `a` is `NULL` or `b` is `NULL`" is two requirements). Checks that
  together say one item is absent or empty, with exactly the same outcome, may share a requirement: "If `key` is `NULL`
  or empty then ...", "If the `items` field of `payloads` is `NULL` or its `item_count` is `0` then ...". In C, when the
  result enum has an invalid-argument value (such as `*_INVALID_ARG` or `*_INVALID_ARGS`), argument checks return it.

  Why: each argument check is its own test; checks of different arguments combined can't be tested or tagged one at a
  time, while an "absent or empty" requirement gets a test for each form, sharing its tag.

---
# SRS-EVERY-PARAMETER
- Title: Say what happens to every parameter
- Category: Structure
- Risk: Low
- State: Enabled

  Every parameter that `f` uses appears in a requirement that says what `f` does with it: passes it to a call, stores it
  or returns it. A parameter that any requirement names, such as an argument of a call, is covered; don't ask for a
  requirement that only restates it. Checking a parameter is enough when that's all `f` does with it. A parameter `f`
  doesn't use needs no requirement, and neither does one that `f` has only because a trait, interface or callback type
  requires it and that only carries that type's own mechanism, such as the `serializer` of a serde `serialize`. A
  constructor's requirements name every argument it stores and every member it creates; plain stores of several
  arguments may share one requirement (SRS-ONE-ACTION).

  Why: a parameter that no requirement uses has untested behavior, and tests can't tell which argument a call must
  receive.

---
# SRS-METRICS
- Title: Spec every metric
- Category: Structure
- Risk: Low
- State: Enabled

  Spec each metric `f` emits as its own requirement, "`f` shall emit <metric> with <value> and <dimensions>", on every
  path that emits it.

  Why: an unspecified metric has no test, so dashboards and alerts break silently when the code changes.

---
# SRS-CONVERSIONS
- Title: Rust: spec conversions and meaningful trait impls
- Category: Structure
- Risk: Low
- State: Enabled

  In Rust docs, spec every `From`, `Into` and `TryFrom` impl that is used, and every result-mapping function, with one
  requirement per variant mapping (or one for a mapping by name, as SRS-PER-VALUE allows), and spec a hand-written
  `Debug` or `Display` whose output callers rely on.

  Why: conversions decide which error callers see, and an unspecified mapping changes without a failing test.

---
# SRS-PAIRED-CALLS
- Title: Spec both halves of a paired call
- Category: Structure
- Risk: Medium
- State: Enabled

  When `f` calls a begin, acquire, create or open function, also spec the matching end, release, destroy or close
  call `f` makes on the success path. Don't report a missing end call on a failure path: whether a failure-path
  unwind needs its own requirement is a judgment (SRS-ROUTINE-CLEANUP in the srs-guidelines skill).

  Why: a missing end call is a leak or a stuck state machine that no test checks for.

---
# SRS-NO-HELPER-SECTIONS
- Title: No sections or requirements for private helpers
- Category: Structure
- Risk: Medium
- State: Enabled

  Apart from the large shared helpers, callbacks and test seams below, don't give private, static or internal helpers
  their own section or IDs, and don't write "`f` shall call <helper>". Spec what the helper does (its calls to other
  modules and its outcomes) under each function that uses it, repeating the requirements, or move a large helper into
  its own module with its own doc and mock it. A large private helper that several functions share, one that would take
  more than about five requirements under each caller, may instead have its own section, placed as SRS-SECTIONS says,
  written once; each caller then says where it runs it ("`f` shall call `<helper>`"), and the tests of each caller that
  reach the helper carry its tags. In Rust, a trait impl on a private type is a helper even when it is handed to another
  module (such as a task provider): spec its effects under the public function that schedules it. C static callbacks
  passed to other modules keep their own `internal_*` sections. A Rust callback that the code registers with another
  module or with the standard library, such as a panic hook passed to `std::panic::set_hook`, is spec'd the same way:
  the named function that does its work, such as `on_panic`, has its own section, and the requirement that registers the
  callback names it ("`f` shall call `std::panic::set_hook` with a hook that calls `on_panic` with ..."). A private
  function that unit tests call directly because the public function that runs it can't be tested through mocks (a test
  seam, such as a function that takes a dependency the public one creates) also has its own section and IDs: its tests
  carry its tags, and the public function says where it runs it ("`f` shall call `<seam>` with ..."). A test that runs
  the public function with its real dependency, a unit test that uses it or an integration test, verifies that
  requirement and carries its tag; the seam's own tests cover what the real dependency can't produce, such as its
  failures.

  Why: a test can't expect a call to a private helper, so a requirement written in terms of one can't be tested, and
  what the helper does goes unspecified for each caller.

---
# SRS-NO-NEGATIVE
- Title: Spec what happens, not what doesn't
- Category: Structure
- Risk: Low
- State: Enabled

  Don't write requirements or clauses for actions `f` doesn't take ("shall not call `g`", "shall skip", "without
  allocating", "and shall not update the cache"), and don't list in prose what the module doesn't do. On a path where
  nothing happens, spec what `f` does instead, such as its return, or nothing. A guarantee a caller relies on, such as
  an output left unchanged on a failure path or input `f` tolerates, isn't a non-action: state it as an outcome ("`dst`
  is unchanged", "`f` shall succeed when the input has other properties"). Describing the form of an output negatively
  ("without trailing whitespace") isn't a non-action either; suggesting the positive form ("trimmed of whitespace") is a
  wording preference, rated `info`. Nor is saying what a term or metric covers, including what it leaves out ("counts
  the reads that hit the cache; misses aren't counted"), or that a loop goes on with the next item after a failure.

  Why: absence is already implied by the requirements that list what each path does, and a list of non-actions is
  never complete.

---
# SRS-NO-LOGGING
- Title: C and C#: don't spec logging
- Category: Structure
- Risk: Low
- State: Enabled

  In C and C# docs, don't write requirements or clauses that say `f` logs ("shall log ...", "shall log an error and
  return"), and don't quote log text. Spec the observable outcome only; if a branch only logs, spec its outcome or
  nothing. Rust docs may spec logging that tests check.

  Why: C and C# tests don't assert log output, so a logging requirement can't be tested, and log text changes freely.

---
# SRS-NO-BEHAVIORLESS-ITEMS
- Title: No requirements for items without behavior
- Category: Structure
- Risk: Low
- State: Enabled

  Don't write requirements, sections or docs for items with no behavior of their own: trait declarations (spec the
  implementation), header-only enums and constants, P/Invoke or attribute metadata, generated getters, derives whose
  behavior no caller relies on, and vendored third-party code. A derive that callers rely on, such as a `PartialOrd`
  or `Ord` that orders values, gets a requirement for that behavior. In C#, a requirement that a class implements an
  interface it is used through (such as a COM interface) is fine, one per interface.

  Why: these requirements have nothing to test, so they become markers on declarations or tests that check the
  compiler.

---
# SRS-NO-MAY-BE-NULL
- Title: No "may be NULL" requirements
- Category: Structure
- Risk: Low
- State: Enabled

  Don't write a requirement that only says an argument "may be", "can be" or "is allowed to be" `NULL`. Spec what `f`
  does when it is `NULL`, or nothing.

  Why: a "may be NULL" requirement states no behavior, so it has no test and no code to tag.

---
# SRS-EXACT-NAMES
- Title: Use the code's exact names
- Category: Structure
- Risk: Medium
- State: Enabled

  Refer to every parameter, type, function, constant, metric, enum value, error and state of the code by its exact name,
  in backticks: parameter names from the signature (not internal fields or local casts), and, in a condition that tells
  a callee's outcomes apart, the exact variant or value ("If `g` returns `ReadError::NotFound`", not "If the block is
  not found", "If `g` reports X" or "If `g` returns an invalid-offset error"). When every failure of `g` is handled the
  same way, "If `g` fails" is fine. Don't invent identifiers or write "any resources it holds". A module's private
  context may be called "the context", and state kept in it may be described in words ("an indication in the context
  that a retry was attempted"). A private type or constant that isn't in the Exposed API is the exception: name the type
  by its role and write the constant as SRS-OBSERVABLE says.

  Why: a paraphrase leaves the test author to guess which value to return from a mock or assert, and goes stale
  silently when the code renames the item.

---
# SRS-BACKTICKS
- Title: Backtick identifiers and literals
- Category: Readability
- Risk: Low
- State: Enabled

  Put every identifier and literal (`true`, `false`, `NULL`, numbers) in backticks, and string literals in double
  quotes inside backticks (`"local"`). An exponent such as 2^64 stays outside backticks, since `^` in code is XOR
  (SRS-PROSE-NOT-CODE). Section headings are the exception: they hold the item's name as plain text (SRS-SECTIONS).

  Why: without backticks, readers can't tell identifiers and literals from prose, or a string value from a name.

---
# SRS-VOCABULARY
- Title: Use the standard spec phrasing
- Category: Readability
- Risk: Low
- State: Enabled

  Use the phrasing other specs use: "shall store" (not "remember" or "hold"); "return `E` with `a` and `b`" (not
  "carrying"); "If `g` fails" (not "If `g` returns a non-OK result"); and name dependencies by their role (not
  "injected").

  Why: the same behavior worded differently in two docs reads as a different behavior.

---
# SRS-RUST-NAMES
- Title: Rust: name trait methods plainly
- Category: Readability
- Risk: Low
- State: Enabled

  In Rust docs, name a trait method or conversion by its plain name with its type in prose ("`to_operation_result`
  for `AllocateBlockLogicalError`"), not with the fully qualified `<T as Trait>::method` syntax.

  Why: the qualified syntax is hard to read and to search for, and the plain name says the same.

---
# SRS-ASCII
- Title: ASCII-only text
- Category: Readability
- Risk: Low
- State: Enabled

  Write requirements docs in ASCII. Use words instead of arrows, em-dashes, curly quotes and other symbols ("`A` maps
  to `B`").

  Why: non-ASCII characters show as "?" or garbled text in many diff tools and terminals, and they break the exact
  text match between requirements and their markers.

---
# SRS-DOC-TITLE
- Title: Title, then the module's summary, before the Exposed API
- Category: Readability
- Risk: Low
- State: Enabled

  Start the doc with one `#` title that names the module and says "requirements" (no `===` underline), then a
  summary of what the module does, before "## Exposed API". In C and C# docs, the part between the title and the
  Exposed API is free-form: it may also hold design notes, state machines, diagrams and usage notes of any length. In
  Rust docs, keep it to a summary of one to three sentences; design notes go in the module's rustdoc. Report only a
  missing title or summary, a Rust summary that holds design notes, or prose placed after the Exposed API
  (SRS-SPEC-AREA).

  Why: the title and summary tell readers which module the doc specifies and what it is for before they read the API.

---
# SRS-MODULE-DOC
- Title: One doc per module, named after the module
- Category: Structure
- Risk: Medium
- State: Enabled

  Each module has its own `<module>_requirements.md` at the devdoc path that mirrors its source path, and uses the
  same module name in the filename, the title, the SRS ID prefix and the code (in Rust, the leaf module's name,
  without the parent's prefix unless it's needed). Don't spec several modules in one doc, refer to a module by its
  source file name (`foo.c`), or spec a type outside the doc of the module that owns it; move requirements when the
  code moves.

  Why: readers and the traceability tools find a module's requirements by its name and path; a doc that covers
  several modules, or a type specified elsewhere, gets missed when that code changes.

---
# SRS-EXPOSED-API
- Title: The Exposed API matches the code exactly
- Category: Structure
- Risk: Medium
- State: Enabled

  "## Exposed API" is one code block that matches the header (C) or source (Rust, C#) exactly: every declaration the
  module exposes (in Rust, including `pub(crate)` items) with its full signature, parameter names, return type, enum
  values, fields, generic bounds and, in Rust, the attributes that add public items: `#[derive(...)]` and an
  unconditional `#[automock]`, which makes the mock type public. Functions and methods are signatures without bodies
  (`pub fn new() -> Self;`). Format it as the language's formatter would.
  Update it in the change that changes the code. No `use` lines (Rust) or `#include` lines (C), and no declarations the
  code doesn't have. In Rust, leave out `mod name;` lines, even `pub` or feature-gated ones: a submodule in its own
  file is specified in its own doc (SRS-MODULE-DOC). An inline `mod name { ... }` whose items this doc specifies stays
  in the block. In C there are no placeholders, except that a function-like macro whose replacement list is
  implementation logic may show its `#define` line with `...` in place of that logic. Every other `#define`, such as an
  enum's value list (`FOO_VALUES`), a constant or a flag, shows its full replacement list as the header has it.
  In Rust and C#, where there is no header, the block may elide what isn't API:
  `pub struct FooImpl { /* opaque */ }` for private fields, and a one-line `impl Trait for Type { /* ... */ }` marker
  for a trait impl. In Rust, a spec-first rewrite of a module may land the requirements before the code: when the pull
  request doesn't change the module's source and its new requirements have no `Codes_SRS_` markers yet, the block and
  the section signatures may show the planned API. Check them against the requirements and the design rather than the
  source; the pull request that implements them makes them match.

  Why: readers take the Exposed API as the module's contract; a stale or partial copy misstates it.

---
# SRS-SECTIONS
- Title: One section per item, in Exposed API order
- Category: Structure
- Risk: Medium
- State: Enabled

  Give each function, method and property with specified behavior its own `###` section, in Exposed API order, headed by
  its name (`### Type::method` in Rust, `### Type.Method` in C#) with no annotations such as "(crate-internal)". The
  behavior of a trait impl or derive that callers rely on goes in a section per method with behavior, headed by the impl
  and the method (`### Trait::method for Type`); `::method` may be left out when only one method of the impl has
  behavior. A C# class-level requirement, such as an interface the class implements, goes in a section headed by the
  class (`### Type`). Every section's item is in the Exposed API, except the private functions that
  SRS-NO-HELPER-SECTIONS gives a section (callbacks, large shared helpers and test seams), which go after the exposed
  functions or right after the function that registers or calls them. Every Exposed API item with specified behavior has
  a section, and an item that isn't implemented yet gets a placeholder section whose synopsis says so. An item whose
  requirements are written before its code is specified, not a placeholder: its synopsis says what it does, even while
  its body is a stub such as `todo!()`. Items with no behavior of their own (SRS-NO-BEHAVIORLESS-ITEMS) and Rust trait
  impls on private types (SRS-NO-HELPER-SECTIONS) get no section. Don't put several functions in one section or group
  requirements by concept.

  Why: readers find a function's behavior under its name; requirements grouped by concept or shared between functions
  can't be traced to the code that implements them.

---
# SRS-SECTION-LAYOUT
- Title: Signature, then a synopsis, then the requirements
- Category: Structure
- Risk: Low
- State: Enabled

  Each function section, including internal callbacks and trait methods, starts with a code block holding the function's
  exact signature, then a synopsis of what the function does, then its requirements. A trait method's signature may use
  lifetimes and generics that the trait or its impl declares, without the `impl` around it. Don't delete a synopsis when
  rewriting the requirements. (How long the synopsis may be is SRS-BRIEF-PROSE in the srs-guidelines skill; don't report
  its length here.)

  Why: the signature gives the names the requirements use, and the synopsis tells readers what the function is for
  before the details.

---
# SRS-PLACEMENT
- Title: Put each requirement where the behavior happens
- Category: Structure
- Risk: Medium
- State: Enabled

  Put each requirement in the section, and the state or branch, whose code performs it, and repeat it in each place the
  behavior happens. Don't put requirements in the summary, at the top of the file, in another function's section, in a
  section about a concept rather than a function, in a blanket requirement that applies to the requirements around it
  ("Each transition below that sets the state to `Done` ..."), or in a detached "When <event>, `f` shall ..."
  requirement.

  Why: a requirement away from its code path can't be tagged where the behavior happens, and readers miss it when
  they read the function.

---
# SRS-SPEC-AREA
- Title: Only headings, signatures, synopses and requirements below the Exposed API
- Category: Structure
- Risk: Low
- State: Enabled

  After the Exposed API block, the doc holds only function sections: headings, signature blocks, synopses, requirements
  and `Note:` lines, plus a heading such as "Static functions" over the sections of private functions
  (SRS-NO-HELPER-SECTIONS), and `####` headings over the states of a function that switches on its state. Don't add
  prose paragraphs, definitions or other sub-headings between requirements; put module-wide prose before the Exposed API
  (in Rust, in the rustdoc). A one-line link to another doc for reused types is fine.

  Why: prose between requirements hides normative statements among explanations and splits the requirements of one
  function.

---
# SRS-NOTES
- Title: Keep notes and rationale out of the requirement text
- Category: Readability
- Risk: Low
- State: Enabled

  A requirement ends at its call or outcome: no clause that says what the call achieves or why ("shall call
  `sm_close_begin` to wait for ...", "to stop the timer", "so that ...", "because ..."), and no parenthetical or dashed
  asides or restated invariants inside the `**SRS_...: [** ... **]**` text or after its closing `**]**`; check every
  "shall call `g` to ...". A clause that names what the call outputs ("to get its size", "and store the result in `x`")
  is fine, and so is naming a trivial library primitive in parentheses ("`f` shall compare `a` with `b` (using
  `memcmp`)"). Put a note about one function on a `Note:` line after its synopsis or requirement, and a module-wide
  invariant once before the Exposed API (in Rust docs, in the module's rustdoc).

  Why: explanation mixed into a requirement hides what a test must check, and readers take the explanation for
  required behavior.

---
# SRS-IDS
- Title: Every normative statement is a requirement with an ID
- Category: Structure
- Risk: Medium
- State: Enabled

  Every statement of required behavior, including "If ..., then:" and "For each ...:" leads, is a requirement with its
  own SRS ID. Don't leave "shall" statements or untagged leads in synopses and notes, or behavior that only they state;
  a synopsis still says what the function does. Write synopses in the present tense ("`f` creates ...", not "`f` shall
  create ..."). A pull request that adds requirements before their code may use the provisional ID spelling its
  repository's guide defines for that (such as `S_R_S_...`).

  Why: a statement without an ID has no marker and no test, so the traceability check can't see that it's missing.

---
# SRS-ONE-LINE
- Title: One line per requirement, with a blank line between requirements
- Category: Readability
- Risk: Low
- State: Enabled

  Write each requirement on one line, with no hard wraps inside its brackets, and separate requirements, including
  nested ones, with a blank line.

  Why: markdown merges requirements that aren't separated by a blank line into one paragraph, and the traceability
  tools compare a requirement's text line by line.

---
# SRS-SELF-CONTAINED
- Title: No cross-references between requirements
- Category: Structure
- Risk: Medium
- State: Enabled

  Each requirement states its behavior in full. Don't refer to other SRS IDs, sections or functions ("as in
  `42_042`", "the same way as `g` does", "(see Failing a sequence number)", "shall proceed as if `g` had returned
  ..."); repeat the requirements under new IDs, or name the call if the behavior is a call. In C, a destroy
  function's implicit close may be "`x_destroy` shall behave as if `x_close` was called".

  Why: a cross-reference can't be tested on its own and silently changes meaning when the referenced requirement
  changes.

---
# SRS-AUTHOR-ID
- Title: New requirements use the author's developer number
- Category: Structure
- Risk: Medium
- State: Enabled

  New requirements, and requirements whose behavior changes, use the developer number of the developer the change is for
  (usually the pull request's author), from `deps/c-build-tools/dev/developer_numbers.md`: not `66` or `88` (numbers
  bots have used), not a number that isn't in the list, and not another developer's number copied from neighboring
  requirements. Check this only when both the developer and their number are known, and skip requirements that the pull
  request moves unchanged from another doc. Report it once per doc, listing the requirements that use the wrong number.

  Why: the developer number tells readers who to ask about a requirement and keeps two authors' new IDs from
  colliding.

---
# SRS-ID-STABILITY
- Title: Keep IDs stable and number new ones per author
- Category: Structure
- Risk: Medium
- State: Enabled

  Keep the ID of a requirement whose behavior doesn't change, even when it is reworded or moved within its doc, and
  never renumber requirements to restore their order. A requirement that moves to another module's doc takes that
  module's prefix and a new number there. Give a requirement a new ID when its behavior changes: a different call,
  argument value, condition or outcome. Naming an argument the requirement didn't name before, such as after the callee
  gained a parameter, or dropping one the callee lost, is a rewording and keeps the ID, and so is a correction that
  makes the requirement say what code the pull request doesn't change already did. These rules are about IDs on the
  target branch: an ID the pull request adds may change freely until it merges. Number a new requirement one past the
  highest ID with the same developer number in the module, counting IDs the pull request removes, starting at `001`.

  Why: markers and tests in the code refer to the ID, so a renumbered requirement breaks or silently retargets them,
  and a reused ID makes old markers claim new behavior.

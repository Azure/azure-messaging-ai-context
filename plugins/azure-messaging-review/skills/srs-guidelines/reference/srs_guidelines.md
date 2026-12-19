---
name: srs-guidelines
description: Judgment rules for SRS requirements docs - whether requirements name the right calls and values, specify only observable behavior, cover every path and match the code.
applyTo:
  - "**/devdoc/*_requirements.md"
  - "**/devdoc/**/*_requirements.md"
---

# SRS requirements doc guidelines

These rules decide whether the requirements are right: whether they name the calls and values a test needs, specify
only behavior a test can observe, cover every path, and match the code. The conventions in
[srs_conventions.md](../../srs-conventions/reference/srs_conventions.md) decide how the doc and each requirement are
written. `f` below is the function whose section a requirement is in.

Each rule starts with a line of three dashes and its ID. Keep every rule in that form: Agency Review reads any other
top-level bullet in this file as a rule of its own.

---
# SRS-NAME-THE-CALL
- Title: Name the call instead of describing its effect
- Category: Testability
- Risk: Medium
- State: Enabled

  When `f` acts through another function, name the call and its arguments: "`f` shall call `g` with ...". Don't describe
  the effect (delegate, forward, own, set up, obtain, read, re-read, build, copy, wait, take a reference) when a
  specific call does it, such as `THANDLE_INITIALIZE(T)` or `sm_fault`; a THANDLE release names `THANDLE_ASSIGN(T)` with
  `NULL`. Ending the process is the exception: write "`f` shall terminate the process", not the macro that does it. Spec
  a constructor as the calls it makes, not as properties of the object it returns. For a trivial library primitive such
  as `memcmp` or `memcpy`, or a call no unit test can expect, such as a Rust standard library call (`Arc::new`,
  `Option::cloned`, an atomic's `load`), the effect with the function in parentheses is also fine: "`f` shall compare
  `a` with `b` (using `memcmp`)"; for a call no test can expect, so is the outcome alone (SRS-OBSERVABLE). Lock steps
  written as in SRS-LOCKS ("`f` shall acquire the lock in exclusive mode") are fine too. A call a unit test expects
  whose result decides a branch is named in its own requirement before the condition, not inside it ("`f` shall call
  `g`", then "If `g` returns `X`, ..."; SRS-SEPARATE-RESULT). A branch on a call no unit test can expect is written as
  the condition alone ("If the map holds `id`" for a lookup in a standard library map), because no test can see the
  call.

  Why: tests expect calls to mocked functions, so an effect verb leaves the test author to guess which call to expect,
  and two readers may expect different ones.

---
# SRS-CALL-ARGUMENTS
- Title: Give every argument and where each value comes from
- Category: Testability
- Risk: Medium
- State: Enabled

  When a requirement names a call or returns a value, give every argument a test must check and where each value comes
  from ("the `cancellationToken` passed to the constructor", "the context returned by `g`"), including timeouts, values
  obtained earlier such as config values, and correlation ids. The size of an allocation, the module's own single member
  handle (such as its state machine, tracker, lock, or the object it wraps), a name used only for logging or latency
  tracking (such as the name passed to `sm_create`), and the arguments of a call no unit test can expect
  (SRS-NAME-THE-CALL), such as an atomic's `Ordering`, may stay implicit. State the arguments in the requirement that
  makes the call, not in a separate "shall pass `x` to `g`" requirement. When `f` returns a callee's result, say so:
  "shall return the result of `g`".

  Why: a test checks every argument of an expected call, so an argument the requirement leaves out is untested or
  guessed.

---
# SRS-PROSE-NOT-CODE
- Title: Write values and conditions in prose, not code expressions
- Category: Readability
- Risk: Low
- State: Enabled

  Write values and conditions in words with backticked names: "the `a` field of `x`" (not `x->a` or `x.a`), "the address
  of `x`" (not `&x`), "the `len` of `buffers` is greater than or equal to `u32::MAX`" (not
  `buffers.len() >= u32::MAX as usize`), "`E::TooMany` with `count` set to `n`" (not a struct literal). Field names and
  call syntax that names a call or its result (`Uuid::nil()`) are fine. Write a value by its named constant when the
  constant is public, in the Exposed API or another module's or library's API (`u64::MAX`), and a private constant as
  SRS-OBSERVABLE says; otherwise write the value as a number in backticks (`134217728`), or as an exponent outside
  backticks (2^64), since `^` in code is XOR. Casts, operators and expressions built from them (`>`, `&&`, `a + b`)
  aren't fine.

  Why: code expressions in prose are hard to read, invite copy-paste bugs, and lose their meaning when the code is
  refactored.

---
# SRS-ACCURATE-TERMS
- Title: Use words that match what the code does
- Category: Readability
- Risk: Medium
- State: Enabled

  Describe what the module does at its own layer, with words that match the code: name each value and operation by
  what the code actually does with it (for example "allocates" when it only reserves memory, not "creates"). Drop
  qualifiers that don't always hold, and terms for concepts the module doesn't know about.

  Why: a term that describes a different action makes readers and test authors assume behavior the module doesn't
  have.

---
# SRS-CONCRETE-CONDITIONS
- Title: Make conditions and algorithms concrete
- Category: Testability
- Risk: Medium
- State: Enabled

  State each condition in terms of values or state `f` can check, such as what a callee that an earlier requirement
  calls returns, or the form of an input ("If `read` returns `ReadError::EndOfBlock`", after "`f` shall call `read` on
  `client`"; "If the name is `block_X_next`"). Define algorithms by their formula or steps (not "boost-style hash
  combine"), list the supported and rejected inputs (not "if a setting is unsupported"), and name the call or callback
  that triggers an event-driven condition and who owns the object that signals it.

  Why: a test needs a concrete input or mock result to arrange; a descriptive condition leaves the test author to
  invent one.

---
# SRS-UNAMBIGUOUS
- Title: Leave only one reading
- Category: Readability
- Risk: Medium
- State: Enabled

  Word each requirement so it has one reading: name the referent instead of "it"; in comparisons say which operand
  is `self` and which is `other`; make the scope of "not" over a list explicit; use "or" for alternatives that
  exclude each other; say which failures "any other failures" excludes; and use outcome words that can't be misread
  ("dropped" could mean leaked).

  Why: a requirement with two readings gets implemented one way and tested the other.

---
# SRS-NO-FILLER
- Title: Drop words that add nothing
- Category: Readability
- Risk: Low
- State: Enabled

  Remove qualifiers, hedges and purpose clauses that add nothing testable: "new" in "store a new reference", "(if any)",
  "definitely", "to destroy the state machine" after "shall call `sm_destroy`", and loaded words such as "product bug".

  Why: filler makes requirements longer to read and copy into markers, and a hedge makes readers wonder what case it
  hides.

---
# SRS-DEFINE-TERMS
- Title: Say exactly what happens, and define every term
- Category: Readability
- Risk: Medium
- State: Enabled

  Use only terms the doc defines or the code names. Replace vague verbs ("shall check", "shall complete the
  download") with the exact condition, call or state change. Don't refer to state that no requirement sets, and
  define nouns ("payload ranges") and shorthand ("the action") before using them.

  Why: an undefined term or vague verb leaves the behavior to the implementer's guess.

---
# SRS-ONE-TERM
- Title: One term per concept
- Category: Readability
- Risk: Low
- State: Enabled

  Use one term for each concept in function names, prose and requirements (don't mix "enter", "start" and "begin"
  for the same step), and distinct terms for distinct concepts. Give the same value the same name in symmetric
  requirements, and prefer a short name ("the cache") over a long phrase repeated in every requirement. The exact
  field, value or call a requirement names, as SRS-UNAMBIGUOUS and SRS-EXACT-NAMES ask, isn't a second term; shorten
  it only where it stays unambiguous.

  Why: two terms for one concept read as two concepts, and readers look for a difference that isn't there.

---
# SRS-PLAIN-PROSE
- Title: Write sentences that read on the first pass
- Category: Readability
- Risk: Low
- State: Enabled

  Write the summary, synopses and requirements in short, plain sentences with one idea each: split long compound
  sentences, separate list items with commas rather than a chain of "and"s, and reword constructions that only an
  agent would write. Proofread for typos.

  Why: readers reread a sentence that doesn't parse, and a misread requirement gets the wrong test.

---
# SRS-CASES
- Title: Split independent cases; merge only identical outcomes
- Category: Testability
- Risk: Medium
- State: Enabled

  Write one requirement per independent condition or failure point, placed after the step that produces it; don't join
  independent conditions with "or" or hide them under one umbrella condition ("does not start the open or completes with
  `false`", "fails" for different failure points). In C, failures of calls that only make `f` fail the same way share
  the catch-all requirement instead (SRS-CATCH-ALL). When derived or generated parsing, such as a derived `Deserialize`,
  rejects every missing or wrongly typed property with the same error, one requirement may say so, with a test for each
  property; errors from hand-written decoding code get their own requirements. A synchronous throw and a faulted task
  of one awaited call that one `catch` handles the same way are one failure point: "If `call` throws, or awaiting the
  task it returns throws, then ..." is one requirement, with a test for each. Merge cases only when they are values of
  one thing with exactly the same outcome: "If `r` is `A`, `B` or `C` then `f` shall ...". Argument checks follow
  SRS-ARGUMENTS.

  Why: independent cases are separate tests and separate branches; one requirement for both gets one test.

---
# SRS-EXCLUSIVE-CONDITIONS
- Title: Give every input exactly one outcome
- Category: Correctness
- Risk: Medium
- State: Enabled

  Write sibling conditions so every input has exactly one specified outcome. Check each condition against the values the
  code can actually see, and widen or narrow it to match: "is not `0`" rather than "was already `1`" when every nonzero
  value takes that path, but "the old count is `1`" for a last-reference release. Make overlapping conditions exclusive
  or list them in the order the code evaluates them. Overlapping conditions with the same outcome, or listed in the
  order the code evaluates them, are fine, and a requirement after one that returns needs no condition that excludes the
  inputs of the earlier one.

  Why: overlapping or incomplete conditions leave some inputs with two specified outcomes, or none.

---
# SRS-EXECUTION-ORDER
- Title: List requirements in execution order
- Category: Readability
- Risk: Medium
- State: Enabled

  List a function's requirements in the order the code runs them: argument and early-return checks first, then each
  step followed by the handling of its result, success-only steps (ownership transfer, setting out arguments) after
  every step that can fail, and the success return last (followed only by the C catch-all). Lay out similar functions
  the same way. A call and the store of what it returns that share a requirement (SRS-ONE-ACTION) are one step: don't
  split them because the code does something no requirement specifies, such as logging, in between. Moving a
  requirement doesn't change its ID.

  Why: requirements are read as a sequence; out of order, they describe a different function from the one the code
  implements.

---
# SRS-NO-IMPLIED
- Title: Don't restate what is implied
- Category: Readability
- Risk: Low
- State: Enabled

  Don't write requirements or clauses for behavior that the signature, team conventions or other requirements already
  imply: inputs passed by `const` pointer or shared reference aren't modified; the caller owns and releases a returned
  THANDLE or owned value; out arguments are undefined on failure; an async callback is called exactly once after the
  async function starts successfully, and never when it returns an error; a step runs after the previous call completes;
  `f` returns when a guard isn't taken; and prose saying a function fails when the module isn't open (the requirement
  for its `sm_exec_begin` call and that call's failure covers it). Call out ownership or behavior only where it differs
  from the convention.

  Why: implied behavior restated in one place makes readers wonder whether it differs everywhere it isn't stated.

---
# SRS-ROUTINE-CLEANUP
- Title: Don't spec routine cleanup; do spec unwinds that matter
- Category: Testability
- Risk: Medium
- State: Enabled

  On a path where `f` fails, don't spec routine cleanup: freeing temporaries, releasing local references, or undoing
  earlier steps one by one. A release on a path where `f` goes on, such as for a failed item of a batch that still
  succeeds, is a step with its own requirement. Do spec an unwind that callers or tests depend on, such as releasing a
  lock, ending a state machine operation (`sm_open_end` with `false`) or closing what `f` opened, under one lead after
  the steps it undoes: "If there are any failures after `g`, then:". An unwind of a single step is one requirement
  instead ("If there are any failures after `g` then `f` shall ..."), as SRS-LEAD says. Releases on the success path
  follow SRS-PAIRED-CALLS. A release that hands memory across a language boundary, such as native memory that managed
  code frees through interop, isn't routine, since either side's leak checks may miss it: it gets a requirement in the
  function that performs it (SRS-RELEASE-AT-OWNER).

  Why: leak checking already covers routine frees, so requirements for them only add noise; a missed lock release or
  state machine end, though, leaves the module unusable, and that needs a test.

---
# SRS-NO-INTERNAL-STATE
- Title: Don't spec bookkeeping that nothing depends on
- Category: Testability
- Risk: Medium
- State: Enabled

  Requirements may spec private state that other requirements depend on ("`f` shall set the state to `A`", and in
  another function "If the state is `A` then ..."), but tests check that state through the behavior that depends on it,
  never by inspecting it. Don't write requirements for bookkeeping that no other requirement depends on and no test can
  observe through the API: casting `context`, initializing or accumulating a local (name the computed value where it is
  used instead, such as "the sum of the sizes of `payloads`"), or which field a value is read from. Spec the observable
  call or result instead, such as "shall call `sm_fault`". Storing arguments in a context for a later callback is fine
  (SRS-ONE-ACTION). A value that a later requirement passes to a call or branches on isn't bookkeeping when a phrase
  can't name it, such as a range chosen by which optional arguments are set: its own requirements, one per case,
  produce it (SRS-PRODUCING-STEPS), and tests check it through the call it feeds.

  Why: bookkeeping that nothing depends on can't be tested, so the requirement is either untested or forces tests to
  inspect internals.

---
# SRS-NO-UNREACHABLE
- Title: Don't spec what can't happen
- Category: Correctness
- Risk: Medium
- State: Enabled

  Don't spec branches, error variants, conversions or defensive checks that no caller or dependency can produce at this
  layer: an error the dependency never returns, a variant that can't occur, a `NULL` check in a static helper whose
  callers already check, an unused `From`, a failure of a call that can't fail there (such as an accessor like
  `BUFFER_size` or `BUFFER_u_char` on a non-`NULL` buffer), or a branch that the outcomes of earlier requirements
  already rule out. Remove the requirement, usually with its code. A branch can be reached when an input a caller can
  pass, or a result a dependency can return by its own spec, leads to it; a check that only guards against a broken
  invariant of this module can't. A dependency's spec (its requirements or documentation, for the arguments and state
  that `f` passes it) decides what it can return, not its current code: a failure that only a proof about another
  module's internals rules out can be reached. No rule asks for a requirement, case, outcome or section for a branch or
  item that can't be reached, so decide reachability first in the coverage rules (SRS-EXCLUSIVE-CONDITIONS,
  SRS-CALLEE-FAILURE, SRS-EVERY-OUTPUT, SRS-EDGE-INPUTS), in SRS-CASES, SRS-PER-VALUE, SRS-ONE-OUTCOME and SRS-SECTIONS,
  and in SRS-CODE-HAS-SPEC. A finding that a branch can't be reached asks to remove it, never to "remove or specify" it.

  Why: unreachable requirements need contrived tests and suggest a path that doesn't exist.

---
# SRS-NO-DUPLICATES
- Title: Specify each behavior once per function
- Category: Readability
- Risk: Low
- State: Enabled

  Don't keep two requirements that specify the same behavior on the same path: for example, a requirement that
  applies on both the success and the failure path, plus a copy of it for one of those paths. Delete or merge the
  copy. The same action under different conditions is not a duplicate: each branch that calls the callback with `X`
  has its own requirement.

  Why: duplicate requirements split the markers and tests of one behavior and drift apart when one copy changes.

---
# SRS-THIS-MODULE-ONLY
- Title: Spec only what this module does
- Category: Readability
- Risk: Medium
- State: Enabled

  Don't explain how callees work, what a callee returns in which case, what callers do with `f`'s result, or when
  callers pass a value; those belong to the other modules' docs. Don't name higher-level consumers in a lower-level
  module's doc; say "the caller". A one-line mention of the API that consumes a handle or registers a callback
  (SRS-HANDLE-ORIGIN), or of what an object `f` is given is used for, is fine.

  Why: behavior of other modules described here goes stale when they change, and this module's tests can't verify it.

---
# SRS-OBSERVABLE
- Title: Spec the observable contract, not the mechanism
- Category: Testability
- Risk: Medium
- State: Enabled

  Word requirements as outcomes a test can tell apart ("shall return the cached pool"), not as mechanics a test can't
  observe or that may change: returning a clone, using a backing array without copying, the internal representation
  of a result, or the names of private types that aren't in the Exposed API (name a private type by its variable or
  role). Write a private constant by its value, or by its name when the doc gives its value once, in a `Note:` or the
  module prose. Calls a unit test expects, and their order, are observable, even when a private detail such as the
  order of a private list decides them. This rule decides how a requirement is worded, not which steps get one: don't
  ask to remove a requirement that another rule gives a step, such as a call, a release or `GC.SuppressFinalize`
  (SRS-ONE-ACTION, SRS-CODE-HAS-SPEC). A step whose action is itself a call no unit test can expect, such as
  `GC.SuppressFinalize`, may be written as the call or as its outcome (SRS-NAME-THE-CALL); don't ask to change one form
  to the other. How a value that a step returns or stores is produced, such as returning a clone, is still a mechanic. A
  call's own name may contain a private type, such as a generated allocator for a private struct.

  Why: mechanics in a requirement make refactoring change the spec, and tests can't check them.

---
# SRS-UNIT-TESTABLE
- Title: Make requirements unit-testable
- Category: Testability
- Risk: Medium
- State: Enabled

  Write requirements that a unit test can verify with mocked dependencies. If a dependency's concrete type prevents
  that, make it mockable rather than declaring that the requirement is covered by integration tests. Behavior that no
  mock can observe may be verified by an integration test. A test seam (SRS-NO-HELPER-SECTIONS in the srs-conventions
  skill) is an accepted way for unit tests to reach what a concrete dependency's failures do: don't ask to make that
  dependency mockable, since the public function's call to the seam is verified with the real dependency. Report this
  only for requirements or dependencies the pull request adds, in one finding per module that lists the requirements,
  rated `info`: making a dependency mockable is a code change of its own.

  Why: a requirement only an integration test can reach usually goes untested on its error paths.

---
# SRS-EXTRACT-REPEATED
- Title: Extract a repeated call pattern into its own module
- Category: Maintainability
- Risk: Low
- State: Enabled

  When the same calls and error mappings are specified in many functions, consider moving them into their own
  mockable module with its own requirements, so each caller needs only "`f` shall call `X::y` ..." and "If `X::y`
  fails, `f` shall ...". A private helper with its own section isn't such a module (SRS-NO-HELPER-SECTIONS in the
  srs-conventions skill). This follows the single responsibility principle: each module does one job, and its
  requirements say only that.

  Why: the same block of requirements in many functions must be changed in all of them, and their tests repeat the
  same setup.

---
# SRS-BOTH-SIDES
- Title: Spec every case of a condition
- Category: Correctness
- Risk: Medium
- State: Enabled

  For every conditional requirement, also spec what happens when the condition doesn't hold, and for each case it
  covers (empty and not empty, already present and absent, the excluded return value, combinations of flags), when
  that side has an outcome of its own, such as a different return value or call. When the other side only skips what
  the requirement does ("If `x` then `f` shall call `g`" with nothing otherwise), it needs no requirement.

  Why: the unspecified side is still a branch in the code, with no test that says what it should do.

---
# SRS-EDGE-INPUTS
- Title: Spec edge values of every input
- Category: Correctness
- Risk: Medium
- State: Enabled

  Spec what `f` does with edge values of each input a caller can actually pass: `NULL` or `None` for nullable or
  defaulted parameters, `0`, negative, out-of-range or stale values, invalid combinations of parameters, and duplicates.
  Reject them with a validation requirement or state the outcome. Check pointer arguments at the entry point, including
  ones only a later call uses, rather than relying on the callee to reject them. In C, when the result enum has no
  invalid-argument value, consider adding one rather than reusing another status. Values that the platform, a marshaller
  or the type system rules out need no requirement, and neither do inputs that derived or generated parsing handles the
  same way for every type, such as a derived `Deserialize` rejecting a duplicated property; spec the ones the module's
  own code handles, such as two aliases of one property.

  Why: edge values are where implementations differ, and an unspecified one gets whatever the code happens to do.

---
# SRS-PRODUCING-STEPS
- Title: Spec the step that produces what a later requirement uses
- Category: Correctness
- Risk: Medium
- State: Enabled

  Spec every step that produces something a later requirement uses: allocating a context, the call whose result a later
  requirement branches on, the conversion that feeds a later argument, the code that sets a flag later requirements
  test. A value that a phrase can name, such as a sum, is named where it is used, not built up step by step; a value
  chosen by cases, such as a range that depends on which optional arguments are set, gets one requirement per case. No
  requirement may use a value that `f` produces unless an earlier requirement produces it; parameters, constants (a
  private one as SRS-OBSERVABLE says), and state that other functions set may be used directly.

  Why: a requirement that uses a value nothing produces can't be implemented or tested from the doc.

---
# SRS-CALLEE-FAILURE
- Title: Spec what happens when a callee fails
- Category: Correctness
- Risk: Medium
- State: Enabled

  For every call that can fail or throw, spec what `f` then does: propagate the error, catch it and continue, or map it
  to its own error, and word it explicitly in its own requirement after the call ("If `g` fails then `f` shall
  continue", not ", and shall ignore any failure of `g`"; SRS-SEPARATE-RESULT). In C, the catch-all failure requirement
  covers calls whose failure only makes `f` fail, and a failure that `f` only logs before going on, as in a teardown
  that returns nothing, needs no requirement (SRS-NO-LOGGING). In C#, spec the exceptions `f` catches, throws,
  translates or rethrows after cleanup; an exception that `f` doesn't handle, such as `OutOfMemoryException`, just
  propagates and needs no requirement.

  Why: an unspecified failure path gets whatever the code happens to do, and no test checks it.

---
# SRS-RELEASE-AT-OWNER
- Title: Spec each release where it happens
- Category: Correctness
- Risk: Medium
- State: Enabled

  Spec each release that SRS-ROUTINE-CLEANUP and SRS-PAIRED-CALLS call for in the function that performs it, and say
  whether freeing a container also releases its contents. Describe a hand-off to another function in a one-line `Note:`
  that names the function that releases it, and add a `Note:` when a path intentionally leaks. A ref-counted object's
  dispose only releases what the object holds, because its single owner closes it before releasing the last reference;
  don't spec such a dispose that closes "in case it is not closed". An owning C# `Dispose` that closes what it holds is
  fine.

  Why: ownership that the requirements don't state is where leaks and double frees come from.

---
# SRS-EVERY-OUTPUT
- Title: State every output on every path
- Category: Correctness
- Risk: Medium
- State: Enabled

  When a requirement sets a result, state or output parameter that carries data, give the value of every field it
  carries (for a result with a status and a flag, both), and the value of each output parameter on every path where the
  API promises one (state an empty array or list as "no <items>", not as its count and pointer); out arguments on
  failure paths stay unspecified (SRS-NO-IMPLIED). Every variant of an error or result enum in the Exposed API that this
  module can produce comes from at least one requirement that states when, through the channel the module uses (its
  return value or a callback's result).

  Why: an output whose value isn't specified on some path is undefined to callers, and a variant no requirement
  returns is dead or untested.

---
# SRS-TERMINATE-OR-FAIL
- Title: C: terminate only when the error can't be reported
- Category: Correctness
- Risk: Medium
- State: Enabled

  In C docs, choose failure behavior by whether the error can be reported. A function that can report failure (create,
  or post or schedule before the work is accepted) fails and returns an error, and after the work is accepted, failures
  go to the completion callback with an error result. Terminate the process only when nothing can be told about the
  error: a callback whose context is `NULL` can't call the callback that context holds, and a caller bug can break the
  API contract (such as scheduling an item that is already queued). A static callback passed to another module has a
  requirement for a `NULL` context, which terminates the process, unless that module never passes `NULL` (as THANDLE
  never does to a dispose function). A void function given a `NULL` handle, such as a teardown function (destroy, close,
  deinit, or one that only drains or force-completes) or an `inc_ref`, may return or terminate; report only a module
  that mixes the two, unless the summary or a design doc states the choice.

  Why: terminating where the error could be reported takes down the process, and failing where no one can see the result
  hides the bug.

---
# SRS-RUST-ERRORS
- Title: Rust: choose error variants by what the caller must do
- Category: Correctness
- Risk: Medium
- State: Enabled

  In Rust docs, return a distinct error variant for each terminal condition the caller must tell apart (a corrupt
  block list, an invalid count, a deleted partition), `Abandoned` only when the outcome is in doubt, and `TimedOut`
  only when the operation provably didn't complete. Prefer one general variant that carries diagnostic data over
  several narrow variants the caller handles the same way.

  Why: the variant decides how callers react, so a wrong or vague one makes them retry what can't succeed or fail
  what could.

---
# SRS-CONCURRENCY-CONTRACT
- Title: State the caller-visible concurrency contract
- Category: Correctness
- Risk: Medium
- State: Enabled

  For the callbacks, threads and locks of this module's own code (a base class or dependency documents its own), state
  the parts of the concurrency contract that callers rely on: on which thread and when callbacks run (no hedges such as
  "possibly"), whether a function can block, which locks it holds or must not be called under (such as the loader lock),
  reentrancy and deadlock hazards (such as a last-reference dispose running on the worker thread), and what concurrent
  misuse does. Write a point as a requirement when a test can observe it; otherwise give it a sentence in the synopsis,
  or in the prose before the Exposed API (C and C#) or the module's rustdoc (Rust). Report a point only when it is
  missing or vague and a caller would get it wrong; don't ask for more detail on a point the doc already states. Report
  every missing point of the module in one finding, so the author can settle the contract at once.

  Why: callers write their locking and threading around this contract, and a vague one produces deadlocks and races.

---
# SRS-BRIEF-PROSE
- Title: Keep synopses brief, and design prose before the Exposed API
- Category: Readability
- Risk: Low
- State: Enabled

  Keep each function's synopsis to what the function does, including what sets it apart from similar functions (such as
  copying an input versus taking ownership of it): one sentence is best, and two or three short sentences are fine.
  Don't repeat in a synopsis what the requirements specify, list parameters, or add examples, negative behavior,
  implementation mechanics, descriptions in terms of the callers, or ticket links. A requirement that would look
  surprising may get one short clause of reason in the synopsis, and a section for a macro that generates functions may
  hold usage notes and a one-line example. A note about one function goes on a `Note:` line in its section (SRS-NOTES).
  Longer prose about the module, such as design notes, state machines and flows, goes before the Exposed API in C and C#
  docs, where it may be as long as it needs (don't report its length), and in the module's rustdoc in Rust docs, whose
  summary stays at one to three sentences. When a synopsis holds more reason than that one short clause
  (SRS-EXPLAIN-NON-OBVIOUS), ask to move the rest to a `Note:` or the module prose, not to delete it.

  Why: long synopses bury the requirements, and behavior described in both prose and requirements drifts apart.

---
# SRS-NO-DESIGN-NARRATIVE
- Title: Keep history and plans out of the requirements doc
- Category: Readability
- Risk: Low
- State: Enabled

  The doc describes the module as it is: no history ("replaced by", "originally", legacy or C-equivalent notes), test
  strategy, TODO plans (track them in work items), or prose about which items have no requirements and how the doc is
  organized (a one-line synopsis saying an item isn't implemented yet is fine). The formats and components the module
  must stay compatible with, such as documents an older version still writes, are part of its contract, not history.
  Design notes about how the module works go before the Exposed API in C and C# docs and in the module's rustdoc in Rust
  docs, never in synopses or requirements.

  Why: history and plans go stale as the code moves on, and the doc then disagrees with the code.

---
# SRS-EXPLAIN-NON-OBVIOUS
- Title: Explain what a reader can't infer
- Category: Readability
- Risk: Low
- State: Enabled

  When the requirements rely on something a reader can't infer, add a short explanation, or link to the source: why a
  default or constant has its value, how an opaque constant (such as an SDDL string) was built, what an internal object
  (an event, a thread) is for, how domain concepts relate, what a test hook does, and how to use the API when that isn't
  obvious. Explain something about one function in a `Note:` in its section, or in one short clause of its synopsis,
  and something about the module in the prose before the Exposed API (in Rust, the module's rustdoc). An explanation in
  the module's own documentation (Rust module docs, C or C# header comments) counts too; check there before reporting.

  Why: an unexplained constant or object gets changed by the next reader who doesn't know why it is there.

---
# SRS-HANDLE-ORIGIN
- Title: Say where handles come from and who calls callbacks
- Category: Readability
- Risk: Low
- State: Enabled

  When the API doesn't show how an item is used, say so in one line in the summary or synopsis: which module creates a
  handle this module only destroys, which API consumes a handle that has no functions here, and which API a callback is
  registered with and for what.

  Why: without the connection, readers can't tell how the module is used or when its callbacks run.

---
# SRS-MATCHES-CODE
- Title: The requirements match the code
- Category: Correctness
- Risk: High
- State: Enabled

  Every requirement and every statement in the summary and synopses describes what the code does: no preconditions the
  code never checks (a caller obligation stated as one, such as a lock the caller must not hold, is fine), actions it
  never performs ("and store the result"), or conditions it doesn't have, and no usage or ownership claims that
  contradict the design. No requirement contradicts another requirement or the summary. When the pull request changes a
  function's behavior, arguments, constants or algorithm, or removes a state or field, it updates every requirement,
  synopsis and summary or design statement that the change makes wrong; search the whole doc for what was removed and
  report each remaining mention, even on lines the pull request didn't change. Fix the doc or the code so they agree.
  Correct a synopsis or summary statement within the length SRS-BRIEF-PROSE allows, and don't move the algorithm into
  the synopsis. A synopsis statement that only repeats the requirements becomes one sentence about what the function
  does; never delete the synopsis itself (SRS-SECTION-LAYOUT). When the code looks wrong, such as publishing completion
  (a decrement that can reach `0`, or a signal) before writing state that the completion reads, report the code rather
  than asking the doc to follow it. A pull request may add requirements before their implementation; don't report code
  that doesn't exist yet, including a stub such as `todo!()` under requirements that an earlier pull request wrote. In
  Rust, a pull request that rewrites a module's requirements without changing its source
  describes the planned code: don't report where the current code differs from requirements that have no `Codes_SRS_`
  markers yet.

  Why: a requirement that disagrees with the code is implemented and tested wrong by whoever trusts it next.

---
name: write-unit-tests
description: Write or change the unit tests of a C, C# or Rust module that has an SRS requirements doc, with Tests_SRS tags and arrange/act/assert comments, so that they pass the strict rules review and Agency Review without comments. Use for C tests with ctest and umock-c (tests/<module>_ut), Rust unit tests and C# unit test projects.
---

# Write unit tests

Unit tests verify the requirements of a module one by one, with every dependency mocked. Read these before you write:

- [srs_traceability.md](../srs-traceability/reference/srs_traceability.md):
  which tests carry `Tests_SRS` tags and what a tag promises (SRS-CODE-HAS-SPEC, SRS-NO-BORROWED-TAGS).
- C: [parameterized-tests.guidelines.md](../ctest-guidelines/reference/parameterized-tests.guidelines.md)
  (CTEST-PARAM-001, CTEST-PARAM-002), and the "Unit Testing Guidelines", "Unit Test Tracing" and "Reals Unit Testing"
  sections of `deps/azure-messaging-ai-context/.github/general_coding_instructions.md`.
- Rust: the repository's guides when present, such as the "Tests" and "Arrange / act / assert" sections of
  `rust_lib/doc/dev_spec_guide.md` and the mocking rules in `rust_lib/doc/code_style_guide.md`.
- The module's requirements doc, and the unit tests of a similar module in the same repository, to copy their setup
  (C: the `_ut` folder's `CMakeLists.txt`, the mocked headers and the test suite init and cleanup).

## Write the tests

1. Go through the requirements in doc order. Each requirement gets at least one test that arranges its case, calls the
   function and asserts its outcome or expected calls. Pick inputs for which the requirement's outcome differs from
   what any other path would produce, so the test fails when the code skips the requirement. For a condition, test
   both sides and the edge values when they matter; those tests may share the tag. Name and label each test case for
   what it actually arranges. A public function's requirement that it calls a test seam (SRS-NO-HELPER-SECTIONS) is
   tested with the real dependency instead of a mock: a unit test that uses it, or an integration test.
2. Put the tags of the requirements a test verifies directly above it, with the requirement's text:
   - C: `// Tests_SRS_<ID>: [ <requirement text> ]` above `TEST_FUNCTION`, without backticks or other Markdown
     formatting.
   - Rust: `// Tests_SRS_<ID>: [ <requirement text> ]` above `#[test]`, text copied exactly.
   Tag a test only with the requirements it actually verifies. A test that only calls a code path, or that calls a
   private helper directly, doesn't carry the tag. When a shared helper has its own section in the doc, each caller's
   tests that reach it carry its tags. A test that calls a callback or test seam with its own section carries its tags.
3. Every test has `// arrange`, `// act` and `// assert` comments, in that order, each on its own line (C files may
   use `///arrange`, `///act`, `///assert`, as their neighbors do).
4. C with umock-c:
   - expect every call with `STRICT_EXPECTED_CALL` and the exact arguments the requirement names; when the arrange
     step allocates what a later call takes, such as the entry `free` releases, capture it with `.CaptureReturn()` and
     expect that value; use `IGNORED_ARG` only for a value the test can't know, such as an allocation size;
   - end every test except the negative-test loop with
     `ASSERT_ARE_EQUAL(char_ptr, umock_c_get_expected_calls(), umock_c_get_actual_calls());`, also when it expects no
     calls, as an invalid-argument test does: the assertion checks that nothing else was called;
   - cover the catch-all failure requirement with one `umock_c_negative_tests` loop, marking calls that can't fail
     with `.CallCannotFail()`;
   - assert `NOT_NULL` after every create call, name constants instead of using magic numbers, and name tests
     `when_<condition>_then_<outcome>`;
   - when tests differ only in literal values or in which wrapped call they make, use one
     `PARAMETERIZED_TEST_FUNCTION` (CTEST-PARAM-001, CTEST-PARAM-002).
5. Rust: mock the module's dependencies the way the repository does (for example `mockall` for traits), set every
   expectation the requirement implies, and assert the exact `Ok` value or `Err` variant. Use the repository's async
   test attribute for async code.
6. Build and run the module's tests, and follow the repository's validation rules (for example its `cargo run -p
   xtask -- validate`, or repo validation and traceability for C).

## Check before you finish

- Every requirement in the doc has a test with its tag, unless the repository's rules say an integration test covers
  it.
- Every tag's text matches its requirement, and every tagged test verifies what the tag says.
- No two tests differ only in literal values; every C test except the negative-test loop ends with the expected-calls
  assertion.

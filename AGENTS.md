# AGENTS.md

## Build and test

- Build: `swift build` (release: `make build`)
- Tests: `make test` (i.e. `swift test`)

## Test environment caveat

This machine has **CommandLineTools only** — no full Xcode. As a result
`swift test` fails to compile the test bundle with
`error: no such module 'XCTest'` because the CommandLineTools toolchain does
not ship the XCTest module.

This is **not** a code failure. When `swift test` fails this way, do not try
to fix the code or block on it:

1. Confirm `swift build` (or `swift build --triple arm64-apple-macosx`)
   passes, which validates the app itself.
2. Treat the unit tests as un-runnable in this environment unless a full
   Xcode is installed (`xcode-select -p` should point at `/Applications/...`).
3. Proceed with the task; call out the skipped tests only briefly.

The test targets are still maintained and run in CI/on machines with Xcode.

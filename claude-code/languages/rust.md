# Rust
Before creating a crate or workspace member, or changing lint settings in a `Cargo.toml` or `clippy.toml`, read `languages/rust/lints.md`.

## Checks
- Run clippy as `cargo clippy --workspace --all-targets -- -D warnings`: without `--all-targets` the tests go unlinted, and without `-D warnings` clippy's default lints and a stale `#[expect]` only warn.
- Run tests with `cargo nextest run --workspace`, then `cargo test --workspace --doc`, because nextest does not run doctests.

## Answering a lint
Clippy denies every construct that can panic at runtime, plus the `pedantic` and `nursery` groups.
- Where the flagged call can truly fail, give it an error path: `?`, `.get()`, `checked_*`, `TryFrom`.
- Where it cannot fail because an invariant holds, such as a literal regex compiling or a slice the guard above proved non-empty, use a construction that cannot fail where one exists, or else put `#[expect(clippy::<lint>, reason = "<why it holds>")]` on the smallest item or statement that holds the call. Never add a dummy error path, an `Err` no input can cause: it re-checks what the invariant already guarantees and hands every caller a failure that never happens.
- A nursery lint that misfires gets the same `#[expect]`, its reason saying why. Nursery lints are unfinished, and contorting correct code to please one costs more than the suppression.
- Suppress with `#[expect]`, never `#[allow]`: `expect` turns into a warning once the lint stops firing, so a suppression cannot outlive the code it excused. The one exception is a test-only crate, below.

Replacements an agent gets wrong:
- `arithmetic_side_effects`: `checked_*` where overflow is an error, `saturating_*` only where clamping is the intended result, `wrapping_*` only where wrapping is. A reflexive `saturating_*` turns an overflow bug into a silently wrong value.
- `as_conversions`: `From` to widen (`u64::from(x)`), `TryFrom` to narrow, its error handled or its invariant expected.
- `string_slice`: positions from `char_indices` or `find` on the same string, through `str::get` or `split_at_checked`.
- `exit`: `main` returns `std::process::ExitCode`. The lint fires on `std::process::exit` even inside `main`.

## Test-only crates
The project's `clippy.toml` exempts only `#[test]` functions and `#[cfg(test)]` modules from the panic lints. A crate that exists only for tests, such as each `tests/*.rs` integration test or a workspace member that is a test kit or a stub binary, needs this at its root, since its helper functions are neither and still trip them. The style groups still apply there.
```rust
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::panic, clippy::indexing_slicing)]
```

# Rust lint configuration
Every Rust project denies, through clippy, each construct that can panic at runtime, plus clippy's `pedantic` and `nursery` groups whole. The panic lints stop crashes in production, and the groups steer code toward idiomatic Rust.

A workspace sets the lints once in its root `Cargo.toml`:
```toml
[workspace.lints.clippy]
pedantic = { level = "deny", priority = -1 }
nursery = { level = "deny", priority = -1 }
unwrap_used = "deny"
expect_used = "deny"
indexing_slicing = "deny"
arithmetic_side_effects = "deny"
unreachable = "deny"
unimplemented = "deny"
unchecked_time_subtraction = "deny"
todo = "deny"
string_slice = "deny"
panic_in_result_fn = "deny"
panic = "deny"
exit = "deny"
as_conversions = "deny"
```
- Every member's `Cargo.toml` opts in with `[lints]` and `workspace = true`, because a member without it gets no lints at all. A member that opts in cannot add or override a lint in its own `[lints]`: cargo refuses to load the manifest. A single crate puts the same table under `[lints.clippy]`.
- `priority = -1` applies the groups before the single lints, so a later line can set one lint inside a group to another level.
- Toolchains before Rust 1.92, 1.89 among them, know `unchecked_time_subtraction` only by its old name, `unchecked_duration_subtraction`, and 1.92 on warns on the old name. Use the name the pinned toolchain knows.

The workspace root's `clippy.toml` allows the panic lints in tests:
```toml
allow-unwrap-in-tests = true
allow-expect-in-tests = true
allow-panic-in-tests = true
allow-indexing-slicing-in-tests = true
```

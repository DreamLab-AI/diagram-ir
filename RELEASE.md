# Releasing diagram-ir

Tag the release so that GitHub Actions builds and attaches prebuilt binaries,
check the archives, then publish the crate to crates.io (manual,
credentialled). Publishing comes last because a version on crates.io cannot be
replaced, only yanked.

---

## 1. Tagging

From a clean checkout of the merged release commit, run the gates and the dry
run, then tag it:

```sh
cargo test --locked
RUSTDOCFLAGS="-D warnings" cargo doc --no-deps --locked
cargo clippy --all-targets --locked -- -D warnings
cargo fmt --all --check
cargo publish --dry-run --locked

git tag -a v<version> -m "diagram-ir v<version>"
git push origin v<version>
```

Wait for the workflow in section 3 and check its archives before going on.

---

## 2. crates.io publish

From the tagged commit:

```sh
cargo publish --locked
```

---

## 3. Prebuilt binaries (GitHub Actions)

This repository carries `.github/workflows/release.yml`. Pushing a `v*` tag
triggers the workflow automatically. It can also be re-run manually via
`workflow_dispatch` with an existing tag.

### What the workflow does

1. **Build** on a four-target matrix, each on a native runner (no
   cross-compilation):

   | Target | Runner |
   |:-------|:-------|
   | `x86_64-unknown-linux-musl` | `ubuntu-24.04` |
   | `aarch64-unknown-linux-musl` | `ubuntu-24.04-arm` |
   | `x86_64-apple-darwin` | `macos-15-intel` |
   | `aarch64-apple-darwin` | `macos-15` |

   Linux builds link against musl for fully static binaries.

2. **Package** each target's binaries (stripped), `LICENSE-MIT`,
   `LICENSE-APACHE`, the third-party licences (`LICENSE-diagram-design`,
   `LICENSE-CPython`, `LICENSE-mermaid`), `NOTICE`, `README.md` and the output of
   `release/notices.sh` (licences of the linked crates, the Rust standard library
   and, on Linux, musl and libunwind) into a tar.gz archive, with a `.sha256` companion:
   - `diagram-ir-<tag>-x86_64-unknown-linux-musl.tar.gz`
   - `diagram-ir-<tag>-x86_64-unknown-linux-musl.tar.gz.sha256`
   - (and three more targets)

3. **Smoke-test** every binary with `--help` before uploading.

4. **Create a GitHub Release** (or update an existing one) with all eight
   artefacts attached. Release notes are extracted from `CHANGELOG.md` when a
   matching `## [version]` section exists.


### diagram-ir artefact contents

Each archive contains 3 binaries:

`drawio-extract`, `mermaid-extract`, `diagram-self-check`

and the licence files and `NOTICE` listed above, which must accompany them.

### CI workflow

This repository also carries `.github/workflows/ci.yml`, which runs on every
push to `main` and every PR:

- `cargo fmt --all --check`
- `cargo clippy --workspace --all-targets --locked` (warnings are errors)
- `cargo test --workspace --locked`
- `cargo doc --workspace --no-deps --locked` (warnings are errors)
- `cargo deny check licenses advisories bans sources` (supply-chain gate)

Only first-party GitHub actions are used (`actions/checkout`,
`actions/upload-artifact`, `actions/download-artifact`). No third-party release
actions; the `gh` CLI on the runner creates the release.

---

## Checklist summary

1. All tests pass, clippy clean, docs build without warnings, `cargo deny` clean
2. `cargo publish --dry-run --locked`
3. Tag the release commit and push the tag
4. GitHub Actions builds four platform archives and attaches them to a Release
5. Verify the GitHub Release page has all eight artefacts (four `.tar.gz` + four `.sha256`), and that each archive holds its licence files
6. `cargo publish --locked`

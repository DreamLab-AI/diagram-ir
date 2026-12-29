#!/usr/bin/env bash
# Write the notices for everything the release binaries link statically.
#
#   release/notices.sh <target> <output directory>
#
# Needs cargo-about, jq, and the rust-src component of the toolchain that built the
# binaries. Stops if a licence is not accepted or a text is missing.
set -euo pipefail

target="$1"
out="$2"
here="$(cd "$(dirname "$0")" && pwd)"

# The crates in Cargo.lock. For a crate without a licence file cargo-about
# substitutes a generic text that has no copyright line; about.hbs marks those.
list="$out/THIRD-PARTY-LICENSES.txt"
cargo about generate --locked --fail --target "$target" \
  --manifest-path "$here/../Cargo.toml" --config "$here/about.toml" \
  --output-file "$list" "$here/about.hbs"
if grep -B 3 'NO LICENCE FILE FOUND' "$list" >&2; then
  echo "error: the crates above ship no licence file; add a clarification to about.toml" >&2
  exit 1
fi

# regex-syntax's Unicode tables carry a licence that its Cargo.toml does not
# declare, so cargo-about leaves it out.
regex_syntax="$(cargo metadata --locked --format-version 1 --manifest-path "$here/../Cargo.toml" |
  jq -er '.packages[] | select(.name == "regex-syntax") | .manifest_path')"
cp "$(dirname "$regex_syntax")/src/unicode_tables/LICENSE-UNICODE" \
  "$out/regex-syntax-LICENSE-UNICODE.txt"

# The standard library, from the toolchain itself. COPYRIGHT-library.html names
# these licences for the library's own files without reproducing them.
sysroot="$(rustc --print sysroot)"
doc="$sysroot/share/doc/rust"
src="$sysroot/lib/rustlib/src/rust"
lib="$sysroot/lib/rustlib/$target/lib"
mkdir -p "$out/rust"
cp "$doc/COPYRIGHT-library.html" \
  "$doc/licenses/Apache-2.0.txt" "$doc/licenses/MIT.txt" \
  "$doc/licenses/Unicode-3.0.txt" "$out/rust/"
cp "$src/library/compiler-builtins/LICENSE.txt" "$out/rust/compiler-builtins-LICENSE.txt"
cp "$src/library/compiler-builtins/libm/LICENSE.txt" "$out/rust/libm-LICENSE.txt"

# That file leaves out some of the crates the library is built with (addr2line,
# in Rust 1.101.0), so take the licences of every crate shipped for the target.
for rlib in "$lib"/lib*.rlib; do
  crate="$(basename "$rlib")"
  crate="${crate#lib}"
  crate="${crate%-*}"
  # The library's own crates are covered above.
  if [[ -d "$src/library/$crate" || -d "$src/library/${crate//_/-}" ]]; then
    continue
  fi
  found=""
  # The compiled name has "_" where the source directory may have "-".
  # shellcheck disable=SC2231
  for file in "$src/library/vendor/"${crate//_/[-_]}-[0-9]*/*; do
    case "$(basename "$file")" in
      LICENSE* | UNLICENSE* | COPYING* | COPYRIGHT*)
        dir="$out/rust/$(basename "$(dirname "$file")")"
        mkdir -p "$dir"
        cp "$file" "$dir/"
        found=1
        ;;
    esac
  done
  if [[ -z "$found" ]]; then
    echo "error: no licence file for the standard library's crate $crate" >&2
    exit 1
  fi
done

# The musl targets also link musl and LLVM's libunwind, both from the toolchain.
if [[ "$target" == *-linux-musl ]]; then
  musl="1.2.5" # the release that LICENSE-musl comes from
  libc="$lib/self-contained/libc.a"
  if [[ "$(strings -a "$libc" | grep -cxF "$musl")" -eq 0 ]]; then
    echo "error: $libc is not musl $musl; update LICENSE-musl and this version" >&2
    exit 1
  fi
  cp "$here/LICENSE-musl" "$out/"
  cp "$src/src/llvm-project/libunwind/LICENSE.TXT" "$out/rust/libunwind-LICENSE.txt"
fi

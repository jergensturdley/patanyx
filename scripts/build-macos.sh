#!/bin/sh
# Builds the macOS port (Apple Silicon) and wraps it in PATANYX.app.
#
#   scripts/build-macos.sh             release build + PATANYX.app + zip
#   scripts/build-macos.sh --check     also run the tests and the smoke run
#   scripts/build-macos.sh --install   also copy PATANYX.app to /Applications
#
# Flags combine. Output lands in target/release/bundle/. Run from the
# patanyx-macos branch; rustup picks the pinned toolchain from
# rust-toolchain.toml.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

CHECK=0
INSTALL=0
for arg in "$@"; do
    case "$arg" in
        --check) CHECK=1 ;;
        --install) INSTALL=1 ;;
        -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $arg" >&2; exit 2 ;;
    esac
done

[ "$(uname -s)" = Darwin ] || { echo "macOS only (see README for Linux and Windows)" >&2; exit 1; }
[ "$(uname -m)" = arm64 ] || echo "warning: built and tested on Apple Silicon only" >&2
command -v cargo >/dev/null || { echo "cargo not found: install Rust from https://rustup.rs" >&2; exit 1; }
command -v magick >/dev/null || { echo "ImageMagick not found (needed for the app icon): brew install imagemagick" >&2; exit 1; }

echo "==> cargo build --release --bin patanyx"
cargo build --release --bin patanyx

if [ "$CHECK" = 1 ]; then
    # --lib --bins only: crates/app/examples/translate_spike.rs is GTK-only
    # and does not compile on macOS.
    echo "==> cargo test --workspace --lib --bins"
    cargo test --workspace --lib --bins

    # A throwaway profile, so the smoke run never touches real browser data.
    # A window appears for a few seconds; that is expected.
    echo "==> smoke run"
    SMOKE_DATA=$(mktemp -d)
    rc=0
    XDG_DATA_HOME="$SMOKE_DATA" ./target/release/patanyx --smoke-test || rc=$?
    rm -rf "$SMOKE_DATA"
    [ "$rc" = 0 ] || { echo "smoke run failed (exit $rc)" >&2; exit "$rc"; }
fi

echo "==> PATANYX.app"
scripts/macos-app-bundle.sh

if [ "$INSTALL" = 1 ]; then
    echo "==> /Applications/PATANYX.app"
    rm -rf /Applications/PATANYX.app
    ditto target/release/bundle/PATANYX.app /Applications/PATANYX.app
fi

echo
echo "Done:"
echo "  binary  target/release/patanyx"
echo "  app     target/release/bundle/PATANYX.app"
echo "  zip     target/release/bundle/PATANYX-macos-aarch64.app.zip"
[ "$INSTALL" = 1 ] && echo "  installed /Applications/PATANYX.app"
exit 0

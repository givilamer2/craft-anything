#!/usr/bin/env bash
# Install or upgrade Craft Anything on Linux from the official GitHub releases.
# Upstream: https://github.com/storytold/craft-anything
set -euo pipefail

UPSTREAM_REPO="storytold/craft-anything"
PINNED_VERSION="0.7.0"
# Primary key fingerprint of upstream's release-signing-key.asc.
SIGNING_KEY_FPR="2B76741B414AAD6CD33E631213A005C0B9D7C3ED"

VERSION="${CRAFT_ANYTHING_VERSION:-$PINNED_VERSION}"
METHOD="auto"
PREFIX="${CRAFT_ANYTHING_PREFIX:-/usr/local}"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Install Craft Anything (desktop app + CLI) on Linux from official releases.

Options:
  --version X          Release version without the leading "v"
                       (default: 0.7.0, or $CRAFT_ANYTHING_VERSION)
  --method M           auto, deb or tarball (default: auto)
                         auto: .deb via apt-get on Debian/Ubuntu, else tarball
  --prefix DIR         Install prefix for --method tarball (default: /usr/local)
  -h, --help           Show this help

Environment:
  CRAFT_ANYTHING_VERSION   Same as --version
  CRAFT_ANYTHING_PREFIX    Same as --prefix

The downloaded release is checked against SHA256SUMS.txt and, when gpg is
installed, against the ArtCraft Linux release signing key.
EOF
}

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --version) [ $# -ge 2 ] || die "--version needs a value"; VERSION="$2"; shift 2 ;;
    --version=*) VERSION="${1#*=}"; shift ;;
    --method) [ $# -ge 2 ] || die "--method needs a value"; METHOD="$2"; shift 2 ;;
    --method=*) METHOD="${1#*=}"; shift ;;
    --prefix) [ $# -ge 2 ] || die "--prefix needs a value"; PREFIX="$2"; shift 2 ;;
    --prefix=*) PREFIX="${1#*=}"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

VERSION="${VERSION#v}"
printf '%s' "$VERSION" | grep -Eq '^[0-9A-Za-z][0-9A-Za-z._-]*$' || die "invalid version: $VERSION"
case "$METHOD" in auto|deb|tarball) ;; *) die "--method must be auto, deb or tarball" ;; esac

[ "$(uname -s)" = "Linux" ] || die "this installer supports Linux releases only"
case "$(uname -m)" in
  aarch64|arm64) ARCH="aarch64" ;;
  x86_64|amd64)  ARCH="x86_64" ;;
  riscv64)       ARCH="riscv64" ;;
  *) die "unsupported architecture: $(uname -m)" ;;
esac

if [ "$METHOD" = "auto" ]; then
  if [ "$ARCH" != "riscv64" ] && command -v apt-get >/dev/null 2>&1 && command -v dpkg >/dev/null 2>&1; then
    METHOD="deb"
  else
    METHOD="tarball"
  fi
fi
if [ "$METHOD" = "deb" ] && [ "$ARCH" = "riscv64" ]; then
  die "upstream publishes no riscv64 .deb; use --method tarball"
fi
if [ "$METHOD" = "tarball" ] && [ -z "$PREFIX" ]; then
  die "--prefix must not be empty"
fi

need() { command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"; }
need curl
need sha256sum
need tar

TMPDL="$(mktemp -d "${TMPDIR:-/tmp}/craft-anything-install.XXXXXX")"
cleanup() { rm -rf "$TMPDL"; }
trap cleanup EXIT

BASE_URL="https://github.com/${UPSTREAM_REPO}/releases/download/v${VERSION}"
if [ "$METHOD" = "deb" ]; then
  ASSET="craft-anything-${VERSION}-linux-${ARCH}.deb"
else
  ASSET="craft-anything-${VERSION}-linux-${ARCH}.tar.gz"
fi

fetch() {
  info "Downloading $1"
  curl -fsSL --retry 3 --proto '=https' -o "$TMPDL/$1" "$BASE_URL/$1" \
    || die "failed to download $BASE_URL/$1"
}

info "Craft Anything ${VERSION} (${METHOD}, linux-${ARCH})"
fetch "$ASSET"
fetch "SHA256SUMS.txt"

( cd "$TMPDL" && grep -E "^[0-9a-fA-F]{64}  ${ASSET//./\\.}\$" SHA256SUMS.txt > asset.sha256 ) \
  || die "no checksum for ${ASSET} in SHA256SUMS.txt"
[ -s "$TMPDL/asset.sha256" ] || die "no unique checksum for ${ASSET} in SHA256SUMS.txt"
( cd "$TMPDL" && sha256sum -c asset.sha256 --status ) \
  || die "SHA-256 checksum mismatch for ${ASSET}"
info "SHA-256 checksum OK"

if command -v gpg >/dev/null 2>&1; then
  fetch "SHA256SUMS.txt.asc"
  fetch "${ASSET}.asc"
  fetch "release-signing-key.asc"
  GNUPGHOME="$TMPDL/gnupg"
  export GNUPGHOME
  mkdir -m 700 "$GNUPGHOME"
  gpg --quiet --batch --import "$TMPDL/release-signing-key.asc" 2>/dev/null \
    || die "could not import the ArtCraft release signing key"

  verify_sig() { # $1 = file, $2 = detached signature
    local status
    status="$(gpg --batch --status-fd 1 --verify "$2" "$1" 2>/dev/null)" || return 1
    printf '%s\n' "$status" \
      | awk -v fpr="$SIGNING_KEY_FPR" '/^\[GNUPG:\] VALIDSIG/ { if ($NF == fpr) ok = 1 } END { exit ok ? 0 : 1 }'
  }

  verify_sig "$TMPDL/SHA256SUMS.txt" "$TMPDL/SHA256SUMS.txt.asc" \
    || die "bad signature on SHA256SUMS.txt"
  verify_sig "$TMPDL/$ASSET" "$TMPDL/${ASSET}.asc" \
    || die "bad signature on ${ASSET}"
  info "GPG signature OK (ArtCraft release signing key ${SIGNING_KEY_FPR})"
else
  info "gpg not installed; skipping signature verification (checksum verified)"
fi

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  command -v sudo >/dev/null 2>&1 || die "root privileges are required (sudo not found)"
  SUDO="sudo"
fi

if [ "$METHOD" = "deb" ]; then
  need apt-get
  info "Installing the .deb package with apt-get"
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y "$TMPDL/$ASSET"
else
  DEST="$PREFIX/lib/craft-anything"
  info "Unpacking tarball into $DEST"
  mkdir -p "$TMPDL/unpacked"
  tar -xzf "$TMPDL/$ASSET" -C "$TMPDL/unpacked"
  SRC="$TMPDL/unpacked/craft-anything-${VERSION}-linux-${ARCH}"
  [ -d "$SRC" ] || die "unexpected tarball layout (missing ${SRC##*/})"

  $SUDO mkdir -p "$PREFIX/bin" "$PREFIX/lib" "$PREFIX/share/applications" "$PREFIX/share/icons/hicolor"
  $SUDO rm -rf "$DEST.new" "$DEST.old"
  $SUDO mkdir -p "$DEST.new"
  $SUDO cp -a "$SRC/." "$DEST.new/"
  if [ -e "$DEST" ]; then $SUDO mv "$DEST" "$DEST.old"; fi
  $SUDO mv "$DEST.new" "$DEST"
  $SUDO rm -rf "$DEST.old"

  $SUDO ln -sfn "../lib/craft-anything/bin/craft-anything" "$PREFIX/bin/craft-anything"
  $SUDO ln -sfn "../lib/craft-anything/bin/craft-anything-cli" "$PREFIX/bin/craft-anything-cli"
  $SUDO cp -a "$DEST/share/icons/hicolor/." "$PREFIX/share/icons/hicolor/"

  DESKTOP="$PREFIX/share/applications/ai.storyteller.craft-anything.desktop"
  $SUDO install -m 0644 "$DEST/share/applications/ai.storyteller.craft-anything.desktop" "$DESKTOP"
  $SUDO sed -i \
    -e "s|^Exec=craft-anything|Exec=${PREFIX}/bin/craft-anything|" \
    -e "s|^TryExec=craft-anything|TryExec=${PREFIX}/bin/craft-anything|" \
    "$DESKTOP"

  if command -v update-desktop-database >/dev/null 2>&1; then
    $SUDO update-desktop-database -q "$PREFIX/share/applications" || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    $SUDO gtk-update-icon-cache -q -t -f "$PREFIX/share/icons/hicolor" || true
  fi
fi

if [ "$METHOD" = "tarball" ]; then
  CLI_BIN="${PREFIX}/bin/craft-anything-cli"
else
  CLI_BIN="$(command -v craft-anything-cli 2>/dev/null || true)"
  [ -n "$CLI_BIN" ] || CLI_BIN="/usr/bin/craft-anything-cli"
fi

info "Installed: $CLI_BIN"
"$CLI_BIN" --version

cat <<EOF

Craft Anything ${VERSION} is installed.

  Desktop app:   craft-anything
  CLI:           craft-anything-cli --version
  Install check: craft-anything-cli doctor
  Coding agents: craft-anything-cli setup --client <name>   (optional MCP + skill setup)

Building a project needs a signed-in coding agent (for example Claude Code);
inspecting files and websites works without one.
EOF

#!/usr/bin/env bash
# Finds the newest FFmpeg and OpenH264 releases and, when either is newer than
# versions.sh, rewrites versions.sh with the new versions and verified SHA-256.
# Prints a one-line summary of what changed (nothing when up to date).
set -euo pipefail
cd "$(dirname "$0")/.."
source ./versions.sh

latest_ffmpeg="$(curl -fsSL https://ffmpeg.org/releases/ |
  grep -oE 'ffmpeg-[0-9]+\.[0-9]+(\.[0-9]+)?\.tar\.xz"' | sed -E 's/^ffmpeg-//; s/\.tar\.xz"$//' |
  sort -uV | tail -1)"
latest_openh264="$(curl -fsSL https://api.github.com/repos/cisco/openh264/releases/latest |
  grep -oE '"tag_name": *"v[0-9.]+"' | grep -oE '[0-9][0-9.]*')"
if [ -z "$latest_ffmpeg" ] || [ -z "$latest_openh264" ]; then
  echo "could not read upstream versions" >&2
  exit 1
fi

newer() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" = "$1" ]; }
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
set_value() { # key value
  local file
  file="$(mktemp)"
  awk -v key="$1" -v value="$2" -F= '$1 == key { print key "=" value; next } { print }' versions.sh > "$file"
  mv "$file" versions.sh
}

changes=()
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if newer "$latest_ffmpeg" "$FFMPEG_VERSION"; then
  curl -fsSL -o "$tmp/ffmpeg.tar.xz" "https://ffmpeg.org/releases/ffmpeg-${latest_ffmpeg}.tar.xz"
  curl -fsSL -o "$tmp/ffmpeg.tar.xz.asc" "https://ffmpeg.org/releases/ffmpeg-${latest_ffmpeg}.tar.xz.asc"
  GNUPGHOME="$tmp/gnupg"
  export GNUPGHOME
  mkdir -m 700 "$GNUPGHOME"
  gpg --batch --quiet --import keys/ffmpeg-devel.asc
  gpg --batch --verify "$tmp/ffmpeg.tar.xz.asc" "$tmp/ffmpeg.tar.xz"
  set_value FFMPEG_VERSION "$latest_ffmpeg"
  set_value FFMPEG_SHA256 "$(sha256 "$tmp/ffmpeg.tar.xz")"
  changes+=("FFmpeg ${FFMPEG_VERSION} to ${latest_ffmpeg}")
fi

if newer "$latest_openh264" "$OPENH264_VERSION"; then
  curl -fsSL -o "$tmp/openh264.tar.gz" "https://github.com/cisco/openh264/archive/refs/tags/v${latest_openh264}.tar.gz"
  set_value OPENH264_VERSION "$latest_openh264"
  set_value OPENH264_SHA256 "$(sha256 "$tmp/openh264.tar.gz")"
  changes+=("OpenH264 ${OPENH264_VERSION} to ${latest_openh264}")
fi

if [ ${#changes[@]} -eq 2 ]; then
  echo "${changes[0]}, ${changes[1]}"
elif [ ${#changes[@]} -eq 1 ]; then
  echo "${changes[0]}"
fi

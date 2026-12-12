#!/usr/bin/env bash
# Downloads the pinned FFmpeg and OpenH264 sources into sources/ and checks SHA-256.
# FFmpeg's release tarball is also verified against the FFmpeg signing key.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./versions.sh
mkdir -p sources
cd sources

sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
fetch() { # url file sha256
  if [ ! -f "$2" ]; then curl -fsSL --retry 3 -o "$2.part" "$1" && mv "$2.part" "$2"; fi
  if [ "$(sha256 "$2")" != "$3" ]; then echo "checksum mismatch: $2" >&2; exit 1; fi
}

fetch "https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz" "ffmpeg-${FFMPEG_VERSION}.tar.xz" "$FFMPEG_SHA256"
fetch "https://github.com/cisco/openh264/archive/refs/tags/v${OPENH264_VERSION}.tar.gz" "openh264-${OPENH264_VERSION}.tar.gz" "$OPENH264_SHA256"

if command -v gpg >/dev/null; then
  curl -fsSL --retry 3 -o "ffmpeg-${FFMPEG_VERSION}.tar.xz.asc" "https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz.asc"
  GNUPGHOME="$(mktemp -d)"
  export GNUPGHOME
  gpg --batch --quiet --import ../keys/ffmpeg-devel.asc
  gpg --batch --verify "ffmpeg-${FFMPEG_VERSION}.tar.xz.asc" "ffmpeg-${FFMPEG_VERSION}.tar.xz"
fi

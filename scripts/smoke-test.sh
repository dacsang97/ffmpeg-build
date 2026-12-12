#!/usr/bin/env bash
# Proves a built pair runs, is LGPL, refuses network input and encodes a short
# H.264/AAC MP4 with the platform encoder (hardware attempt, then CPU fallback).
set -euo pipefail
bin="${1:?usage: scripts/smoke-test.sh <bin dir>}"
exe=""
case "$(uname -s)" in MINGW* | MSYS* | CYGWIN*) exe=".exe" ;; esac
ffmpeg="$bin/ffmpeg$exe"
ffprobe="$bin/ffprobe$exe"
out="$(mktemp -d)"

"$ffmpeg" -hide_banner -version | head -1
if "$ffmpeg" -hide_banner -buildconf | grep -qE -- '--enable-(gpl|nonfree)'; then
  echo "GPL or nonfree component enabled" >&2
  exit 1
fi
if "$ffmpeg" -hide_banner -protocols 2>/dev/null | grep -qE '^\s*(https?|tcp|tls|rtmp)$'; then
  echo "network protocol enabled" >&2
  exit 1
fi

case "$(uname -s)" in
  Darwin) attempts=("-c:v h264_videotoolbox -allow_sw 0" "-c:v h264_videotoolbox -require_sw 1") ;;
  Linux) attempts=("-c:v libopenh264") ;;
  *) attempts=("-c:v h264_mf -hw_encoding 1" "-c:v h264_mf -hw_encoding 0") ;;
esac

encoded=""
for attempt in "${attempts[@]}"; do
  # shellcheck disable=SC2086
  if "$ffmpeg" -nostdin -hide_banner -loglevel error -y \
    -f lavfi -i testsrc2=size=1280x720:rate=24 -f lavfi -i sine=sample_rate=24000 -t 3 \
    -vf "scale=1920:1080,fps=30000/1001,format=yuv420p" $attempt -profile:v main -b:v 8000000 \
    -c:a aac -ar 48000 -ac 2 -b:a 256000 -shortest -movflags +faststart "$out/smoke.mp4"; then
    encoded="$attempt"
    break
  fi
  echo "encoder attempt failed: $attempt"
done
[ -n "$encoded" ] || { echo "no H.264 encoder worked" >&2; exit 1; }
echo "encoded with: $encoded"
"$ffprobe" -v error -show_entries stream=codec_name,profile,width,height,r_frame_rate,sample_rate,channels -of compact "$out/smoke.mp4"
"$ffmpeg" -nostdin -v error -xerror -i "$out/smoke.mp4" -f null -
if "$ffprobe" -v error -protocol_whitelist file -i "https://example.com/a.mp4" 2>/dev/null; then
  echo "network input was opened" >&2
  exit 1
fi
echo "smoke test passed"

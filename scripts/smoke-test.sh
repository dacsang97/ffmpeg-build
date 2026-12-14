#!/usr/bin/env bash
# Proves a built pair runs, is LGPL, refuses network input and encodes a short
# H.264/AAC MP4 with the platform encoder (hardware attempt, then CPU fallback),
# from a generated source and from each still image format.
set -euo pipefail
bin="${1:?usage: scripts/smoke-test.sh <bin dir>}"
exe=""
case "$(uname -s)" in MINGW* | MSYS* | CYGWIN*) exe=".exe" ;; esac
ffmpeg="$bin/ffmpeg$exe"
ffprobe="$bin/ffprobe$exe"
out="$(mktemp -d)"
fixtures="$(cd "$(dirname "$0")/fixtures" && pwd)"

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
  Darwin) attempts=("-c:v h264_videotoolbox -profile:v main -allow_sw 0" "-c:v h264_videotoolbox -profile:v main -require_sw 1") ;;
  Linux) attempts=("-c:v libopenh264 -profile:v main") ;;
  # h264_mf takes the numeric profile: 77 is H.264 Main.
  *) attempts=("-c:v h264_mf -profile:v 77 -hw_encoding 1" "-c:v h264_mf -profile:v 77 -hw_encoding 0") ;;
esac

encoded=""
for attempt in "${attempts[@]}"; do
  # shellcheck disable=SC2086
  if "$ffmpeg" -nostdin -hide_banner -loglevel error -y \
    -f lavfi -i testsrc2=size=1280x720:rate=24 -f lavfi -i sine=sample_rate=24000 -t 3 \
    -vf "scale=1920:1080,fps=30000/1001,format=yuv420p" $attempt -b:v 8000000 \
    -c:a aac -ar 48000 -ac 2 -b:a 256000 -shortest -movflags +faststart "$out/smoke.mp4"; then
    encoded="$attempt"
    break
  fi
  echo "encoder attempt failed: $attempt"
done
[ -n "$encoded" ] || { echo "no H.264 encoder worked" >&2; exit 1; }
echo "encoded with: $encoded"
probe="$("$ffprobe" -v error -show_entries stream=codec_name,profile,width,height,r_frame_rate,sample_rate,channels -of compact "$out/smoke.mp4")"
echo "$probe"
for want in "codec_name=h264|profile=Main|width=1920|height=1080|r_frame_rate=30000/1001" "codec_name=aac|profile=LC|sample_rate=48000|channels=2"; do
  grep -qF "$want" <<<"$probe" || { echo "output does not match: $want" >&2; exit 1; }
done
"$ffmpeg" -nostdin -v error -xerror -i "$out/smoke.mp4" -f null -

# A still image is a one-frame input: held for two seconds it must come out as 60 frames.
for still in jpg png webp; do
  size="$("$ffprobe" -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$fixtures/still.$still")"
  [ "$size" = "320,180" ] || { echo "still.$still was read as: $size" >&2; exit 1; }
  # shellcheck disable=SC2086
  "$ffmpeg" -nostdin -hide_banner -loglevel error -y -i "$fixtures/still.$still" -f lavfi -i anullsrc=r=48000:cl=stereo \
    -filter_complex "[0:v:0]scale=1280:720,setsar=1,fps=30,tpad=stop=-1:stop_mode=clone,trim=end_frame=60,format=yuv420p[v];[1:a]atrim=end_sample=96000[a]" \
    -map "[v]" -map "[a]" $encoded -b:v 4000000 -c:a aac "$out/still-$still.mp4"
  frames="$("$ffprobe" -v error -select_streams v:0 -count_frames -show_entries stream=nb_read_frames -of csv=p=0 "$out/still-$still.mp4")"
  [ "$frames" = "60" ] || { echo "still.$still gave $frames frames, want 60" >&2; exit 1; }
  echo "still.$still: $size, $frames frames"
done
if "$ffprobe" -v error -protocol_whitelist file -i "https://example.com/a.mp4" 2>/dev/null; then
  echo "network input was opened" >&2
  exit 1
fi
echo "smoke test passed"

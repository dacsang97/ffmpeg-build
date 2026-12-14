#!/usr/bin/env bash
# Proves a built pair runs, is LGPL, refuses network input and encodes a short
# H.264/AAC MP4 with the platform encoder (hardware attempt, then CPU fallback),
# from a generated source and from each still image format, and runs an editor's look,
# fade and picture overlay.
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
# A clip look, a fade through black and a turned, faded picture shown on frames 10..50 only.
look="format=gbrp,colorchannelmixer=rr=0.6:rg=0.3:rb=0.1:gr=0.3:gg=0.6:gb=0.1:br=0.3:bg=0.3:bb=0.4"
look="$look,lutrgb=r='clip(val*1.1,0,255)':g='clip(val*1.1,0,255)':b='clip(val*1.1,0,255)',gblur=sigma=2,vignette=angle=0.6"
picture="format=rgba,scale=160:90,rotate=a=-0.2:ow=rotw(-0.2):oh=roth(-0.2):c=none,colorchannelmixer=aa=0.8"
picture="$picture,loop=loop=-1:size=1,setpts=N/30/TB,trim=end_frame=60,fade=t=in:start_frame=0:nb_frames=10:alpha=1"
# shellcheck disable=SC2086
"$ffmpeg" -nostdin -hide_banner -loglevel error -y -f lavfi -i testsrc2=size=1280x720:rate=30 -i "$fixtures/still.png" \
  -filter_complex "[0:v]trim=end_frame=60,$look,fade=t=in:start_frame=0:nb_frames=10,format=yuv420p[base];[1:v]$picture[pic];[base][pic]overlay=x=100:y=100:enable='between(n,10,50)':eof_action=pass,format=yuv420p[v]" \
  -map "[v]" $encoded -b:v 4000000 "$out/overlay.mp4"
frames="$("$ffprobe" -v error -select_streams v:0 -count_frames -show_entries stream=nb_read_frames -of csv=p=0 "$out/overlay.mp4")"
[ "$frames" = "60" ] || { echo "look and overlay gave $frames frames, want 60" >&2; exit 1; }
echo "look and overlay: $frames frames"
# A transition mixes two shots at a cut: 40 frames each, 20 frames of dissolve, 60 frames out,
# with the sound crossfaded over the same 20 frames.
# shellcheck disable=SC2086
"$ffmpeg" -nostdin -hide_banner -loglevel error -y \
  -f lavfi -i testsrc2=size=1280x720:rate=30 -f lavfi -i testsrc2=size=1280x720:rate=30 \
  -f lavfi -i sine=frequency=330:sample_rate=48000 -f lavfi -i sine=frequency=550:sample_rate=48000 \
  -filter_complex "[0:v]trim=end_frame=40,setpts=PTS-STARTPTS,format=yuv420p[a];[1:v]trim=end_frame=40,setpts=PTS-STARTPTS,format=yuv420p[b];[a][b]xfade=transition=dissolve:duration=0.666667:offset=0.666667[v];[2:a]atrim=end_sample=64000,asetpts=N/SR/TB[a1];[3:a]atrim=end_sample=64000,asetpts=N/SR/TB[a2];[a1][a2]acrossfade=d=0.666667:c1=tri:c2=tri[ac]" \
  -map "[v]" -map "[ac]" $encoded -b:v 4000000 -c:a aac "$out/transition.mp4"
frames="$("$ffprobe" -v error -select_streams v:0 -count_frames -show_entries stream=nb_read_frames -of csv=p=0 "$out/transition.mp4")"
[ "$frames" = "60" ] || { echo "transition gave $frames frames, want 60" >&2; exit 1; }
streams="$("$ffprobe" -v error -show_entries stream=codec_type -of csv=p=0 "$out/transition.mp4" | tr -d '\r')"
for want in audio video; do
  grep -qx "$want" <<<"$streams" || { echo "transition streams: $streams" >&2; exit 1; }
done
echo "transition: $frames frames"
# A join that mixes a plain cut and a transition: two shots concatenated, then a wipe into a
# third. Concat's timestamps go back on the frame grid before xfade reads them.
# shellcheck disable=SC2086
"$ffmpeg" -nostdin -hide_banner -loglevel error -y \
  -f lavfi -i testsrc2=size=1280x720:rate=30 -f lavfi -i testsrc2=size=1280x720:rate=30 \
  -f lavfi -i testsrc2=size=1280x720:rate=30 -f lavfi -i sine=frequency=440:sample_rate=48000 \
  -filter_complex "[0:v]trim=end_frame=20,setpts=PTS-STARTPTS[a];[1:v]trim=end_frame=20,setpts=PTS-STARTPTS[b];[2:v]trim=end_frame=40,setpts=PTS-STARTPTS,format=yuv420p[c];[a][b]concat=n=2:v=1:a=0,settb=1/30,setpts=N[ab];[ab][c]xfade=transition=wipeleft:duration=0.666667:offset=0.666667[v];[3:a]atrim=end_sample=96000,asetpts=N/SR/TB[ac]" \
  -map "[v]" -map "[ac]" $encoded -b:v 4000000 -c:a aac "$out/join.mp4"
frames="$("$ffprobe" -v error -select_streams v:0 -count_frames -show_entries stream=nb_read_frames -of csv=p=0 "$out/join.mp4")"
[ "$frames" = "60" ] || { echo "cut then transition gave $frames frames, want 60" >&2; exit 1; }
echo "cut then transition: $frames frames"
# A finish: dancing grain, scan lines and a warm leak blended over the picture.
# shellcheck disable=SC2086
"$ffmpeg" -nostdin -hide_banner -loglevel error -y -f lavfi -i testsrc2=size=1280x720:rate=30 -f lavfi -i sine=sample_rate=48000 \
  -filter_complex "[0:v]trim=end_frame=60,setpts=PTS-STARTPTS,format=yuv420p[base];gradients=size=1280x720:rate=30:c0=0xffd9a0@0.35:c1=black@0:speed=0[leak];[base]noise=alls=20:allf=t+u,drawgrid=width=iw:height=4:thickness=1:color=black@0.25[grained];[grained][leak]blend=all_mode=screen:shortest=1,format=yuv420p[v];[1:a]atrim=end_sample=96000,asetpts=N/SR/TB[a]" \
  -map "[v]" -map "[a]" $encoded -b:v 4000000 -c:a aac "$out/finish.mp4"
frames="$("$ffprobe" -v error -select_streams v:0 -count_frames -show_entries stream=nb_read_frames -of csv=p=0 "$out/finish.mp4")"
[ "$frames" = "60" ] || { echo "finish gave $frames frames, want 60" >&2; exit 1; }
echo "finish: $frames frames"
if "$ffprobe" -v error -protocol_whitelist file -i "https://example.com/a.mp4" 2>/dev/null; then
  echo "network input was opened" >&2
  exit 1
fi
echo "smoke test passed"

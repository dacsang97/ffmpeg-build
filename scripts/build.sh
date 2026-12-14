#!/usr/bin/env bash
# Builds a minimal LGPL-2.1-or-later FFmpeg + FFprobe for one platform:
#   darwin-arm64   native on Apple Silicon, H.264 through VideoToolbox
#   windows-amd64  cross-compiled with mingw-w64, H.264 through Media Foundation
#   linux-amd64    native, H.264 through a static OpenH264 (BSD-2-Clause)
#   linux-arm64    native, same as linux-amd64
# No GPL or nonfree code, no network protocols, only the components a local
# video editor needs. Output: dist/ffmpeg-<version>-<platform>.{tar.xz,zip}
set -euo pipefail
platform="${1:?usage: scripts/build.sh <darwin-arm64|windows-amd64|linux-amd64|linux-arm64>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
source "$root/versions.sh"
jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"
work="$root/build/$platform"
prefix="$work/prefix"
name="ffmpeg-${FFMPEG_VERSION}-${platform}"
stage="$work/$name"
rm -rf "$work" && mkdir -p "$prefix" "$stage/bin" "$root/dist"

"$root/scripts/fetch-sources.sh"
tar -xf "$root/sources/ffmpeg-${FFMPEG_VERSION}.tar.xz" -C "$work"

join() { local IFS=,; echo "$*"; }
# An editor's clip looks (colour matrix, brightness/contrast curve, blur, vignette), fades through
# black, still pictures laid over the video (looped, faded, turned), transitions that mix two shots
# at a cut (picture and sound together), and a finish laid over the picture (grain, scan lines, a
# blended light leak) need the last filter row.
# Still images (JPEG, PNG, WebP) are read as one-frame inputs; PNG needs zlib on every platform.
decoders=(h264 hevc mpeg4 mpeg2video mjpeg prores vp8 vp9 png webp aac aac_latm mp3 mp3float alac flac vorbis opus
  pcm_s16le pcm_s16be pcm_s24le pcm_s32le pcm_f32le pcm_f64le pcm_u8 wrapped_avframe)
encoders=(aac wrapped_avframe pcm_s16le)
demuxers=(mov matroska mp3 wav flac ogg aac image2 image_jpeg_pipe image_png_pipe image_webp_pipe)
muxers=(mp4 mov null hash)
parsers=(h264 hevc mpeg4video mpegvideo mjpeg png webp vp8 vp9 aac aac_latm mpegaudio flac opus vorbis)
bsfs=(h264_mp4toannexb hevc_mp4toannexb aac_adtstoasc extract_extradata vp9_superframe_split)
filters=(buffer buffersink abuffer abuffersink null anull copy acopy format aformat scale crop pad setsar setdar
  fps tpad trim atrim setpts asetpts concat aresample volume apad anullsrc amix alimiter afade adelay aloop
  transpose hflip vflip rotate split asplit testsrc2 sine
  overlay loop fade colorchannelmixer lutrgb gblur vignette xfade acrossfade settb noise drawgrid gradients blend)
protocols=(file pipe)
common=(
  --disable-everything --disable-autodetect --disable-network --disable-doc --disable-debug
  --disable-ffplay --disable-gpl --disable-nonfree --enable-static --disable-shared
  --enable-avcodec --enable-avformat --enable-avfilter --enable-swscale --enable-swresample
  --enable-indev=lavfi --enable-zlib
  --enable-decoder="$(join "${decoders[@]}")" --enable-demuxer="$(join "${demuxers[@]}")"
  --enable-muxer="$(join "${muxers[@]}")" --enable-parser="$(join "${parsers[@]}")"
  --enable-bsf="$(join "${bsfs[@]}")" --enable-filter="$(join "${filters[@]}")"
  --enable-protocol="$(join "${protocols[@]}")"
)

build_openh264() { # extra make args...
  tar -xzf "$root/sources/openh264-${OPENH264_VERSION}.tar.gz" -C "$work"
  make -C "$work/openh264-${OPENH264_VERSION}" -j"$jobs" PREFIX="$prefix" "$@" install-static
}

case "$platform" in
  darwin-arm64)
    encoders+=(h264_videotoolbox)
    extra=(--enable-videotoolbox --enable-audiotoolbox --arch=arm64
      --extra-cflags="-mmacosx-version-min=${MACOS_MIN_VERSION}" --extra-ldflags="-mmacosx-version-min=${MACOS_MIN_VERSION}")
    exe=""
    ;;
  windows-amd64)
    encoders+=(h264_mf)
    extra=(--target-os=mingw32 --arch=x86_64 --cross-prefix=x86_64-w64-mingw32- --enable-mediafoundation
      --enable-w32threads --extra-ldflags="-static -static-libgcc")
    exe=".exe"
    ;;
  linux-amd64 | linux-arm64)
    build_openh264 USE_ASM=No
    # Link zlib from its static archive (zlib1g-dev), found before the shared one through -L$prefix/lib.
    cp "$(${CC:-gcc} -print-file-name=libz.a)" "$prefix/lib/libz.a"
    encoders+=(libopenh264)
    export PKG_CONFIG_PATH="$prefix/lib/pkgconfig:$prefix/lib64/pkgconfig"
    extra=(--enable-libopenh264 --enable-pthreads --pkg-config-flags=--static
      --extra-cflags="-I$prefix/include" --extra-ldflags="-L$prefix/lib -static-libgcc -static-libstdc++"
      --extra-libs="-lstdc++ -lm -lpthread")
    exe=""
    ;;
  *) echo "unsupported platform: $platform" >&2; exit 2 ;;
esac

src="$work/ffmpeg-${FFMPEG_VERSION}"
configure_args=("${common[@]}" --enable-encoder="$(join "${encoders[@]}")" "${extra[@]}" --prefix="$prefix")
(cd "$src" && ./configure "${configure_args[@]}")
make -C "$src" -j"$jobs"
cp "$src/ffmpeg$exe" "$src/ffprobe$exe" "$stage/bin/"
case "$platform" in
  windows-amd64) x86_64-w64-mingw32-strip "$stage/bin/"*.exe ;;
  darwin-arm64) strip -x "$stage/bin/ffmpeg" "$stage/bin/ffprobe" ;;
  *) strip "$stage/bin/ffmpeg" "$stage/bin/ffprobe" ;;
esac

# License notices travel with the binaries.
mkdir -p "$stage/licenses"
cp "$src/COPYING.LGPLv2.1" "$stage/licenses/FFmpeg-COPYING.LGPLv2.1"
cp "$src/LICENSE.md" "$stage/licenses/FFmpeg-LICENSE.md"
if [ -d "$work/openh264-${OPENH264_VERSION}" ]; then
  cp "$work/openh264-${OPENH264_VERSION}/LICENSE" "$stage/licenses/OpenH264-LICENSE"
fi
cat > "$stage/BUILD-INFO.txt" <<INFO
FFmpeg ${FFMPEG_VERSION} (LGPL-2.1-or-later), recipe release $(cat "$root/version.txt"), platform ${platform}
Source: https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz sha256 ${FFMPEG_SHA256}
$( [ -d "$work/openh264-${OPENH264_VERSION}" ] && echo "OpenH264 ${OPENH264_VERSION} (BSD-2-Clause): https://github.com/cisco/openh264/archive/refs/tags/v${OPENH264_VERSION}.tar.gz sha256 ${OPENH264_SHA256}" )
Recipe: https://github.com/dacsang97/ffmpeg-build (scripts/build.sh)
Configure: ${configure_args[*]//$prefix/<prefix>}
INFO

cd "$work"
if [ "$platform" = windows-amd64 ]; then
  rm -f "$root/dist/$name.zip" && zip -qr -X "$root/dist/$name.zip" "$name"
else
  tar -cJf "$root/dist/$name.tar.xz" "$name"
fi
ls -l "$stage/bin"
echo "built $name"

# ffmpeg-build

Reproducible, minimal **LGPL-2.1-or-later** builds of FFmpeg and FFprobe for a local
video editor: trim, crop, scale, pad, frame-rate conversion, concat, transitions that mix
two shots and crossfade their sound at a cut, a finish laid over the picture (film grain,
scan lines, a light leak), audio resample and mix, still images (JPEG, PNG, WebP) as
one-frame inputs, H.264/AAC MP4 output.

| Platform | Built on | H.264 encoder |
|---|---|---|
| `darwin-arm64` | macOS 15 runner | VideoToolbox (hardware, Apple software fallback) |
| `windows-amd64` | Ubuntu + mingw-w64 (smoke-tested on Windows) | Media Foundation (hardware MFT, Microsoft software MFT fallback) |
| `linux-amd64`, `linux-arm64` | Ubuntu 22.04 runners | OpenH264 2.7.0, static, built from source |

Not included: GPL (libx264), nonfree code, network protocols, playlist demuxers (`hls`,
`concat`), devices other than `lavfi`.

## Build

```sh
scripts/build.sh darwin-arm64   # or windows-amd64, linux-amd64, linux-arm64
scripts/smoke-test.sh build/darwin-arm64/ffmpeg-*/bin
```

`versions.sh` pins the FFmpeg and OpenH264 versions and their SHA-256. The FFmpeg tarball
is also checked against the FFmpeg release key in `keys/`. Archives land in `dist/`.

## Releases

Releases are cut by [Release Please](https://github.com/googleapis/release-please) from
conventional commits on `main`:

1. Every push and PR builds and smoke-tests all four platforms (Windows binaries are run on
   a Windows runner).
2. Release Please keeps a release PR open with the next version and changelog. Merging it
   tags `vX.Y.Z`, and the same workflow run uploads the archives
   (`ffmpeg-<ffmpeg version>-<platform>.tar.xz|zip`), the source tarballs and `SHA256SUMS`.
3. Every Monday `update-sources` checks ffmpeg.org and OpenH264 releases. When there is a
   newer version it verifies the tarball (signature for FFmpeg, SHA-256 for both), opens a
   `feat(deps): update …` PR that bumps `versions.sh` and runs the build on it. Merge it when
   green, then merge the release PR.

Consumers pin a release URL together with its SHA-256 from `SHA256SUMS`.

## Licenses

The FFmpeg binaries are LGPL-2.1-or-later; the corresponding source is the attached
`ffmpeg-<version>.tar.xz` plus `scripts/build.sh`. OpenH264 is BSD-2-Clause; note that
H.264 patent licensing is not covered for OpenH264 built from source. The build scripts in
this repository are MIT licensed.

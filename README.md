# ffmpeg-build

Reproducible, minimal **LGPL-2.1-or-later** builds of FFmpeg and FFprobe for a local
video editor: trim, crop, scale, pad, frame-rate conversion, concat, audio resample and
mix, H.264/AAC MP4 output.

| Platform | Built on | H.264 encoder |
|---|---|---|
| `darwin-arm64` | macOS 14 runner | VideoToolbox (hardware, Apple software fallback) |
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

## Release

Push a tag `v<ffmpeg version>-<revision>` (for example `v9.1-1`). The workflow builds all
four platforms, smoke-tests each (Windows on a Windows runner) and publishes the archives,
the source tarballs and `SHA256SUMS` as a GitHub release.

## Licenses

The FFmpeg binaries are LGPL-2.1-or-later; the corresponding source is the attached
`ffmpeg-<version>.tar.xz` plus `scripts/build.sh`. OpenH264 is BSD-2-Clause; note that
H.264 patent licensing is not covered for OpenH264 built from source. The build scripts in
this repository are MIT licensed.

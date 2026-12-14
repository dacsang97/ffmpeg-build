# Changelog

## [1.4.0](https://github.com/dacsang97/ffmpeg-build/compare/v1.3.0...v1.4.0) (2026-12-14)


### Features

* add the finish filters (noise, drawgrid, gradients, blend) ([#8](https://github.com/dacsang97/ffmpeg-build/issues/8)) ([4d9e9d5](https://github.com/dacsang97/ffmpeg-build/commit/4d9e9d597a1ed7d855087d779791f56955572b4a))

## [1.3.0](https://github.com/dacsang97/ffmpeg-build/compare/v1.2.0...v1.3.0) (2026-12-14)


### Features

* add the transitions filters (xfade, acrossfade) ([#6](https://github.com/dacsang97/ffmpeg-build/issues/6)) ([5178ac6](https://github.com/dacsang97/ffmpeg-build/commit/5178ac644702f7cbf5e18c0888fdc50ba7a5209a))

## [1.2.0](https://github.com/dacsang97/ffmpeg-build/compare/v1.1.0...v1.2.0) (2026-12-14)


### Features

* add the filters for clip looks, fades and picture overlays ([#4](https://github.com/dacsang97/ffmpeg-build/issues/4)) ([f86a23a](https://github.com/dacsang97/ffmpeg-build/commit/f86a23aa93daf41c8384c1ab5fb19578047b6854))

## [1.1.0](https://github.com/dacsang97/ffmpeg-build/compare/v1.0.0...v1.1.0) (2026-12-14)


### Features

* read still images (JPEG, PNG, WebP) as one-frame inputs ([#2](https://github.com/dacsang97/ffmpeg-build/issues/2)) ([fedc2b3](https://github.com/dacsang97/ffmpeg-build/commit/fedc2b399b4f5a884d04074b59e9356311b76504))

## 1.0.0 (2026-12-12)


### Features

* build minimal LGPL FFmpeg for macOS arm64, Windows x64 and Linux ([43dec1a](https://github.com/dacsang97/ffmpeg-build/commit/43dec1ada955bc9960feab03452aa534e9f170ab))
* release with Release Please and check upstream sources weekly ([ebc0f32](https://github.com/dacsang97/ffmpeg-build/commit/ebc0f32b64282800fdea26e1886196de15b9f2e5))


### Bug Fixes

* build macOS on the supported macos-15 runner ([5e13d8e](https://github.com/dacsang97/ffmpeg-build/commit/5e13d8eed90761e192d50e230c301dfd7869ed2e))
* extract the Windows archive with 7z on the Windows runner ([4c9aaf6](https://github.com/dacsang97/ffmpeg-build/commit/4c9aaf60b7d253d39b5871e38bb634b0c68203bc))
* pass the numeric Main profile to h264_mf and check the encoded profile ([d07aa44](https://github.com/dacsang97/ffmpeg-build/commit/d07aa445867ba59806c3bba4f7d4ed93e1f6f9c7))

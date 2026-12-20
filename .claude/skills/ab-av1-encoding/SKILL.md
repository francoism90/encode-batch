---
name: ab-av1-encoding
description: Work on the encode-batch script in this repo, and debug its runs. Use when changing encode-batch, adding an option or encoder to it, or when an encode-batch run hangs, keeps retrying, skips files or fails. For ab-av1 itself (flags, encoders, search behaviour), also use the ab-av1 skill.
---

# encode-batch

For work on encode-batch, run ab-av1, ffmpeg and ffprobe directly. The ffmpeg-skill rule "never run raw ffmpeg/ffprobe" covers its editing tools, not this script. ab-av1 details live in the `ab-av1` skill.

## Setup

- encode-batch runs in the `encode` distrobox (Arch, ffmpeg 9.1, ab-av1 0.12) and re-enters it when started on the host. Run tools there: `distrobox enter -T encode -- bash -c '...'`.
- The host has its own ffmpeg (9.0), without ab-av1. Don't compare results across the two.

## What the script does

- **Encoder setup:** `-g nvidia` uses hevc_nvenc at preset p6 with spatial and temporal AQ and CUDA decode. `-g amd` uses hevc_vaapi on the first AMD render node (or `ENCODE_VAAPI_DEVICE`), with CPU decode and `hwupload`. `-g cpu` uses libsvtav1 at preset 6. All encode 10-bit and scale down to at most 1080p.
- **Web mode:** `-w` sets a keyframe every 2 s (in frames, rounded up) for HLS/DASH players such as stry, which cut segments of at least 6 s on keyframes. After the encode, an ffmpeg pass turns audio other than AAC, MP3, Opus and FLAC into Opus.
- **Skips:** HEVC, AV1 and VP9 sources of 1080p or less are skipped unless `--force` is set. Failed files are listed in `DIR/.encode-failed` and skipped unless `--retry` is set.
- **Frame rate:** when `avg_frame_rate` is over 1.5× `r_frame_rate`, it passes a scaled `--sample-duration` and `--keyint` in frames. See "Samples are far too long" in the ab-av1 troubleshooting reference.
- **Output names:** go to `DIR/out/NAME.mkv`. When two sources share a name (`clip.mp4`, `clip.mkv`), the extension is kept: `clip.mp4.mkv`.
- **Temp files:** samples go in a `mktemp -d` folder that is removed on exit.
- **Streams:** every audio, subtitle and attachment stream, the chapters and the tags are kept. MP4 text subtitles (`mov_text`) become SRT. The 1080p scale runs on the main video only (`--enc filter:v:0=...` plus `--reference-vfilter`), because `--vfilter` would also hit cover art and fail.
- **Size limit:** `-p N` skips encodes over N% of the source (default 80). `-a` sets it to 1000%, for files that must become playable even if they grow. The log then says "grew".

## Test a change

Use short generated clips, not real files:

```sh
mkdir -p test
ffmpeg -f lavfi -i testsrc=size=1280x720:rate=30 -t 2 -c:v libx264 test/clip.mp4
# Wrong avg_frame_rate (1000/1), like WMV remuxed to MKV:
ffmpeg -f lavfi -i testsrc=size=1280x720:rate=30000/1001 -t 30 -c:v wmv2 test/clip.asf
ffmpeg -i test/clip.asf -c copy -r 1000 test/bad.mkv
./encode-batch -n test        # dry run
./encode-batch -g cpu -s 1 test
```

Check `test/encode.log` and `test/out/`, and that no `/tmp/encode-batch.*` folder is left behind. Run `bash -n encode-batch` after every edit.

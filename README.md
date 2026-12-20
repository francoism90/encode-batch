# encode-batch

Encode every video in a folder with [ab-av1](https://github.com/alexheretic/ab-av1) to a VMAF target, at most 1080p by default (`--max-height`). ab-av1 finds the lowest quality setting that still meets the target on short samples, then encodes the whole file with it.

Use it to:

- **Archive** a collection at a fraction of its size, with every audio track, subtitle, attachment, chapter and tag kept. Originals are never touched.
- **Prepare videos for streaming** in [stry](https://github.com/francoism90/stry) or another HLS/DASH player. `--web` sets a keyframe every 2 s and converts audio browsers can't play to Opus. Add `--allow-larger` when a playable file matters more than a smaller one.

## Encoders

| `--gpu` | Encoder | Notes |
|---|---|---|
| `nvidia` (default) | `hevc_nvenc` | 10-bit HEVC with spatial and temporal AQ, CUDA decode. |
| `amd` | `hevc_vaapi` | 10-bit HEVC through VAAPI. Decodes on the CPU, so any source works. Picks the first AMD render node, or set `ENCODE_VAAPI_DEVICE`. |
| `cpu` | `libsvtav1` | 10-bit AV1 at preset 6. Smallest files, slowest. |

## Setup

encode-batch runs inside a distrobox (default name `encode`, set `ENCODE_BOX` to change it) with ffmpeg and ab-av1, and re-enters it when started on the host.

```sh
ln -s "$PWD/encode-batch" ~/.local/bin/encode-batch
encode-batch --dry-run ~/Videos/Encode
encode-batch ~/Videos/Encode
encode-batch --gpu amd --web --allow-larger ~/Videos/Stream
```

Output goes to `DIR/out` as MKV, the log to `DIR/encode.log`. Run `encode-batch --help` for all options.

## What it handles

- **Skips:** HEVC, AV1 and VP9 sources no taller than `--max-height` are skipped, since re-encoding them rarely saves space. Use `--force` to encode them anyway. Encodes over 80% of the source size are skipped too; change that with `--percent`.
- **Wrong frame rates:** some files, such as WMV remuxed to MKV, report 1000 fps. ab-av1 would then cut samples many times too long, so encode-batch corrects the sample length and keyframe interval.
- **Subtitles:** MP4 text subtitles are converted to SRT, because MKV can't hold them.

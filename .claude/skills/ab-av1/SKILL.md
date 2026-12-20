---
name: ab-av1
description: Use ab-av1 (alexheretic/ab-av1, v0.12) to find the CRF that hits a VMAF or XPSNR target and encode with it. Covers auto-encode, crf-search, sample-encode, encode, vmaf and xpsnr, encoder-specific CRF mapping (libsvtav1, libx265, hevc_nvenc, QSV, VAAPI), sampling, caching, JSON output and debugging. Use this whenever a command, script or question involves ab-av1, a CRF search, "min-vmaf", "max-encoded-percent", or a search that is slow, keeps retrying CRF values or fails with "Failed to find a suitable crf", even if ab-av1 is not named.
---

# ab-av1

ab-av1 wraps ffmpeg to find the lowest-quality CRF that still meets a quality target, using short samples instead of full encodes. It then encodes the whole file with that CRF.

Before you rely on a flag, check it against the installed version: `ab-av1 --version` and `ab-av1 <command> --help`. This skill matches 0.12.0. Where the help text and the source disagree (see `references/encoders.md`), the source wins.

## Commands

| Command | Use it to |
|---|---|
| `auto-encode` | Search for the CRF, then encode the full file. The normal entry point. |
| `crf-search` | Only search. Prints the best CRF, score, predicted size and time. |
| `sample-encode` | Score one fixed CRF on samples. Fast way to test flags or debug. |
| `encode` | Encode with a CRF you already know. No scoring. |
| `vmaf` / `xpsnr` | Score a finished encode against its source. |

## How a search works

1. Probe the input: duration, frame rate, resolution, pixel format.
2. Pick samples: `--samples N`, or the duration divided by `--sample-every` (default 12m), at least `--min-samples`. Each sample is `--sample-duration` long (default 20s). If all samples together cover 85% or more of the input, it encodes the whole input once instead.
3. Cut each sample with `-ss` before `-i` and `-c:v copy`, so it starts on a keyframe. The length is in frames: sample duration × the probed frame rate.
4. Encode each sample at a CRF, then score it against the cut sample (VMAF by default). Results are cached by sample and settings.
5. Run an interpolated binary search between `--min-crf` and `--max-crf`. It accepts a CRF once the score is within the tolerance above the target. The tolerance starts at 0.1 and doubles as the search goes on. `--thorough` fixes it at 0.05; `--score-tolerance` sets it.
6. A CRF must meet both `--min-vmaf` (default 95) and `--max-encoded-percent` (default 80). If none does, the search exits non-zero with `Failed to find a suitable crf`.

Each attempt costs samples × (encode + score). The score step usually dominates: libvmaf runs on the CPU, and ab-av1 upscales video below 1728x972 to 1080p for the 1k model.

## Common commands

```sh
# Search and encode with SVT-AV1
ab-av1 auto-encode -i in.mkv -o out.mkv --preset 6 --min-vmaf 95

# NVIDIA HEVC; CRF becomes -cq
ab-av1 auto-encode -i in.mkv -o out.mkv -e hevc_nvenc --preset p6 \
  --enc spatial-aq=1 --enc-input hwaccel=cuda --pix-format yuv420p10le

# Score one CRF and print the ffmpeg commands
RUST_LOG=ab_av1=debug ab-av1 sample-encode -i in.mkv --crf 30 --samples 1 --cache false

# Machine-readable search results
ab-av1 crf-search -i in.mkv --min-vmaf 95 --stdout-format json
```

Pass extra encoder options with `--enc key=value` (output options) and `--enc-input key=value` (input options, such as `hwaccel=cuda`). For SVT-AV1 parameters, use `--svt key=value`. `--vfilter` applies to the encode and to the VMAF reference, so scaling or cropping is scored fairly. Use `--reference-vfilter` to change only the reference.

## Debugging

Start with these, in order:

1. `RUST_LOG=ab_av1=debug` prints every ffmpeg command. `-v` prints each CRF result, `-vv` each sample.
2. Run `scripts/probe.sh FILE` from this skill. It prints the frame rates, duration and expected sample length, and warns when the reported frame rate looks wrong.
3. Run one `sample-encode` at a middle CRF with `--samples 1 --cache false`, and time it.

`references/troubleshooting.md` covers slow searches, failed searches, VMAF errors and hardware encoder problems. Read it whenever a run hangs, retries a lot or fails.

## References

| File | Read when |
|---|---|
| `references/flags.md` | You need a flag, its default or which command takes it. |
| `references/encoders.md` | Choosing an encoder, or its CRF option, range, step or preset. |
| `references/troubleshooting.md` | A search is slow, fails, or gives odd scores or sizes. |
| `references/json-output.md` | Parsing `--stdout-format json` in a script. |

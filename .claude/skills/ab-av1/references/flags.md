# ab-av1 0.12 flags

Columns: **A** auto-encode, **C** crf-search, **S** sample-encode, **E** encode. `vmaf` and `xpsnr` are listed at the end.

## Input and encoder

| Flag | A C S E | Default and notes |
|---|---|---|
| `-i, --input` | ✓ ✓ ✓ ✓ | Required. |
| `-e, --encoder` | ✓ ✓ ✓ ✓ | `libsvtav1`. Any ffmpeg video encoder. |
| `--preset` | ✓ ✓ ✓ ✓ | SVT-AV1 default 8. Becomes `-cpu-used` for libaom-av1 and libvpx-vp9, `-speed` for librav1e, `-preset` otherwise. Words like `slow` or `p6` work where the encoder takes them. |
| `--pix-format` | ✓ ✓ ✓ ✓ | Only `yuv420p`, `yuv420p10le`, `yuv422p10le`, `yuv444p10le`. libsvtav1, libaom-av1 and librav1e default to `yuv420p10le`. |
| `--keyint` | ✓ ✓ ✓ ✓ | Frames (`300`) or a duration (`10s`). 10s when the input is over 3 minutes. A duration becomes frames using the probed frame rate. |
| `--scd` | ✓ ✓ ✓ ✓ | SVT-AV1 scene change detection. On with the default keyint and inputs over 3 minutes. |
| `--svt key=value` | ✓ ✓ ✓ ✓ | Extra SVT-AV1 parameters. Repeatable. |
| `--enc key=value` | ✓ ✓ ✓ ✓ | Extra ffmpeg output options: `--enc spatial-aq=1` becomes `-spatial-aq 1`. Repeatable. |
| `--enc-input key=value` | ✓ ✓ ✓ ✓ | Extra ffmpeg input options, such as `hwaccel=cuda`. VAAPI and Vulkan encoders get hwaccel defaults; set `hwaccel=none --enc-input hwaccel_output_format=none` to drop them. |
| `--vfilter` | ✓ ✓ ✓ ✓ | Filter for the encode, also applied to the VMAF and XPSNR reference. Becomes `-vf`, so it hits every video stream, cover art included. For files with cover art, use `--enc filter:v:0=...` plus `--reference-vfilter`. |
| `--crf` | . . ✓ ✓ | Required for sample-encode and encode. |

## Search

| Flag | A C S E | Default and notes |
|---|---|---|
| `--min-vmaf` | ✓ ✓ . . | 95. |
| `--min-xpsnr` | ✓ ✓ . . | Uses XPSNR instead of VMAF. |
| `--max-encoded-percent` | ✓ ✓ . . | 80. Predicted size as a percentage of the input. |
| `--min-crf` / `--max-crf` | ✓ ✓ . . | Per encoder, see `encoders.md`. |
| `--crf-increment` | ✓ ✓ . . | Per encoder, see `encoders.md`. |
| `--thorough` | ✓ ✓ . . | Same as `--score-tolerance 0.05`. Slower, closer to the target. |
| `--score-tolerance` | ✓ ✓ . . | Fixed tolerance above the target. Without it, starts at 0.1 and doubles. |
| `--high-crf-means-hq` | ✓ ✓ . . | For encoders where a higher value means higher quality. On by default for hevc_videotoolbox. |

## Samples and cache

| Flag | A C S E | Default and notes |
|---|---|---|
| `--samples` | ✓ ✓ ✓ . | Fixed sample count. Overrides `--sample-every`. |
| `--sample-every` | ✓ ✓ ✓ . | 12m: one sample per 12 minutes of input, rounded up. |
| `--min-samples` | ✓ ✓ ✓ . | Lower bound on the count. |
| `--sample-duration` | ✓ ✓ ✓ . | 20s. Turned into frames with the probed frame rate. Accepts `599ms`. |
| `--cache` | ✓ ✓ ✓ . | true. Env `AB_AV1_CACHE`. Stored in `~/.cache/ab-av1/sample-encode-cache`. |
| `--keep` | ✓ ✓ ✓ . | Keep sample files after exit. |
| `--temp-dir` | ✓ ✓ ✓ . | Current directory. Env `AB_AV1_TEMP_DIR`. Samples go in a `.ab-av1-*` folder. |

## Scoring

| Flag | A C S E | Default and notes |
|---|---|---|
| `--vmaf key=value` | ✓ ✓ ✓ . | libvmaf options, such as `n_subsample=4`. `n_threads` defaults to all threads. |
| `--vmaf-scale` | ✓ ✓ ✓ . | `auto`: below 1728x972, upscale to 1080p (1k model); above 2560x1440, use the 4k model and upscale below 3456x1944. Also `none` or `WxH`. |
| `--vmaf-fps` | ✓ ✓ ✓ . | Frame rate override for both streams. 25 for v0 models, unset for v1. |
| `--reference-vfilter` | ✓ ✓ ✓ . | Overrides `--vfilter` for the reference only. |
| `--xpsnr` | . . ✓ . | Score with XPSNR instead of VMAF. |
| `--and-vmaf` | ✓ ✓ ✓ . | Also compute VMAF when XPSNR is used. |
| `--xpsnr-fps` | ✓ ✓ ✓ . | 60. |
| `--xpsnr-pix-format` | ✓ ✓ ✓ . | Inferred from the sources. |

## Output

| Flag | A C S E | Default and notes |
|---|---|---|
| `-o, --output` | ✓ . . ✓ | `in.mkv` becomes `in.av1.mkv`. |
| `--acodec` | ✓ . . ✓ | `copy`. If audio must be re-encoded, libopus. |
| `--downmix-to-stereo` | ✓ . . ✓ | Only for inputs with more than 3 channels. |
| `--video-only` | ✓ . . ✓ | Drop every stream except the main video. |
| `--overwrite-input` | ✓ . . ✓ | Off. Refuses to overwrite the input without it. |
| `--verify` | ✓ . . ✓ | Both checks below. A failed check leaves no output file. |
| `--verify-decode` | ✓ . . ✓ | Decodes the result in full. Costs one extra decode. |
| `--verify-duration` | ✓ . . ✓ | Duration within 2s of the input. Don't use it when trimming with `--enc` or `--vfilter`. |
| `--fail-fast` | ✓ . . ✓ | ffmpeg `-xerror`: stop at the first error. Final encode only, not samples. |
| `--stdout-format` | . ✓ ✓ . | `human` or `json`, see `json-output.md`. |
| `-v` / `-q` | ✓ ✓ ✓ ✓ | Repeatable. `-v` prints each CRF result, `-vv` each sample. |

## vmaf and xpsnr

`ab-av1 vmaf --reference REF --distorted DIST` takes `--vmaf`, `--vmaf-scale`, `--vmaf-fps`, `--reference-vfilter` and `--and-vmaf`.

`ab-av1 xpsnr --reference REF --distorted DIST` takes `--reference-vfilter`, `--xpsnr-fps` and `--xpsnr-pix-format`.

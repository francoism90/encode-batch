# Encoders in ab-av1 0.12

ab-av1 calls its quality value "CRF" for every encoder, and maps it to each encoder's own option. Values come from the 0.12.0 source (`src/ffmpeg.rs`, `src/command/args/encode.rs`).

## CRF option and search range

| Encoder | ffmpeg option | Default min–max | Default step |
|---|---|---|---|
| libsvtav1 | `-crf` | 5–70 | 0.25 |
| libx264, libx265 | `-crf` | 10–46 | 0.1 |
| libaom-av1, libvpx-vp9 | `-crf` | 10–55 | 1 |
| librav1e | `-qp` | 10–255 | 1 |
| libvvenc | `-qp` | 10–55 | 1 |
| `*_nvenc` (hevc_nvenc, av1_nvenc, h264_nvenc) | `-cq` | 10–55 | 1 |
| `*_qsv` | `-global_quality` | 10–55 | 1 |
| `*_vaapi` | `-q` | 10–55 (av1_vaapi: 10–255) | 1 |
| `*_vulkan` | `-qp` | 10–55 | 1 |
| hevc_videotoolbox | `-q:v` | 10–100, higher means better | 1 |
| mpeg2video | `-q` | 2–30 | 1 |

The 0.12 `--max-crf` help text still lists 55 for SVT-AV1 and omits videotoolbox. The source uses 70 and 100.

For libsvtav1, ffmpeg's `-crf` stops at 63. ab-av1 handles values above 63 itself.

## Notes per encoder

**libsvtav1.** The default and best-supported path. `--preset` 0–13, where higher is faster; 6–8 is a common balance. Defaults to 10-bit (`yuv420p10le`). Pass SVT-AV1 options with `--svt`, such as `--svt tune=0` or `--svt film-grain=8`. `--scd` and `--keyint` apply.

**libx265 / libx264.** Steps of 0.1 make searches take more attempts. Raise `--crf-increment` to 0.5 or 1 for faster searches. Pass encoder options with `--enc x265-params=...`.

**hevc_nvenc / av1_nvenc.**
- CRF becomes `-cq`. With current ffmpeg (tested on 9.1), `-cq` alone gives constant-quality output; `-b:v 0` made no difference.
- Presets are `p1` (fastest) to `p7` (best).
- Useful options: `--enc spatial-aq=1 --enc temporal-aq=1 --enc rc-lookahead=32`.
- `--enc-input hwaccel=cuda` decodes on the GPU and copies frames back to RAM, so CPU filters such as `scale` still work. With `--enc-input hwaccel_output_format=cuda` frames stay on the GPU, and filters must be CUDA ones (`scale_cuda`).
- `--pix-format yuv420p10le` is fine: ffmpeg converts it to `p010le` for nvenc. ab-av1 does not accept `p010le` itself.
- The step is 1, so a search usually takes 4–7 attempts.
- `av1_nvenc` needs an RTX 40 card or newer. Its `-cq` scale differs from hevc_nvenc, so don't reuse CRF values between them.
- ab-av1 sets no 10-bit default for nvenc. Without `--pix-format yuv420p10le`, 8-bit sources stay 8-bit.

**QSV / VAAPI / Vulkan.** VAAPI and Vulkan encoders get `-hwaccel` and `-hwaccel_output_format` input defaults, so `--vfilter` needs hardware filters (for example `scale_vaapi`) or the defaults turned off with `none`.

VAAPI notes, tested on an AMD Radeon 780M with Mesa 26.3:
- To accept any source, decode on the CPU and upload after filtering: `--enc-input hwaccel=none --enc-input hwaccel_output_format=none --enc-input init_hw_device=vaapi=amd:/dev/dri/renderD128 --enc filter_hw_device=amd --enc filter:v:0=scale=...,format=p010le,hwupload`. Leave out `--pix-format`: the upload sets the format, and p010le gives 10-bit (HEVC Main 10).
- On a machine with two GPUs, pick the render node by vendor: `/sys/class/drm/renderD*/device/vendor` is `0x1002` for AMD, `0x10de` for NVIDIA, `0x8086` for Intel.
- The CRF becomes `-q N` with no stream specifier, so it applies to every output stream. libopus then refuses ("Quality-based encoding not supported"). Convert audio in a separate ffmpeg pass after the encode.
- `av1_vaapi` on this Mesa pads frames whose size isn't a multiple of 16: 1080p decodes as 1082 rows, which breaks VMAF ("Error reinitializing filters"). `hevc_vaapi` is fine.

**hevc_videotoolbox.** macOS only. A higher value means higher quality, which ab-av1 handles by default.

## Choosing

- Smallest files at a VMAF target: libsvtav1 at preset 4–6. It is CPU-heavy.
- Fastest: hevc_nvenc or av1_nvenc. Expect larger files than SVT-AV1 at the same VMAF. The search time is mostly VMAF on the CPU either way.
- Widest playback support: libx264, or libx265 with `--enc tag:v=hvc1` for Apple players.

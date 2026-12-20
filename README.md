# encode-batch

Encode every video in a folder with [ab-av1](https://github.com/alexheretic/ab-av1) to a VMAF target, at most 1080p by default (`--max-height`). ab-av1 finds the lowest quality setting that still meets the target on short samples, then encodes the whole file with it.

Use it to:

- **Archive** a collection at a fraction of its size, with every audio track, subtitle, attachment, chapter and tag kept. Originals are never touched.
- **Prepare videos for streaming** in [stry](https://github.com/francoism90/stry) or another HLS/DASH player. `--web` sets a keyframe every 2 s and converts audio browsers can't play to Opus. Add `--allow-larger` when a playable file matters more than a smaller one.

## Encoders

| `--gpu` | Encoder | Notes |
|---|---|---|
| `cpu` (default) | `libsvtav1` | 10-bit AV1 at preset 6. Smallest files, works on any machine, but slow. |
| `nvidia` | `hevc_nvenc` | 10-bit HEVC with spatial and temporal AQ, CUDA decode. Many times faster, larger files. |
| `amd` | `hevc_vaapi` | 10-bit HEVC through VAAPI. Decodes on the CPU, so any source works. Picks the first AMD render node, or set `ENCODE_VAAPI_DEVICE`. |

GPU encoding is opt-in: pass `--gpu nvidia` or `--gpu amd`. AV1 plays in Chrome, Edge and Firefox, and in Safari on Apple devices with AV1 hardware decoding (M3, A17 Pro and later). HEVC plays in Safari, Chrome and Edge, but not reliably in Firefox.

## Setup

encode-batch runs inside a distrobox (default name `encode`, set `ENCODE_BOX` to change it) with ffmpeg and ab-av1, and re-enters it when started on the host.

The CPU encoder needs no extra setup. For `--gpu nvidia`, create the box with `--nvidia`. It passes the host's NVIDIA driver libraries into the box: CUDA, NVENC for encoding and NVDEC for hardware decoding (`hwaccel=cuda`). Without it, nvenc fails to open. `--gpu amd` needs no flag: distrobox shares `/dev/dri`, and Mesa in the box provides VAAPI.

```sh
distrobox create --name encode --image archlinux:latest --nvidia   # --nvidia only for --gpu nvidia
distrobox enter encode -- sudo pacman -S --needed ffmpeg mesa
# Install ab-av1 from the AUR with an AUR helper such as paru; paru -Syu keeps it on the latest release.
distrobox enter encode -- paru -S ab-av1
# Or, without an AUR helper, install the release binary (update it by hand).
distrobox enter encode -- bash -c 'curl -L https://github.com/alexheretic/ab-av1/releases/download/v0.12.0/ab-av1-v0.12.0-x86_64-unknown-linux-musl.tar.zst | sudo tar --zstd -xf - -C /usr/local/bin ab-av1'
distrobox enter encode -- nvidia-smi   # with --nvidia: the NVIDIA GPU should be listed
```

Then link the script and run it:

```sh
ln -s "$PWD/encode-batch" ~/.local/bin/encode-batch
encode-batch --dry-run ~/Videos/Encode
encode-batch ~/Videos/Encode
encode-batch --gpu nvidia --web --allow-larger ~/Videos/Stream
```

Output goes to `DIR/out` as MKV, the log to `DIR/encode.log`. Run `encode-batch --help` for all options.

## What it handles

- **Skips:** HEVC, AV1 and VP9 sources no taller than `--max-height` are skipped, since re-encoding them rarely saves space. Use `--force` to encode them anyway. Encodes over 80% of the source size are skipped too; change that with `--percent`.
- **Wrong frame rates:** some files, such as WMV remuxed to MKV, report 1000 fps. ab-av1 would then cut samples many times too long, so encode-batch corrects the sample length and keyframe interval.
- **Subtitles:** MP4 text subtitles are converted to SRT, because MKV can't hold them.

## Agent skills

`AGENTS.md` has the rules for coding agents working on this repo. `.claude/skills/` holds their skills:

- `ab-av1`: ab-av1 0.12 commands, flags, encoders, JSON output and troubleshooting, with a `probe.sh` input check.
- `ab-av1-encoding`: how encode-batch works and how to test changes to it.
- `ffmpeg`: general command recipes, copied from [n0an/ffmpeg-skill](https://github.com/n0an/ffmpeg-skill).
- `ffmpeg-skill`: local editing tools from [kajisho5/ffmpeg-skill](https://github.com/kajisho5/ffmpeg-skill), pinned in `package.json`. Install or refresh it with:

```sh
pnpm install
pnpm skills
```

`ffmpeg-skill` is optional third-party code; `pnpm skills` downloads and runs it. encode-batch itself needs only ab-av1 and ffmpeg.

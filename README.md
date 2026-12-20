# encode-batch

Encode every video in a folder with [ab-av1](https://github.com/alexheretic/ab-av1) to a VMAF target, at most 1080p. Uses `hevc_nvenc` on an NVIDIA GPU, or `libsvtav1` on the CPU.

Runs inside a distrobox (default name `encode`) with ffmpeg and ab-av1, and re-enters it when started on the host.

```sh
ln -s "$PWD/encode-batch" ~/.local/bin/encode-batch
encode-batch --dry-run ~/Videos/Encode
encode-batch ~/Videos/Encode
```

Output goes to `DIR/out`, the log to `DIR/encode.log`. Run `encode-batch --help` for all options.

## Agent skills

`.claude/skills/` holds skills for coding agents:

- `ab-av1`: ab-av1 0.12 commands, flags, encoders, JSON output and troubleshooting, with a `probe.sh` input check.
- `ab-av1-encoding`: how encode-batch works and how to test changes to it.
- `ffmpeg`: general command recipes, copied from [n0an/ffmpeg-skill](https://github.com/n0an/ffmpeg-skill).
- `ffmpeg-skill`: local editing tools from [kajisho5/ffmpeg-skill](https://github.com/kajisho5/ffmpeg-skill), pinned in `package.json`. Install or refresh it with:

```sh
pnpm install
pnpm skills
```

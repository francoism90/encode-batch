# Troubleshooting ab-av1

Get the facts before changing flags. Run the input through `scripts/probe.sh`, then run one `sample-encode` at a middle CRF with `RUST_LOG=ab_av1=debug --samples 1 --cache false`, and time it. The debug log shows the sample file name, the encode command and the VMAF command.

## A search is slow or looks stuck

Each attempt costs samples × (encode + score). Work out which part is slow.

**Samples are far too long.** The sample name shows its length in frames: `name.sample2795+20000f.mkv` is 20 000 frames. A 20s sample should be about 20 × fps frames (600 at 30 fps). ab-av1 turns `--sample-duration` into frames using the input's average frame rate (`avg_frame_rate`). Some files report a wrong one. WMV or ASF remuxed to MKV can report `1000/1`, which makes each "20s" sample 11 minutes long.
- Check: `ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate,avg_frame_rate -of csv=p=0 FILE`.
- Fix: scale `--sample-duration` by real fps ÷ reported fps (20s × 29.97/1000 = `599ms`), and set `--keyint` in frames (`299`). Otherwise the final encode gets a keyframe only every 10 000 frames. Don't pass `--keyint 10s`: ab-av1 multiplies that by the wrong frame rate too. Or remux with a correct frame rate first, for example `mkvmerge -o fixed.mkv --default-duration 0:30000/1001p in.mkv`.
- Reproduce it on a test clip: `ffmpeg -i clip.asf -c copy -r 1000 bad.mkv` gives `avg_frame_rate=1000/1`.

**VMAF is the bottleneck.** libvmaf runs on the CPU, at roughly 100 fps for 1080p on a 16-thread machine. A GPU encoder can be three times faster than that. Inputs below 1728x972 are upscaled to 1080p for scoring, which costs more.
- Faster: fewer samples (`--samples 2`), shorter samples (`--sample-duration 10s`), `--vmaf n_subsample=2`, or `--vmaf-scale none` for small inputs (this changes what the score means).
- Faster again: use XPSNR (`--min-xpsnr`) where its scale suits the job.

**Too many attempts.** Steps of 0.1 (x264 and x265) or `--thorough` lengthen the search. Raise `--crf-increment` or drop `--thorough`. An attempt read from the cache is nearly free, so a repeated run should be fast. If it isn't, the settings changed or `--cache false` is set.

**Several CRFs in a row lose on quality.** That is normal near the low end. It gets suspicious when the score barely moves between CRFs: the samples may be static, or the bitrate capped.

## Failed to find a suitable crf

No CRF met both the score target and the size limit. Check the last attempts (`-v`):
- High score but the size is over `--max-encoded-percent`: the source is already efficient. Re-encoding won't pay off. Skip the file, or raise the limit if a larger file is fine.
- At `--min-crf` and the score is still under the target: the encoder can't reach it at these settings. Check for a filter or pixel format problem (score the source against itself), lower `--min-vmaf`, use a slower preset, or lower `--min-crf`.

## Scores look wrong

- Very low VMAF at every CRF: the reference and the encode don't line up. Look for a frame rate change, a filter applied to only one side, or a broken sample cut (input with no proper keyframes). `--vfilter` applies to both sides; `--reference-vfilter` overrides the reference.
- Interlaced or telecined input scores badly unless it is deinterlaced in `--vfilter`.
- VMAF above 99 even at high CRF: the source may be very low quality or mostly static. Check with `ab-av1 vmaf` on a full encode.

## Hardware encoders

- nvenc fails to open: check `nvidia-smi` and that ffmpeg was built with nvenc (`ffmpeg -encoders | grep nvenc`). In a container, the NVIDIA libraries must be passed through.
- `av1_nvenc` fails with "No capable devices found" or "Codec not supported" (ffmpeg exit 218): the GPU can't encode AV1. That needs an RTX 40 card or newer; RTX 30 cards can only decode AV1.
- Filter errors with `hwaccel_output_format=cuda` or VAAPI: frames are on the GPU. Use hardware filters, or set the output format to `none`.
- Auto-selected pixel format warnings from nvenc (`yuv420p10le` converted to `p010le`) are harmless.

## Streams, subtitles and metadata

The final encode maps every input stream (`-map 0`), copies audio and subtitles, and keeps chapters, attachments (such as fonts), stream language and title tags, and global tags. It drops data streams (`-dn`) for MKV output. `--video-only` keeps only the main video.

- An MP4 with text subtitles (`mov_text`) fails into MKV with "Function not implemented" (exit 218). Convert those tracks: `--enc c:s:0=srt` for the first subtitle track, and so on.
- Cover art in an MP4 (an `attached_pic` video stream) fails with "Filtering and streamcopy cannot be used together", shown by ab-av1 as "Invalid argument". `--vfilter` becomes `-vf`, which applies to every video stream, including the copied cover. Filter only the main video with `--enc filter:v:0=...`, and pass the same filter as `--reference-vfilter` so VMAF still compares like with like. The cover lands in the MKV as an extra video stream.
- The MKV muxer marks tracks as default when it infers flags. `--enc default_mode=passthrough` copies the source's flags. With ffmpeg 9.1 it still marked the first audio and subtitle track default on a source that marked none.
- `--enc` options also reach the sample encodes. Stream options like `c:s:0` and `filter:v:0` are fine there: samples hold only the main video.

## Final encode problems

- Use `--verify` to catch damaged or cut-short output, and `--fail-fast` to stop on the first input error.
- Output larger than expected: the prediction comes from samples. Inputs with very uneven content (credits, static scenes) need more samples (`--min-samples` or a smaller `--sample-every`).
- Audio problems: audio is copied by default. Some codecs can't go into MKV; set `--acodec libopus`.

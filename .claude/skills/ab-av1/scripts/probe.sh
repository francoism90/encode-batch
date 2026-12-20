#!/usr/bin/env bash
# Print what ab-av1 will see for a video, and warn about inputs that make its
# sampling slow or wrong.
# Usage: probe.sh FILE [SAMPLE_SECONDS]
set -euo pipefail

if (($# < 1)); then
    echo "Usage: probe.sh FILE [SAMPLE_SECONDS]" >&2
    exit 2
fi

file=$1
sample_seconds=${2:-20}

IFS=, read -r codec width height pix_fmt r_fps avg_fps _ < <(
    ffprobe -v error -select_streams v:0 \
        -show_entries stream=codec_name,width,height,pix_fmt,r_frame_rate,avg_frame_rate \
        -of csv=p=0 "$file"
)
duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$file")

awk -v codec="$codec" -v w="$width" -v h="$height" -v pix="$pix_fmt" \
    -v r="$r_fps" -v a="$avg_fps" -v d="$duration" -v s="$sample_seconds" 'BEGIN {
    split(r, x, "/"); split(a, y, "/")
    rf = (x[2] > 0) ? x[1] / x[2] : 0
    af = (y[2] > 0) ? y[1] / y[2] : 0
    printf "video:     %s %sx%s %s\n", codec, w, h, pix
    printf "duration:  %.1f s (%.1f min)\n", d, d / 60
    printf "fps:       r_frame_rate %s (%.3f), avg_frame_rate %s (%.3f)\n", r, rf, a, af
    printf "sample:    %d s = %d frames at avg_frame_rate\n", s, s * af
    if (w < 1728 && h < 972) print "vmaf:      upscaled to 1080p for scoring (--vmaf-scale auto)"

    if (rf > 0 && af > rf * 1.5) {
        printf "\nWARNING: avg_frame_rate is %.0fx r_frame_rate. Samples will be %.0fx too long.\n", af / rf, af / rf
        printf "Use: --sample-duration %dms --keyint %d\n", s * 1000 * rf / af, 10 * rf
    } else if (af == 0) {
        print "\nWARNING: no avg_frame_rate. ab-av1 may fail to size samples."
    }
}'

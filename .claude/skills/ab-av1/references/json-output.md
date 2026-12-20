# JSON output (`--stdout-format json`)

Supported by `sample-encode` and `crf-search` in 0.12. stdout is newline-delimited JSON with one object per line, each with a `type`. Progress, logs and hints go to stderr. Ignore keys and types you don't know; later versions may add more.

## Messages

`sample-encode-done`: one per CRF attempt (`crf-search`), or one at the end (`sample-encode`).

| Field | Type |
|---|---|
| `crf` | float |
| `from_cache` | bool: every sample came from the cache |
| `vmaf` / `xpsnr` | float: mean sample score, whichever was requested |
| `predicted_encode_percent` | float: predicted size vs input |
| `predicted_encode_size` | bytes |
| `predicted_encode_seconds` | float |

`crf-search-done`: the result, with the same fields. It may repeat an earlier attempt's values, so it need not directly follow that attempt's line.

`crf-search-error`: `{"type":"crf-search-error","message":"Failed to find a suitable crf"}`, right after the failing attempt's `sample-encode-done`. The exit code is non-zero.

Any other failure (bad input, ffmpeg error) prints `Error: ...` to stderr, exits non-zero and writes no final JSON line.

## Gating on size yourself

A search fails the same way whether the score target or `--max-encoded-percent` (default 80) blocked it, and then reports no percentage. To decide on size in your own script, pass a high limit such as `--max-encoded-percent 100` and compare `predicted_encode_percent` yourself.

After a `crf-search-error`, the last attempt is not always the one that explains the failure. To tell "too big" from "never reached the score", check every `sample-encode-done` line: if any reached the target, size was the blocker.

## Example: read the best CRF in a shell script

```sh
export LC_NUMERIC=C   # comma-decimal locales break printf on these numbers
args=(-e libsvtav1 --preset 6)
result=$(ab-av1 crf-search -i in.mkv "${args[@]}" --min-vmaf 95 --max-encoded-percent 100 \
    --stdout-format json | tail -n 1) || true
[[ $(jq -r .type <<<"$result" 2>/dev/null) == crf-search-done ]] || exit 1
crf=$(jq -r .crf <<<"$result")
percent=$(jq -r .predicted_encode_percent <<<"$result")
awk -v p="$percent" 'BEGIN { exit !(p < 50) }' || { echo "skip: $percent%"; exit 0; }
ab-av1 encode -i in.mkv -o out.mkv "${args[@]}" --crf "$crf"
```

The encode must use the same encoder, preset and filters as the search, or the CRF means something else. Without `jq`, parse with `python3 -c 'import json,sys; ...'`.

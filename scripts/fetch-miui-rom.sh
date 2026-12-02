#!/usr/bin/env bash
# Resume a large MIUI fastboot ROM download in small Range chunks.
#
# The Xiaomi CDN drops long connections and the local resolver sometimes
# loses the hostname mid-transfer. Chunks + mirror rotation make the download
# restartable without re-reading the whole file.
#
#   ./scripts/fetch-miui-rom.sh [output.tgz]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$ROOT/build/rom/davinci_global_V12.1.4.0.RFJMIXM.tgz}"
CHUNK=$((16 * 1024 * 1024))

PATH_PART="V12.1.4.0.RFJMIXM/davinci_global_images_V12.1.4.0.RFJMIXM_20210727.0000.00_11.0_global_9ce20c36aa.tgz"
MIRRORS=(
    "https://cdnorg.d.miui.com/$PATH_PART"
    "https://bn.d.miui.com/$PATH_PART"
)

mkdir -p "$(dirname "$OUT")"
touch "$OUT"

size=$(stat -c%s "$OUT")
# Content-Range is "bytes <start>-<end>/<total>"; parse the total from the
# whole line (field splitting on spaces is not enough).
total=$(curl -fsS --max-time 30 -r "${size}-${size}" -D - -o /dev/null "${MIRRORS[0]}" \
    | tr -d '\r' \
    | awk 'tolower($1) == "content-range:" { split($0, a, "/"); gsub(/[^0-9]/, "", a[2]); print a[2] }')
[ -n "$total" ] || { echo "could not determine remote size" >&2; exit 1; }

echo "resuming $OUT"
echo "  have:  $size"
echo "  total: $total"

i=0
while [ "$size" -lt "$total" ]; do
    end=$((size + CHUNK - 1))
    [ "$end" -ge "$total" ] && end=$((total - 1))
    want=$((end - size + 1))
    ok=0

    for attempt in $(seq 1 12); do
        url="${MIRRORS[$(( (i + attempt) % ${#MIRRORS[@]} ))]}"
        if curl -fsS --max-time 180 --retry 2 --retry-all-errors \
                -r "${size}-${end}" -o "$OUT.part" "$url"; then
            got=$(stat -c%s "$OUT.part")
            if [ "$got" -eq "$want" ]; then
                ok=1
                break
            fi
        fi
        sleep 2
    done

    if [ "$ok" -ne 1 ]; then
        echo "chunk ${size}-${end} failed after retries" >&2
        exit 1
    fi

    cat "$OUT.part" >> "$OUT"
    rm -f "$OUT.part"
    size=$((size + want))
    i=$((i + 1))
    printf '%s/%s (%.1f%%)\n' "$size" "$total" \
        "$(awk -v s="$size" -v t="$total" 'BEGIN { printf "%.1f", 100 * s / t }')"
done

echo "done: $OUT"

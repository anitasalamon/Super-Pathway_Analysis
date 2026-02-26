#!/bin/bash
# Merge UP_*.csv and DOWN_*.csv file pairs into a single file.
# Usage: bash merge_up_down.sh /path/to/folder

SRC="${1:?Usage: bash merge_up_down.sh /path/to/folder}"
DEST="$SRC/merged"
mkdir -p "$DEST"

count=0

for up_file in "$SRC"/UP_*.csv; do
  [ -f "$up_file" ] || continue

  base=$(basename "$up_file")
  # Strip the UP_ prefix to get the common name
  common="${base#UP_}"
  down_file="$SRC/DOWN_$common"

  if [ ! -f "$down_file" ]; then
    echo "SKIP: No matching DOWN file for $base"
    continue
  fi

  # Header from UP file + data from both (skip headers)
  head -1 "$up_file" > "$DEST/$common"
  tail -n +2 "$up_file" >> "$DEST/$common"
  tail -n +2 "$down_file" >> "$DEST/$common"

  count=$((count + 1))
done

echo "Done — merged $count file pairs into $DEST"

#!/bin/sh
set -eu

if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
	echo "Usage: $0 path/to/lime.ndll" >&2
	exit 1
fi

symbols=$(nm -D --defined-only "$1")
for symbol in lime_audio_stretch_create__prime lime_audio_stretch_process__prime lime_audio_stretch_reset__prime lime_alc_reopen_device__prime; do
	if ! printf '%s\n' "$symbols" | grep -Eq "[[:space:]]${symbol}$"; then
		echo "[Lime] Missing native symbol $symbol in $1; rebuild Lime for Linux." >&2
		exit 1
	fi
done
echo "[Lime] Linux audio symbols verified: $1"

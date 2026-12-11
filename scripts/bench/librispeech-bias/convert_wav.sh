#!/bin/bash
# usage: convert_wav.sh <split>
# Converts LibriSpeech flac in raw/<split>/ (any depth) to 16 kHz mono wav in wav/<split>/.
set -e
B=$(cd "$(dirname "$0")" && pwd)
s=$1; mkdir -p "$B/wav/$s"
find "$B/raw/$s" -name '*.flac' -print0 | xargs -0 -n1 -P8 bash -c 'f="$1"; o="'"$B"'/wav/'"$s"'/$(basename "${f%.flac}").wav"; ffmpeg -nostdin -loglevel error -y -i "$f" -ar 16000 -ac 1 -c:a pcm_s16le "$o"' _
echo "$s wavs: $(ls "$B/wav/$s" | wc -l)"

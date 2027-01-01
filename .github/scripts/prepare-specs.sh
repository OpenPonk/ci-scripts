#!/bin/bash

set -euo pipefail

ci_build_dir="${1:-${SMALLTALK_CI_BUILD:-$HOME/.smalltalkCI/_builds}}"
specs_dir="$ci_build_dir/specs"
tmp_dir="$specs_dir.tmp"

if [ -f "$specs_dir/UML/20131001/PrimitiveTypes.xmi" ] && [ -f "$specs_dir/UML/20131001/UML.xmi" ]; then
    echo "UML specifications already present at $specs_dir."
    exit 0
fi

echo "Preparing UML specifications in $specs_dir..."
mkdir -p "$ci_build_dir"
rm -rf "$tmp_dir"

max_attempts=3
attempt=1
while true; do
    if git clone --depth 1 https://github.com/OpenPonk/specs-repository.git "$tmp_dir"; then
        break
    fi
    rm -rf "$tmp_dir"
    if [ "$attempt" -ge "$max_attempts" ]; then
        echo "ERROR: Failed to clone OpenPonk/specs-repository after $max_attempts attempts." >&2
        exit 1
    fi
    echo "git clone failed (attempt $attempt/$max_attempts); retrying in 2s..." >&2
    attempt=$((attempt + 1))
    sleep 2
done

rm -rf "$tmp_dir/.git" "$specs_dir"
mv "$tmp_dir" "$specs_dir"
echo "UML specifications ready at $specs_dir."

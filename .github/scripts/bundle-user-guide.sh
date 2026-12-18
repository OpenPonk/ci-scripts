#!/bin/bash

set -euo pipefail

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <ci_build_dir> <target_dir> [repository_name]" >&2
    exit 1
fi

ci_build_dir="$1"
target_dir="$2"
repository_name="${3:-}"
iceberg_dir="$ci_build_dir/pharo-local/iceberg"

to_lower() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

copy_docs_from() {
    local label="$1"
    local src_dir="$2"
    echo "  + $label"
    cp -R "$src_dir/." "$target_dir/"
}

repo_name_lower="$(to_lower "$repository_name")"

mkdir -p "$target_dir"
echo "Packaging user guide into $target_dir..."

# 1. Core user guide (openponk)
if [ "$repo_name_lower" = "openponk" ] && [ -d "./docs/user-guide" ]; then
    copy_docs_from "openponk (workspace)" "./docs/user-guide"
elif [ -d "$iceberg_dir" ]; then
    while IFS= read -r org_dir; do
        org_name_lower="$(to_lower "$(basename "$org_dir")")"
        if [ "$org_name_lower" = "openponk" ]; then
            while IFS= read -r repo_dir; do
                if [ "$(to_lower "$(basename "$repo_dir")")" = "openponk" ] && [ -d "$repo_dir/docs/user-guide" ]; then
                    copy_docs_from "$(basename "$repo_dir") (iceberg)" "$repo_dir/docs/user-guide"
                    break 2
                fi
            done < <(find "$org_dir" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort)
        fi
    done < <(find "$iceberg_dir" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort)
fi

# 2. Overlay plugin docs from Iceberg dependencies (skipping openponk and the checked-out repo)
if [ -d "$iceberg_dir" ]; then
    while IFS= read -r org_dir; do
        org_name_lower="$(to_lower "$(basename "$org_dir")")"
        if [ "$org_name_lower" = "openponk" ]; then
            while IFS= read -r repo_dir; do
                dep_name="$(basename "$repo_dir")"
                dep_name_lower="$(to_lower "$dep_name")"
                if [ "$dep_name_lower" = "openponk" ] || { [ -n "$repo_name_lower" ] && [ "$dep_name_lower" = "$repo_name_lower" ]; }; then
                    continue
                fi
                if [ -d "$repo_dir/docs/user-guide" ]; then
                    copy_docs_from "$dep_name (iceberg)" "$repo_dir/docs/user-guide"
                fi
            done < <(find "$org_dir" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort)
        fi
    done < <(find "$iceberg_dir" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort)
fi

# 3. Overlay the checked-out repository's docs last so the commit being built always wins
if [ "$repo_name_lower" != "openponk" ] && [ -d "./docs/user-guide" ]; then
    copy_docs_from "${repository_name:-workspace} (workspace)" "./docs/user-guide"
fi

if [ ! -f "$target_dir/toc.json" ]; then
    echo "ERROR: Expected bundled user guide manifest '$target_dir/toc.json' is missing." >&2
    if [ -d "$iceberg_dir" ]; then
        echo "Contents of $iceberg_dir:" >&2
        find "$iceberg_dir" -maxdepth 2 -type d | LC_ALL=C sort >&2
    else
        echo "Iceberg directory does not exist: $iceberg_dir" >&2
    fi
    exit 1
fi

total_files="$(find "$target_dir" -type f | wc -l | tr -d ' ')"
notation_count="0"
if [ -d "$target_dir/notations" ]; then
    notation_count="$(find "$target_dir/notations" -maxdepth 1 -type f -name '*.json' | wc -l | tr -d ' ')"
fi
echo "Bundled user guide: $total_files file(s), $notation_count notation manifest(s)."

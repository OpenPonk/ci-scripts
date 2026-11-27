#!/bin/bash
set -euo pipefail

errors=0
checked=0
candidates=()

if [ ! -f .gitattributes ] || ! git ls-files --error-unmatch .gitattributes >/dev/null 2>&1; then
    echo "ERROR: Root .gitattributes is missing or untracked." >&2
    errors=$((errors + 1))
fi

while IFS= read -r -d '' entry; do
    meta="${entry%%	*}"
    path="${entry#*	}"

    ieol="${meta%% *}"
    attrs="${meta#*attr/}"

    # Skip files explicitly marked binary / -text in .gitattributes
    case " $attrs " in
        *" -text "*) continue ;;
    esac

    # Skip deleted or non-regular files (e.g. submodules/symlinks)
    if [ ! -f "$path" ] || [ -L "$path" ]; then
        continue
    fi

    # Fail immediately if Git index stores CRLF or mixed line endings
    if [ "$ieol" = "i/crlf" ] || [ "$ieol" = "i/mixed" ]; then
        echo "ERROR: $path has non-LF line endings in Git index ($ieol)." >&2
        errors=$((errors + 1))
        continue
    fi

    # For files Git marked -text (could be binary OR bare-CR text), skip only if a NUL byte is present
    if [ "$ieol" = "i/-text" ]; then
        if ! LC_ALL=C tr -d '\000' < "$path" | cmp -s - "$path"; then
            continue
        fi
    fi

    checked=$((checked + 1))
    candidates+=("$path")
done < <(git ls-files --eol -z)

# Batch-scan all candidate text files for any CR (0x0D) byte, catching bare-CR (\r) files
if [ "${#candidates[@]}" -gt 0 ]; then
    while IFS= read -r -d '' bad_file; do
        echo "ERROR: $bad_file contains CR (0x0D) byte(s); expected LF-only line endings." >&2
        errors=$((errors + 1))
    done < <(printf '%s\0' "${candidates[@]}" | xargs -0 -r bash -c 'LC_ALL=C grep -lZF $'"'"'\r'"'"' -- "$@" || true' _)
fi

if [ "$errors" -gt 0 ]; then
    echo "Line-ending check failed with $errors error(s)." >&2
    exit 1
fi

echo "Line-ending check passed ($checked tracked text files verified LF-only)."

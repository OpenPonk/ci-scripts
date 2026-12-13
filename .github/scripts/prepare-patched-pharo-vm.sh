#!/bin/bash
set -euxo pipefail

PHARO_VER="${PHARO_VERSION:-14}"
ZEROCONF_VER="${PHARO_VER}0"
CAIRO_NAME="cairo-1.18.6"
CAIRO_TAG="$CAIRO_NAME"
VM_TARGET_DIR="${1:-${RUNNER_TEMP:-$HOME}/pharo-vm}"

mkdir -p "$VM_TARGET_DIR"
cd "$VM_TARGET_DIR"

# Git for Windows >= 2.56.1.windows.2 removed unzip.exe, which breaks both
# get.pharo.org zeroconf scripts (VM and SmalltalkCI image download) and
# Windows archive extraction below.
# Provide an unzip shim on PATH backed by Windows bsdtar (System32/tar.exe,
# since Git Bash's /usr/bin/tar is GNU tar and cannot read .zip files).
# Persist it via GITHUB_PATH so subsequent workflow steps (e.g. smalltalkci)
# can also invoke unzip.
if [[ "$(uname -s)" =~ ^(CYGWIN|MINGW|MSYS) ]] && ! command -v unzip >/dev/null 2>&1; then
    if [ -n "${GITHUB_PATH:-}" ]; then
        UNZIP_SHIM_DIR="$VM_TARGET_DIR/bin"
        mkdir -p "$UNZIP_SHIM_DIR"
    else
        UNZIP_SHIM_DIR="$(mktemp -d)"
        trap 'rm -rf "$UNZIP_SHIM_DIR"' EXIT
    fi
    cat <<'EOF' > "$UNZIP_SHIM_DIR/unzip"
#!/bin/bash
set -euo pipefail
dest="."
archive=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -q|-o)
            shift
            ;;
        -d)
            dest="$2"
            shift 2
            ;;
        -*)
            echo "Unsupported unzip flag: $1" >&2
            exit 1
            ;;
        *)
            archive="$1"
            shift
            ;;
    esac
done
mkdir -p "$dest"
exec /c/Windows/System32/tar.exe -xf "$archive" -C "$dest"
EOF
    chmod +x "$UNZIP_SHIM_DIR/unzip"
    export PATH="$UNZIP_SHIM_DIR:$PATH"
    if [ -n "${GITHUB_PATH:-}" ]; then
        cygpath -w "$UNZIP_SHIM_DIR" >> "$GITHUB_PATH"
    fi
fi

# 1. Download the base Pharo VM from original zeroconf source
echo "Downloading base Pharo ${PHARO_VER} VM via zeroconf..."
curl -sSL "https://get.pharo.org/64/vm${ZEROCONF_VER}" | bash

# 2. Download and extract platform-specific Cairo assets
case "$(uname -s)" in
    Linux*)
        CAIRO_ARCHIVE="${CAIRO_NAME}-linux.tar.gz"
        ASSET_URL="https://github.com/OpenPonk/ci-scripts/releases/download/${CAIRO_TAG}/${CAIRO_ARCHIVE}"
        echo "Downloading patched Cairo libraries for Linux..."
        curl -sSL -O "${ASSET_URL}"

        mkdir -p cairo-extract
        tar -xzf "${CAIRO_ARCHIVE}" -C cairo-extract

        mkdir -p "$VM_TARGET_DIR/pharo-vm/lib"
        
        # Removal of old versions
        rm -f "$VM_TARGET_DIR/pharo-vm/lib"/libcairo.so* \
              "$VM_TARGET_DIR/pharo-vm/lib"/libfreetype.so* \
              "$VM_TARGET_DIR/pharo-vm/lib"/libharfbuzz.so* \
              "$VM_TARGET_DIR/pharo-vm/lib"/libpixman-1.so*

        if [ -d "cairo-extract/lib" ]; then
            cp -af cairo-extract/lib/* "$VM_TARGET_DIR/pharo-vm/lib/"
        else
            cp -af cairo-extract/* "$VM_TARGET_DIR/pharo-vm/lib/"
        fi
        
        rm -rf cairo-extract "${CAIRO_ARCHIVE}"
        ;;

    CYGWIN*|MINGW*|MSYS*)
        CAIRO_ZIP="${CAIRO_NAME}-win.zip"
        ASSET_URL="https://github.com/OpenPonk/ci-scripts/releases/download/${CAIRO_TAG}/${CAIRO_ZIP}"
        echo "Downloading patched Cairo libraries for Windows..."
        curl -sSL -O "${ASSET_URL}"

        mkdir -p cairo-extract
        unzip -q -o "${CAIRO_ZIP}" -d cairo-extract

        mkdir -p "$VM_TARGET_DIR/pharo-vm"
        cp -rf cairo-extract/* "$VM_TARGET_DIR/pharo-vm/"
        rm -rf cairo-extract "${CAIRO_ZIP}"
        ;;

    Darwin*)
        echo "macOS does not require a patched Cairo library."
        exit 0
        ;;

    *)
        echo "Unsupported OS platform: $(uname -s)" >&2
        exit 1
        ;;
esac
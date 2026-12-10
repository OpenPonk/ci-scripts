#!/bin/bash
set -euxo pipefail

PHARO_VER="${PHARO_VERSION:-14}"
ZEROCONF_VER="${PHARO_VER}0"
CAIRO_NAME="cairo-1.18.6"
CAIRO_TAG="$CAIRO_NAME"
VM_TARGET_DIR="${1:-${RUNNER_TEMP:-$HOME}/pharo-vm}"

mkdir -p "$VM_TARGET_DIR"
cd "$VM_TARGET_DIR"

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
#!/bin/sh
#
# Build script to generate KernelSU / Magisk / APatch installable ZIP
#

set -e

VERSION=$(grep '^version=' module.prop | cut -d= -f2)
OUTPUT_NAME="DozeScope-Frosty-Companion-${VERSION}.zip"

rm -f "$OUTPUT_NAME"

zip -r9 "$OUTPUT_NAME" \
    module.prop \
    customize.sh \
    scripts \
    webroot \
    -x "*.git*" "*build.sh*" "*.DS_Store*"

echo "[✓] Built package: $OUTPUT_NAME"
ls -lh "$OUTPUT_NAME"

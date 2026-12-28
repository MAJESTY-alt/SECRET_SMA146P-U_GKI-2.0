#!/usr/bin/env bash
set -euo pipefail

ROOT_LABEL="${1:?Missing root label}"
ROOT_VERSION="${2:?Missing root version}"
KERNEL_RELEASE="${3:?Missing kernel release}"

case "$KERNEL_RELEASE" in
    6.6.127-A146PXXSMEZK1-dirty-MAJESTY)
        KERNEL_VERSION="6.6.127"
        ;;
    *)
        echo "Unexpected kernel release: $KERNEL_RELEASE" >&2
        exit 1
        ;;
esac

case "$ROOT_LABEL" in
    SUKISU|KSUN|FINASU|BAKASU)
        FILENAME="SM-A146P-${ROOT_LABEL}${ROOT_VERSION}-BUILT-IN-SUSFS-${KERNEL_VERSION}-MAJESTY.zip"
        ;;
    KAZESU)
        FILENAME="SM-A146P-KAZESU${ROOT_VERSION}-BUILT-IN-${KERNEL_VERSION}-MAJESTY.zip"
        ;;
    *)
        echo "Unsupported root label: $ROOT_LABEL" >&2
        exit 1
        ;;
esac

printf '%s\n' "$FILENAME"

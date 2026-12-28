#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KERNEL_DIR="$ROOT/kernel-6.6"
DM_DIR="$ROOT/kernel/kernel_device_modules-6.6"
OUTPUT="${1:?Usage: $0 <output-config-fragment>}"
DROIDSPACES_ENABLED="${DROIDSPACES_ENABLED:-true}"

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

case "$DROIDSPACES_ENABLED" in
    true|false) ;;
    *) die "DROIDSPACES_ENABLED must be true or false" ;;
esac

mkdir -p "$(dirname "$OUTPUT")"
: > "$OUTPUT"

if [[ "$DROIDSPACES_ENABLED" == "true" ]]; then
    symbols=(
        SYSVIPC POSIX_MQUEUE IPC_NS PID_NS USER_NS DEVTMPFS
        NETFILTER_XT_MATCH_ADDRTYPE NETFILTER_XT_TARGET_LOG
        IP_NF_TARGET_REJECT IP6_NF_TARGET_REJECT NETFILTER_XT_MATCH_RECENT
        IP_SET IP_SET_HASH_IP IP_SET_HASH_NET NETFILTER_XT_SET
    )

    for symbol in "${symbols[@]}"; do
        if ! grep -R -q -E "^(menu)?config[[:space:]]+${symbol}([[:space:]]|$)" \
            --include='Kconfig*' "$KERNEL_DIR" "$DM_DIR"; then
            die "CONFIG_${symbol} has no Kconfig definition in the checked kernel sources"
        fi
        printf 'CONFIG_%s=y\n' "$symbol" >> "$OUTPUT"
    done
fi

printf 'Generated DroidSpaces configuration: %s (enabled=%s)\n' \
    "$OUTPUT" "$DROIDSPACES_ENABLED"

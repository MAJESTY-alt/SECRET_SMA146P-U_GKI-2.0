#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="${1:?Usage: $0 <kernel-config> <enabled>}"
DROIDSPACES_ENABLED="${2:?Usage: $0 <kernel-config> <enabled>}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_DIR="$(cd "$SCRIPT_DIR/../kernel-6.6" && pwd)"

if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "ERROR: Kernel config not found: $CONFIG_FILE" >&2
    exit 1
fi

case "$DROIDSPACES_ENABLED" in
    true) ;;
    false) exit 0 ;;
    *) echo "ERROR: DROIDSPACES_ENABLED must be true or false" >&2; exit 1 ;;
esac

for symbol in \
    SYSVIPC POSIX_MQUEUE IPC_NS PID_NS USER_NS DEVTMPFS \
    NETFILTER_XT_MATCH_ADDRTYPE NETFILTER_XT_TARGET_LOG \
    IP_NF_TARGET_REJECT IP6_NF_TARGET_REJECT NETFILTER_XT_MATCH_RECENT \
    IP_SET IP_SET_HASH_IP IP_SET_HASH_NET NETFILTER_XT_SET; do
    actual="$("$KERNEL_DIR/scripts/config" --file "$CONFIG_FILE" --state "$symbol")"
    if [[ "$actual" != "y" ]]; then
        echo "ERROR: DroidSpaces requires CONFIG_${symbol}=y; found ${actual:-undefined}" >&2
        exit 1
    fi
    echo "OK: DroidSpaces CONFIG_${symbol}=y"
done

echo "DroidSpaces configuration verified."

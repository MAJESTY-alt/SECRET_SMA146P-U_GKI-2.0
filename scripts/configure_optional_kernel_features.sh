#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-}"
KERNEL_DIR="${2:-}"
CONFIG_FILE="${3:-}"

if [[ "$MODE" != "apply" && "$MODE" != "report" ]] ||
    [[ -z "$KERNEL_DIR" || -z "$CONFIG_FILE" ]]; then
    echo "Usage: $0 <apply|report> <kernel-source> <kernel-config>" >&2
    exit 2
fi

[[ -d "$KERNEL_DIR" ]] || {
    echo "ERROR: Kernel source not found: $KERNEL_DIR" >&2
    exit 1
}
[[ -f "$CONFIG_FILE" ]] || {
    echo "ERROR: Kernel config not found: $CONFIG_FILE" >&2
    exit 1
}

options=(
    lru_gen
    lru_gen_enabled
    zram_lz4
    zram_zstd
    iosched_bfq
    mq_iosched_kyber
    mq_iosched_deadline
    schedstats
)
symbols=(
    LRU_GEN
    LRU_GEN_ENABLED
    CRYPTO_LZ4
    CRYPTO_ZSTD
    IOSCHED_BFQ
    MQ_IOSCHED_KYBER
    MQ_IOSCHED_DEADLINE
    SCHEDSTATS
)
requested=(
    "${LRU_GEN_ENABLED:-false}"
    "${LRU_GEN_DEFAULT_ENABLED:-false}"
    "${ZRAM_LZ4_ENABLED:-false}"
    "${ZRAM_ZSTD_ENABLED:-false}"
    "${IOSCHED_BFQ_ENABLED:-false}"
    "${MQ_IOSCHED_KYBER_ENABLED:-false}"
    "${MQ_IOSCHED_DEADLINE_ENABLED:-false}"
    "${SCHEDSTATS_ENABLED:-false}"
)

for value in "${requested[@]}"; do
    case "$value" in
        true|false) ;;
        *)
            echo "ERROR: Optional feature inputs must be true or false; found '$value'." >&2
            exit 2
            ;;
    esac
done

kconfig_symbol_exists() {
    local symbol="$1"
    grep -R -q \
        --include='Kconfig*' \
        -E "^[[:space:]]*(menuconfig|config)[[:space:]]+${symbol}([[:space:]]|$)" \
        "$KERNEL_DIR"
}

get_state() {
    "$KERNEL_DIR/scripts/config" --file "$CONFIG_FILE" --state "$1"
}

set_state() {
    local symbol="$1" value="$2"
    if [[ "$value" == "y" ]]; then
        "$KERNEL_DIR/scripts/config" --file "$CONFIG_FILE" --enable "$symbol"
    else
        "$KERNEL_DIR/scripts/config" --file "$CONFIG_FILE" --disable "$symbol"
    fi
}

requested_lru_gen=false
for index in 0 1; do
    if [[ "${requested[$index]}" == "true" ]]; then
        requested_lru_gen=true
    fi
done

if [[ "$MODE" == "apply" ]]; then
    for index in "${!options[@]}"; do
        if [[ "${requested[$index]}" == "true" ]] &&
            ! kconfig_symbol_exists "${symbols[$index]}"; then
            echo "UNAVAILABLE: ${options[$index]} requested, but CONFIG_${symbols[$index]} is not defined by this kernel source." >&2
        fi
    done

    if [[ "$requested_lru_gen" == "true" ]]; then
        if kconfig_symbol_exists LRU_GEN; then
            value=n
            [[ "${requested[0]}" == "true" || "${requested[1]}" == "true" ]] && value=y
            set_state LRU_GEN "$value"
        fi
        if kconfig_symbol_exists LRU_GEN_ENABLED; then
            value=n
            [[ "${requested[1]}" == "true" ]] && value=y
            set_state LRU_GEN_ENABLED "$value"
        fi
    fi

    for index in 2 3 4 5 6; do
        if [[ "${requested[$index]}" == "true" ]] &&
            kconfig_symbol_exists "${symbols[$index]}"; then
            set_state "${symbols[$index]}" y
        fi
    done

    if kconfig_symbol_exists SCHEDSTATS; then
        if [[ "${requested[7]}" == "true" ]]; then
            set_state SCHEDSTATS y
        else
            set_state SCHEDSTATS n
        fi
    fi

    if kconfig_symbol_exists LRU_GEN_STATS; then
        set_state LRU_GEN_STATS n
    fi
    exit 0
fi

unavailable=0
printf '%-22s %-10s %-18s %s\n' OPTION REQUESTED RESOLVED STATUS
for index in "${!options[@]}"; do
    option="${options[$index]}"
    symbol="${symbols[$index]}"
    want="${requested[$index]}"

    if ! kconfig_symbol_exists "$symbol"; then
        state=unavailable
        status="UNAVAILABLE: CONFIG_${symbol} is not defined"
        [[ "$want" == "true" ]] && unavailable=1
    else
        state="$(get_state "$symbol")"
        status=baseline
        if [[ "$want" == "true" ]]; then
            if [[ "$state" == "y" ]]; then
                status=enabled
            else
                status="UNAVAILABLE: Kconfig dependencies resolved CONFIG_${symbol} to ${state:-undefined}"
                unavailable=1
            fi
        elif [[ "$symbol" == "MQ_IOSCHED_DEADLINE" && "$state" == "y" &&
            "$(get_state BLK_DEV_ZONED)" == "y" ]]; then
            status="dependency: BLK_DEV_ZONED selects this scheduler"
        fi
    fi
    printf '%-22s %-10s %-18s %s\n' "$option" "$want" "$state" "$status"
done

if kconfig_symbol_exists LRU_GEN_STATS; then
    state="$(get_state LRU_GEN_STATS)"
    printf '%-22s %-10s %-18s %s\n' LRU_GEN_STATS false "$state" \
        "$([[ "$state" == "n" ]] && echo disabled || echo unexpected)"
    [[ "$state" == "n" ]] || unavailable=1
else
    printf '%-22s %-10s %-18s %s\n' LRU_GEN_STATS false unavailable \
        "UNAVAILABLE: CONFIG_LRU_GEN_STATS is not defined"
fi

for symbol in ZRAM ZSMALLOC; do
    if kconfig_symbol_exists "$symbol"; then
        printf '%-22s %-10s %-18s %s\n' "$symbol" false "$(get_state "$symbol")" unchanged
    else
        printf '%-22s %-10s %-18s %s\n' "$symbol" false unavailable \
            "UNAVAILABLE: CONFIG_${symbol} is not defined"
    fi
done

if [[ "$unavailable" -ne 0 ]]; then
    echo "ERROR: One or more requested optional features are unavailable; refusing to build." >&2
    exit 1
fi

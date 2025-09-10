#!/bin/bash

# Configuration
TARGET_IP=""
UPTIME_KUMA_URL=""
PING_COUNT=3
PING_TIMEOUT=5

# Extra curl settings
CURL_TIMEOUT=10
CURL_RETRIES=2

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }

log "Starting ping monitoring for ${TARGET_IP}..."

# Ping the target and capture output/exit code
ping_output=$(ping -c "${PING_COUNT}" -W "${PING_TIMEOUT}" "${TARGET_IP}" 2>&1)
ping_status=$?

if [ $ping_status -eq 0 ]; then
    # Try to capture average ping time (ms) from the rtt line
    ping_time=$(ping -c 1 "${TARGET_IP}" 2>/dev/null | tail -1 | awk '{print $4}' | cut -d '/' -f 2)

    status="up"
    message="OK"

    # Curl call with URL encoding
    curl_args=(
        -sS
        -m "${CURL_TIMEOUT}"
        --connect-timeout 5
        --retry "${CURL_RETRIES}"
        --retry-connrefused
        -o /dev/null
        -w "%{http_code}"
        --get "${UPTIME_KUMA_URL}"
        --data-urlencode "status=${status}"
        --data-urlencode "msg=${message}"
    )
    if [ -n "${ping_time:-}" ]; then
        curl_args+=( --data-urlencode "ping=${ping_time}" )
    fi

    curl_exit=0
    http_code=$(curl "${curl_args[@]}") || curl_exit=$?

    if [ $curl_exit -ne 0 ] || ! [[ "$http_code" =~ ^2[0-9]{2}$ ]]; then
        log "PING OK, but push to Uptime Kuma failed (HTTP ${http_code:-N/A}, exit ${curl_exit})."
    else
        log "Reported status 'up' to Uptime Kuma (HTTP ${http_code}). Message: OK${ping_time:+, Ping: ${ping_time}ms}"
    fi
else
    status="down"
    message="Host unreachable"

    curl_exit=0
    http_code=$(curl -sS -m "${CURL_TIMEOUT}" --connect-timeout 5 --retry "${CURL_RETRIES}" --retry-connrefused \
        -o /dev/null -w "%{http_code}" --get "${UPTIME_KUMA_URL}" \
        --data-urlencode "status=${status}" --data-urlencode "msg=${message}") || curl_exit=$?

    if [ $curl_exit -ne 0 ] || ! [[ "$http_code" =~ ^2[0-9]{2}$ ]]; then
        log "Push of 'down' status to Uptime Kuma failed (HTTP ${http_code:-N/A}, exit ${curl_exit})."
    else
        log "Reported status 'down' to Uptime Kuma (HTTP ${http_code}). Message: Host unreachable"
    fi

    echo "Ping failed with output:"
    echo "$ping_output"
fi

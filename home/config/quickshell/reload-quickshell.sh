#!/usr/bin/env bash
# Reload QuickShell

echo "Stopping QuickShell..."
quickshell kill 2>/dev/null || true
pkill -TERM -x .quickshell-wra 2>/dev/null || true
pkill -TERM -x quickshell 2>/dev/null || true
sleep 0.5
if pgrep -x .quickshell-wra >/dev/null 2>&1 || pgrep -x quickshell >/dev/null 2>&1; then
    pkill -9 -x .quickshell-wra 2>/dev/null || true
    pkill -9 -x quickshell 2>/dev/null || true
    sleep 0.2
fi

# Start new instance with duplicate protection
echo "Starting QuickShell..."
quickshell -n -d

echo "Done."


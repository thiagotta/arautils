# Sourced by run.sh.

# Stops every process with exactly this name and waits until it is gone.
stop_app() {
    local name="$1" signal
    for signal in TERM KILL; do
        pgrep -x "$name" >/dev/null || return 0
        echo "Stopping the running copy of $name ($signal)..."
        pkill "-$signal" -x "$name" || true
        for _ in {1..30}; do
            pgrep -x "$name" >/dev/null || return 0
            sleep 0.1
        done
    done
    echo "error: the running copy of $name could not be stopped (pid $(pgrep -x "$name" | xargs)). Quit it from its menu bar icon, then try again." >&2
    return 1
}

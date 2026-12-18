#!/usr/bin/env bash
# Recommended for Bash and Zsh: source ./install-speedtest.sh
# A standalone "bash install-speedtest.sh" is also supported.

_speedtest_setup() {
    local sourced="$1" bin_dir rc_file shell_name

    if [ "$(id -u)" -eq 0 ]; then
        bin_dir="/usr/local/bin"
    else
        bin_dir="$HOME/.local/bin"
    fi

    if [ "$sourced" = yes ]; then
        if [ -n "${ZSH_VERSION:-}" ]; then
            shell_name=zsh
        else
            shell_name=bash
        fi
    else
        shell_name="${SHELL:-/bin/bash}"
    fi

    case "$shell_name" in
        zsh|*/zsh) rc_file="${ZDOTDIR:-$HOME}/.zshrc" ;;
        *) rc_file="$HOME/.bashrc" ;;
    esac

    # Isolate installation and temporary files from the interactive shell.
    (
        set -o pipefail
        fallback_version="1.3.0"

        for cmd in curl tar install mktemp grep sort tail; do
            command -v "$cmd" >/dev/null 2>&1 || {
                echo "Missing required command: $cmd" >&2
                exit 1
            }
        done

        case "$(uname -m)" in
            x86_64|amd64) arch="x86_64" ;;
            aarch64|arm64) arch="aarch64" ;;
            *) echo "Unsupported CPU architecture: $(uname -m)" >&2; exit 1 ;;
        esac

        url=$(curl -fsSL --max-time 20 -A "Mozilla/5.0" \
            https://www.speedtest.net/apps/cli |
            grep -oE "https://install\.speedtest\.net/app/cli/ookla-speedtest-[0-9]+(\.[0-9]+)+-linux-${arch}\.tgz" |
            sort -Vu | tail -n 1) || url=""

        if [ -z "$url" ]; then
            echo "Warning: could not discover the latest release. Using fallback version $fallback_version." >&2
            url="https://install.speedtest.net/app/cli/ookla-speedtest-${fallback_version}-linux-${arch}.tgz"
        fi

        echo "Downloading: $url"
        tmp_dir=$(mktemp -d) || exit 1
        trap 'rm -rf -- "$tmp_dir"' EXIT

        curl -fL --retry 3 "$url" -o "$tmp_dir/speedtest.tgz" || exit 1
        tar -xzf "$tmp_dir/speedtest.tgz" -C "$tmp_dir" speedtest || exit 1
        mkdir -p "$bin_dir" || exit 1
        install -m 755 "$tmp_dir/speedtest" "$bin_dir/speedtest" || exit 1

        "$bin_dir/speedtest" --version || exit 1

        if [ "$(id -u)" -ne 0 ]; then
            path_line='case "$PATH" in "$HOME/.local/bin"|"$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'
            if ! grep -Fqx "$path_line" "$rc_file" 2>/dev/null; then
                printf '\n%s\n' "$path_line" >> "$rc_file" || exit 1
            fi
        fi

        if ! grep -Fqx "alias sp='speedtest'" "$rc_file" 2>/dev/null; then
            printf "\nalias sp='speedtest'\n" >> "$rc_file" || exit 1
        fi
    ) || {
        echo "Speedtest installation failed." >&2
        return 1
    }

    # When sourced, these settings apply directly to the current terminal.
    case "$PATH" in
        "$bin_dir"|"$bin_dir:"*) ;;
        *) export PATH="$bin_dir:$PATH" ;;
    esac
    alias sp='speedtest'
    hash -r

    echo
    echo "Speedtest installed: $bin_dir/speedtest"
    if [ "$sourced" = yes ]; then
        echo "Ready. Run: sp"
    else
        printf 'To activate in the parent shell now, run: source %q\n' "$rc_file"
        echo "Next time, use source ./install-speedtest.sh for one-step activation."
    fi
}

# Detect whether invoked with source (Bash or Zsh) or separately.
if [ -n "${ZSH_VERSION:-}" ]; then
    case "${ZSH_EVAL_CONTEXT:-}" in
        *:file) _speedtest_setup yes ;;
        *) _speedtest_setup no ;;
    esac
elif [ "${BASH_SOURCE[0]}" != "$0" ]; then
    _speedtest_setup yes
else
    _speedtest_setup no
fi

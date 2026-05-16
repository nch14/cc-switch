#!/usr/bin/env bash
# Install (or uninstall) cc-switch into a system-style location and wire it into
# the user's shell rc file.
#
#   ./install.sh                            install with auto-detected shell
#   ./install.sh --rc ~/.zshrc              force a specific rc file
#   ./install.sh --install-dir ~/.bin       custom install dir
#   ./install.sh --uninstall                remove the source line and copied script

set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
SRC_SCRIPT="$SCRIPT_DIR/cc-switch.sh"
SRC_EXAMPLE="$SCRIPT_DIR/cc-switchrc.example"

INSTALL_DIR="${CCSWITCH_INSTALL_DIR:-$HOME/.local/bin}"
CONFIG_PATH="${CCSWITCH_CONFIG:-$HOME/.cc-switchrc}"
BEGIN_MARKER="# >>> cc-switch >>>"
END_MARKER="# <<< cc-switch <<<"

ACTION=install
RC_FILE=""

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

  --uninstall            Remove the source block from your rc file and delete
                         the installed script. The config file is kept.
  --rc PATH              Use PATH as the shell rc file (default: auto-detect).
  --install-dir PATH     Install the script into PATH (default: ~/.local/bin).
  -h, --help             Show this message.

Environment:
  CCSWITCH_INSTALL_DIR   Same as --install-dir.
  CCSWITCH_CONFIG        Path to user config (default: ~/.cc-switchrc).
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --uninstall)    ACTION=uninstall; shift ;;
        --rc)           RC_FILE="${2:-}"; shift 2 ;;
        --install-dir)  INSTALL_DIR="${2:-}"; shift 2 ;;
        -h|--help)      usage; exit 0 ;;
        *)              echo "unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done

DEST_SCRIPT="$INSTALL_DIR/cc-switch.sh"

if [ -z "$RC_FILE" ]; then
    case "${SHELL:-}" in
        */zsh)  RC_FILE="$HOME/.zshrc" ;;
        */bash)
            if [ -f "$HOME/.bashrc" ]; then
                RC_FILE="$HOME/.bashrc"
            else
                RC_FILE="$HOME/.bash_profile"
            fi
            ;;
        *)
            echo "Could not auto-detect shell from \$SHELL='${SHELL:-}'." >&2
            echo "Re-run with --rc <path> to pick an rc file." >&2
            exit 1
            ;;
    esac
fi

remove_block() {
    local f="$1"
    [ -f "$f" ] || return 0
    grep -qF "$BEGIN_MARKER" "$f" || return 0
    local tmp
    tmp=$(mktemp "${TMPDIR:-/tmp}/cc-switch-install.XXXXXX")
    awk -v begin="$BEGIN_MARKER" -v end="$END_MARKER" '
        $0 == begin { skip = 1; next }
        skip && $0 == end { skip = 0; next }
        !skip
    ' "$f" > "$tmp"
    mv "$tmp" "$f"
}

if [ "$ACTION" = "uninstall" ]; then
    if [ -f "$RC_FILE" ] && grep -qF "$BEGIN_MARKER" "$RC_FILE"; then
        echo "Removing cc-switch block from $RC_FILE"
        remove_block "$RC_FILE"
    else
        echo "No cc-switch block found in $RC_FILE (skipping rc edit)"
    fi
    if [ -e "$DEST_SCRIPT" ]; then
        echo "Removing $DEST_SCRIPT"
        rm -f "$DEST_SCRIPT"
    else
        echo "$DEST_SCRIPT not present (skipping)"
    fi
    echo
    echo "Done. Open a new shell to clear the 'cc-switch' function from your current session."
    echo "Note: $CONFIG_PATH was kept; delete it manually if you want it gone."
    exit 0
fi

if [ ! -f "$SRC_SCRIPT" ]; then
    echo "Source not found: $SRC_SCRIPT" >&2
    echo "Run this installer from the cc-switch repo directory." >&2
    exit 1
fi

mkdir -p "$INSTALL_DIR"
echo "Installing  $SRC_SCRIPT -> $DEST_SCRIPT"
install -m 0644 "$SRC_SCRIPT" "$DEST_SCRIPT"

if [ ! -e "$CONFIG_PATH" ]; then
    if [ -f "$SRC_EXAMPLE" ]; then
        echo "Creating    $CONFIG_PATH (from $SRC_EXAMPLE)"
        install -m 0600 "$SRC_EXAMPLE" "$CONFIG_PATH"
    fi
else
    echo "Keeping     $CONFIG_PATH (already exists)"
fi

mkdir -p "$(dirname "$RC_FILE")"
remove_block "$RC_FILE"
{
    printf '%s\n' "$BEGIN_MARKER"
    printf '[ -f "%s" ] && source "%s"\n' "$DEST_SCRIPT" "$DEST_SCRIPT"
    printf '%s\n' "$END_MARKER"
} >> "$RC_FILE"
echo "Wired into  $RC_FILE"

echo
echo "Done. Either open a new shell, or run:"
echo "    source \"$RC_FILE\""
echo
echo "Then:"
echo "    cc-switch list"
echo "    cc-switch on"

#!/bin/bash
# install-desktop-entry.sh - One-click desktop launcher for Palladium
# Creates a .desktop entry so plug-and-play.sh can be launched from the
# app menu / desktop. Safe to run repeatedly (idempotent).
set -e

BASE="$(cd "$(dirname "$0")/.." && pwd)"
LAUNCHER="$BASE/plug-and-play.sh"

if [ ! -f "$LAUNCHER" ]; then
    LAUNCHER="$BASE/start-palladium.sh"
fi

# --- Pick a terminal emulator to run the launcher in ---------------------
find_terminal() {
    for t in x-terminal-emulator gnome-terminal konsole xfce4-terminal \
             tilix lxterminal alacritty kitty wezterm xterm; do
        command -v "$t" &>/dev/null && { echo "$t"; return 0; }
    done
    return 1
}

TERM_CMD=""
if [ "$(uname)" = "Darwin" ]; then
    TERM_CMD="open -a Terminal '$LAUNCHER'"
else
    TERM_CMD="$(find_terminal || true)"
fi

if [ -z "$TERM_CMD" ]; then
    echo "No terminal emulator found."
    echo "Run manually: bash '$LAUNCHER'"
    exit 1
fi

# --- Build the desktop entry --------------------------------------------
APPS_DIR="$HOME/.local/share/applications"
mkdir -p "$APPS_DIR"
ENTRY="$APPS_DIR/palladium.desktop"

case "$TERM_CMD" in
    x-terminal-emulator) EXEC="sh -c \"x-terminal-emulator -e 'bash $LAUNCHER'\"" ;;
    gnome-terminal)      EXEC="sh -c \"gnome-terminal -- bash -c 'bash $LAUNCHER; exec bash'\"" ;;
    konsole)             EXEC="sh -c \"konsole --hold -e bash $LAUNCHER\"" ;;
    kitty)               EXEC="sh -c \"kitty --hold bash $LAUNCHER\"" ;;
    alacritty)           EXEC="sh -c \"alacritty -e bash $LAUNCHER\"" ;;
    tilix)               EXEC="sh -c \"tilix -e bash $LAUNCHER\"" ;;
    xfce4-terminal)      EXEC="sh -c \"xfce4-terminal -e bash $LAUNCHER\"" ;;
    lxterminal)          EXEC="sh -c \"lxterminal -e bash $LAUNCHER\"" ;;
    wezterm)             EXEC="sh -c \"wezterm start -- bash $LAUNCHER\"" ;;
    xterm)               EXEC="sh -c \"xterm -hold -e bash $LAUNCHER\"" ;;
esac

cat > "$ENTRY" << EOF
[Desktop Entry]
Type=Application
Name=Palladium
GenericName=Portable Server Manager
Comment=Plug in. Power up. Host anything.
Exec=$EXEC
Icon=utilities-terminal
Terminal=false
Categories=Utility;System;Network;
Keywords=server;docker;container;usb;portable;
EOF

chmod +x "$ENTRY"

if command -v update-desktop-database &>/dev/null; then
    update-desktop-database "$APPS_DIR" 2>/dev/null || true
fi

echo -e "\033[0;32m  Desktop entry installed:\033[0m $ENTRY"
echo -e "  Look for \033[1mPalladium\033[0m in your app menu."
echo ""
echo -e "  Launcher: $LAUNCHER"
echo -e "  Terminal: $TERM_CMD"
echo ""
echo -e "  Remove anytime:  rm '$ENTRY'"
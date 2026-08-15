#!/bin/bash
# web.sh - ZPX Service Dashboard (server-rendered web UI, no Docker required)

WEB_PORT=8090
WEB_SCRIPT="$PALLADIUM_HOME/dashboard.zpx"

web_launch() {
    local port="${1:-$WEB_PORT}"

    if [ ! -f "$WEB_SCRIPT" ]; then
        echo -e "${RED}ZPX dashboard not found: $WEB_SCRIPT${NC}"
        echo -e "  ${DIM}Expected at $PALLADIUM_HOME/dashboard.zpx${NC}"
        press_enter
        return
    fi

    if ! command -v zpx >/dev/null 2>&1; then
        echo -e "${RED}ZPX not found on PATH.${NC}"
        echo -e "  ${DIM}Install the ZPX language runtime (zpx-lang) to use the web dashboard.${NC}"
        press_enter
        return
    fi

    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Palladium Web Dashboard ═══${NC}"
    echo -e "  ${DIM}ZPX-powered service dashboard  ·  http://localhost:$port${NC}"
    echo ""

    # Reuse the CLI port for the dashboard when none given
    PALLADIUM_HOME="$PALLADIUM_HOME" PALLADIUM_DATA_DIR="$DATA_DIR" \
        zpx run "$WEB_SCRIPT" "$port"
}

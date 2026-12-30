#!/bin/bash
# services.sh - Service lifecycle management
# Includes plug-and-play runtime state so services resume when the drive is replugged.

RUNTIME_STATE_FILE="$DATA_DIR/.runtime-state"

# Record which services are currently running (used for plug-and-play resume)
record_runtime_state() {
    local tmp="${RUNTIME_STATE_FILE}.tmp"
    > "$tmp" 2>/dev/null || return 0
    for svc_dir in "$INSTALLED_DIR"/*/; do
        [ -d "$svc_dir" ] || continue
        local name
        name=$(basename "$svc_dir")
        if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${name}$"; then
            echo "$name" >> "$tmp"
        fi
    done
    mv "$tmp" "$RUNTIME_STATE_FILE" 2>/dev/null
    chmod 600 "$RUNTIME_STATE_FILE" 2>/dev/null
}

# Start services that were running when Palladium last shut down
resume_runtime_state() {
    [ -f "$RUNTIME_STATE_FILE" ] || return 0
    ensure_docker >/dev/null 2>&1 || return 0
    local to_resume=()
    while IFS= read -r name; do
        [ -z "$name" ] && continue
        [ -d "$INSTALLED_DIR/$name" ] || continue
        if ! docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${name}$"; then
            to_resume+=("$name")
        fi
    done < "$RUNTIME_STATE_FILE"

    if [ ${#to_resume[@]} -gt 0 ]; then
        echo -e "${SILVER}  Resuming your running services...${NC}"
        for name in "${to_resume[@]}"; do
            echo -e "  ${GREEN}→${NC} starting $name..."
            svc_start "$name" >/dev/null 2>&1 || \
                echo -e "  ${YELLOW}  could not start $name${NC}"
        done
        echo ""
    fi
}

svc_list_installed() {
    echo -e "${SILVER}Installed services:${NC}"
    echo ""
    local found=0
    for svc_dir in "$INSTALLED_DIR"/*/; do
        [ -d "$svc_dir" ] || continue
        local name
        name=$(basename "$svc_dir")
        local status="${RED}stopped${NC}"
        if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${name}$"; then
            status="${GREEN}running${NC}"
        fi
        local port=""
        [ -f "$svc_dir/.port" ] && port=" (port $(cat "$svc_dir/.port"))"
        echo -e "  $name  [$status]$port"
        found=1
    done
    [ $found -eq 0 ] && echo -e "  ${DIM}No services installed.${NC}"
}

svc_start() {
    local svc="$1"
    [ -z "$svc" ] && { echo -e "${RED}Service name required.${NC}"; return 1; }
    local d="$INSTALLED_DIR/$svc"
    [ ! -d "$d" ] && { echo -e "${RED}Service '$svc' not found.${NC}"; return 1; }
    ensure_docker || return 1
    cd "$d" || { echo -e "${RED}Cannot access $d${NC}"; return 1; }
    with_lock "service_${svc}" bash -c "
        echo -e '${GREEN}Starting $svc...${NC}'
        docker compose up -d 2>/dev/null || docker-compose up -d 2>/dev/null
    " && echo -e "${GREEN}$svc started.${NC}" || echo -e "${RED}Failed to start $svc${NC}"
    record_runtime_state
}

svc_stop() {
    local svc="$1"
    [ -z "$svc" ] && { echo -e "${RED}Service name required.${NC}"; return 1; }
    local d="$INSTALLED_DIR/$svc"
    [ ! -d "$d" ] && { echo -e "${RED}Service '$svc' not found.${NC}"; return 1; }
    cd "$d" || { echo -e "${RED}Cannot access $d${NC}"; return 1; }
    echo -e "${YELLOW}Stopping $svc...${NC}"
    docker compose down 2>/dev/null || docker-compose down 2>/dev/null
    echo -e "${GREEN}$svc stopped.${NC}"
    record_runtime_state
}

svc_status() {
    if [ -n "$1" ]; then
        [ ! -d "$INSTALLED_DIR/$1" ] && { echo -e "${RED}Not found.${NC}"; return 1; }
        cd "$INSTALLED_DIR/$1" || { echo -e "${RED}Cannot access directory${NC}"; return 1; }
        docker compose ps 2>/dev/null || docker-compose ps 2>/dev/null
    else
        echo -e "${SILVER}All services:${NC}"
        for d in "$INSTALLED_DIR"/*/; do
            [ -d "$d" ] || continue
            echo -e "${BOLD}$(basename "$d"):${NC}"
            cd "$d" || continue
            docker compose ps 2>/dev/null || docker-compose ps 2>/dev/null
            echo ""
        done
    fi
}

# Print launch URLs for all installed services
show_launch_urls() {
    local base_host="${1:-localhost}"
    local count=0
    echo -e "${SILVER}Your services:${NC}"
    echo ""
    for d in "$INSTALLED_DIR"/*/; do
        [ -d "$d" ] || continue
        local name
        name=$(basename "$d")
        [ -f "$d/.port" ] || continue
        local port
        port=$(cat "$d/.port")
        local state="${RED}stopped${NC}"
        docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${name}$" && state="${GREEN}running${NC}"
        printf "  %-28s %s  http://%s:%s\n" "$name" "$state" "$base_host" "$port"
        ((count++))
    done
    [ $count -eq 0 ] && echo -e "  ${DIM}No services installed. Try 'palladium starter'.${NC}"
    echo ""
    echo -e "  ${DIM}Tip: 'palladium status' shows container details.${NC}"
}

svc_urls() {
    # Prefer the LAN IP so URLs work from phones/other machines
    local ip="localhost"
    if command -v hostname &>/dev/null && hostname -I &>/dev/null 2>&1; then
        ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    fi
    show_launch_urls "$ip"
}

svc_logs() {
    local svc="$1"
    [ -z "$svc" ] && { echo -e "${RED}Service name required.${NC}"; return 1; }
    [ ! -d "$INSTALLED_DIR/$svc" ] && { echo -e "${RED}Not found.${NC}"; return 1; }
    cd "$INSTALLED_DIR/$svc" || { echo -e "${RED}Cannot access directory${NC}"; return 1; }
    docker compose logs -f --tail=100 2>/dev/null || docker-compose logs -f --tail=100
}

svc_remove() {
    local svc="$1"
    [ -z "$svc" ] && { echo -e "${RED}Service name required.${NC}"; return 1; }
    [ ! -d "$INSTALLED_DIR/$svc" ] && { echo -e "${RED}Not found.${NC}"; return 1; }
    cd "$INSTALLED_DIR/$svc" || { echo -e "${RED}Cannot access directory${NC}"; return 1; }
    echo -e "${YELLOW}Stopping $svc...${NC}"
    docker compose down -v 2>/dev/null || docker-compose down -v 2>/dev/null
    rm -rf "${INSTALLED_DIR:?}/${svc:?}"
    echo -e "${GREEN}$svc removed.${NC}"
}

svc_install() {
    local svc="$1"
    if [ -z "$svc" ]; then
        # No service name given — show install menu
        wizard_custom
        return
    fi

    # Check if already installed
    if [ -d "$INSTALLED_DIR/$svc" ]; then
        echo -e "${YELLOW}$svc is already installed. Starting it...${NC}"
        svc_start "$svc"
        return
    fi

    # Check service template
    local template="$SERVICES_DIR/$svc.yml"
    if [ -f "$template" ]; then
        wizard_install "$svc"
    else
        # Check marketplace
        local tool="$MARKETPLACE_DIR/$svc.tool"
        if [ -f "$tool" ]; then
            local image
            image=$(grep "^image:" "$tool" | head -1 | sed 's/^image: //')
            local port
            port=$(grep "^port:" "$tool" | head -1 | sed 's/^port: //')
            marketplace_install_tool "$svc" "$image" "$port"
        else
            echo -e "${RED}No template or marketplace entry for '$svc'.${NC}"
            echo -e "Use ${SILVER}palladium marketplace${NC} to browse available tools."
            return 1
        fi
    fi
}

svc_launch() {
    local svc="$1"
    if [ -z "$svc" ]; then
        show_banner
        echo -e "${YELLOW}Usage: palladium launch <service-name>${NC}"
        echo ""
        echo -e "  ${DIM}Launch installs and starts a service in one command.${NC}"
        echo ""
        echo -e "  ${DIM}Examples:${NC}"
        echo -e "  ${SILVER}palladium launch ollama${NC}    Install & start Ollama (local AI)"
        echo -e "  ${SILVER}palladium launch n8n${NC}       Install & start n8n (automation)"
        echo -e "  ${SILVER}palladium launch postgres${NC}  Install & start PostgreSQL"
        echo ""
        echo -e "  ${DIM}Browse all available tools: ${SILVER}palladium marketplace${NC}"
        return
    fi
    show_banner
    echo -e "${SILVER}Launching ${GREEN}$svc${NC}..."
    echo ""
    svc_install "$svc"
    if [ -d "$INSTALLED_DIR/$svc" ]; then
        svc_start "$svc"
    fi
}

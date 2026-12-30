#!/bin/bash
# Non-interactive install of a marketplace tool as a stack member
stack_install_tool() {
    local name="$1" image="$2" port="$3" vars="${4:-}"
    [ -z "$image" ] && return 1
    local target="$INSTALLED_DIR/$name"
    mkdir -p "$target/data"

    cat > "$target/docker-compose.yml" << COMPOSE
services:
  $name:
    image: $image
    container_name: $name
    restart: unless-stopped
    ports:
      - "$port:$port"
COMPOSE

    if [ -n "$vars" ]; then
        echo "    environment:" >> "$target/docker-compose.yml"
        IFS=',' read -ra ENV_ARRAY <<< "$vars"
        for e in "${ENV_ARRAY[@]}"; do
            local k="${e%%=*}"
            local v="${e#*=}"
            echo "      - $k=$v" >> "$target/docker-compose.yml"
        done
    fi

    echo "$port" > "$target/.port"
    cat > "$target/.meta" << EOF
service=marketplace
instance=$name
image=$image
port=$port
installed=$(date -Iseconds)
EOF

    pull_image_with_fallback "$image" "" "$target/docker-compose.yml" || { echo -e "${RED}    Failed to pull $image${NC}"; return 1; }
    cd "$target" || return 1
    if ! run_with_retry "docker compose up -d 2>/dev/null || docker-compose up -d 2>/dev/null" 2 3; then
        return 1
    fi
    health_check "$name" "http://localhost:$port" 10
}

# Guided "starter" flow - friendly first-run experience for the starter stack
starter_guided() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Palladium Starter ═══${NC}"
    echo ""
    echo -e "  ${DIM}This installs a ready-to-use automation hub:${NC}"
    echo -e "  ${GREEN}  • n8n${NC}   - visual workflow automation"
    echo -e "  ${GREEN}  • PostgreSQL${NC} - the database n8n stores data in"
    echo ""
    echo -e "  ${DIM}You'll create your admin account when you first open n8n.${NC}"
    echo ""

    if ! confirm "  Install the starter stack?" "y"; then
        echo -e "${YELLOW}Cancelled.${NC}"
        press_enter
        return
    fi

    stack_install "starter"

    echo ""
    echo -e "${SILVER}  What's next?${NC}"
    echo -e "  ${GREEN}  →${NC} Open n8n at http://localhost:5678 and create your account"
    echo -e "  ${GREEN}  →${NC} Build your first workflow, or explore the marketplace for more apps"
    echo ""
    press_enter
}

stack_install() {
    local stack="$1"
    local stack_file="$STACK_DIR/$stack.stack"

    if [ ! -f "$stack_file" ]; then
        echo -e "${RED}Stack '$stack' not found.${NC}"
        return 1
    fi

    clear 2>/dev/null || true
    local desc
    desc=$(grep "^# desc:" "$stack_file" | head -1 | sed 's/^# desc: //')
    local services
    services=$(grep "^# services:" "$stack_file" | head -1 | sed 's/^# services: //')

    echo -e "${SILVER}${BOLD}  ═══ Installing Stack: $stack ═══${NC}"
    echo ""
    echo -e "  ${DIM}$desc${NC}"
    echo -e "  ${DIM}Services: $services${NC}"
    echo ""

    # Safety checks
    check_docker_available || { press_enter; return; }
    check_storage "$PALLADIUM_HOME" || { press_enter; return; }

    local stack_name
    stack_name=$(prompt_value "  Stack name" "$stack")

    echo ""
    echo -e "${SILVER}  This will install:${NC}"

    local svc_list=()
    while IFS= read -r line; do
        [[ "$line" =~ ^# ]] && continue
        [[ -z "$line" ]] && continue
        local svc_name
        svc_name=$(echo "$line" | cut -d'|' -f1)
        local svc_port
        svc_port=$(echo "$line" | cut -d'|' -f2)
        svc_list+=("$line")
        echo -e "    ${GREEN}$svc_name${NC} on port $svc_port"
    done < <(grep -v "^#" "$stack_file" | grep -v "^$")

    echo ""

    if ! confirm "  Install this stack?"; then
        echo -e "${YELLOW}Cancelled.${NC}"
        press_enter
        return
    fi

    echo ""

    local installed_count=0
    local total=${#svc_list[@]}
    local failed=0

    for entry in "${svc_list[@]}"; do
        local svc_name
        svc_name=$(echo "$entry" | cut -d'|' -f1)
        local svc_port
        svc_port=$(echo "$entry" | cut -d'|' -f2)
        local instance="${stack_name}-${svc_name}"

        ((installed_count++))
        echo -e "${SILVER}  [$installed_count/$total] Installing $svc_name...${NC}"

        if [ ! -f "$SERVICES_DIR/$svc_name.yml" ]; then
            if [ -f "$MARKETPLACE_DIR/$svc_name.tool" ]; then
                local tool_image tool_port tool_vars
                tool_image=$(grep "^image:" "$MARKETPLACE_DIR/$svc_name.tool" | head -1 | sed 's/^image: //')
                tool_port=$(grep "^port:" "$MARKETPLACE_DIR/$svc_name.tool" | head -1 | sed 's/^port: //')
                tool_vars=$(grep "^vars:" "$MARKETPLACE_DIR/$svc_name.tool" | head -1 | sed 's/^vars: //')
                stack_install_tool "$instance" "$tool_image" "${tool_port:-$svc_port}" "$tool_vars" || {
                    echo -e "${RED}    Failed to install $svc_name. Skipping.${NC}"
                    ((failed++))
                    continue
                }
                echo -e "${GREEN}    $svc_name running on port ${tool_port:-$svc_port}${NC}"
                echo ""
                continue
            fi
            echo -e "${RED}    Template '$svc_name' not found. Skipping.${NC}"
            ((failed++))
            continue
        fi

        # Check if already exists
        if [ -d "$INSTALLED_DIR/$instance" ]; then
            echo -e "${YELLOW}    '$instance' already exists. Skipping.${NC}"
            continue
        fi

        local target="$INSTALLED_DIR/$instance"
        mkdir -p "$target/data"
        cp "$SERVICES_DIR/$svc_name.yml" "$target/docker-compose.yml"

        sed_inplace "s/\${PORT}/$svc_port/g" "$target/docker-compose.yml"

        case "$svc_name" in
            n8n)
                local n8n_pg_pass
                n8n_pg_pass=$(generate_password)
                sed_inplace "s/\${N8N_USER:-admin}/admin/g" "$target/docker-compose.yml"
                sed_inplace "s/\${N8N_PASSWORD:-changeme}/admin/g" "$target/docker-compose.yml"
                sed_inplace "s/\${TZ:-UTC}/UTC/g" "$target/docker-compose.yml"
                sed_inplace "s/\${POSTGRES_PASSWORD:-changeme}/$n8n_pg_pass/g" "$target/docker-compose.yml"
                ;;
            postgres)
                local pg_pass
                pg_pass=$(generate_password)
                sed_inplace "s/\${POSTGRES_USER:-admin}/admin/g" "$target/docker-compose.yml"
                sed_inplace "s/\${POSTGRES_PASSWORD:-changeme}/$pg_pass/g" "$target/docker-compose.yml"
                sed_inplace "s/\${POSTGRES_DB:-mydb}/$stack_name/g" "$target/docker-compose.yml"
                ;;
        esac

        echo "$svc_port" > "$target/.port"
        cat > "$target/.meta" << EOF
service=$svc_name
instance=$instance
stack=$stack_name
port=$svc_port
EOF

        # Pull with fallback
        local image
        image=$(grep "image:" "$target/docker-compose.yml" | head -1 | awk '{print $2}' | sed 's/"//g')
        if [ -n "$image" ]; then
            pull_image_with_fallback "$image" "" "$target/docker-compose.yml" || {
                echo -e "${RED}    Failed to pull $image. Skipping.${NC}"
                ((failed++))
                continue
            }
        fi

        cd "$target" || return 1
        if run_with_retry "docker compose up -d 2>/dev/null || docker-compose up -d 2>/dev/null" 2 3; then
            echo -e "${GREEN}    $svc_name running on port $svc_port${NC}"
            health_check "$instance" "http://localhost:$svc_port" 10 || \
                echo -e "${YELLOW}    ($svc_name is starting - check soon)${NC}"
        else
            echo -e "${RED}    $svc_name failed to start${NC}"
            ((failed++))
        fi
        echo ""
    done

    echo -e "${GREEN}  ═══════════════════════════════════════${NC}"
    if [ $failed -eq 0 ]; then
        echo -e "${GREEN}  Stack '$stack_name' installed!${NC}"
    else
        echo -e "${YELLOW}  Stack '$stack_name' installed with $failed issue(s)${NC}"
    fi
    echo -e "${GREEN}  ═══════════════════════════════════════${NC}"
    echo ""

    echo -e "${SILVER}  Your services:${NC}"
    for entry in "${svc_list[@]}"; do
        local svc_name
        svc_name=$(echo "$entry" | cut -d'|' -f1)
        local svc_port
        svc_port=$(echo "$entry" | cut -d'|' -f2)
        local instance="${stack_name}-${svc_name}"
        if [ -d "$INSTALLED_DIR/$instance" ]; then
            echo -e "    ${GREEN}$svc_name${NC}  →  http://localhost:$svc_port"
        else
            echo -e "    ${RED}$svc_name${NC}  →  failed to install"
        fi
    done

    echo ""

    # Auto-open first service
    if [ ${#svc_list[@]} -gt 0 ]; then
        local first_port
        first_port=$(echo "${svc_list[0]}" | cut -d'|' -f2)
        local url="http://localhost:$first_port"
        echo -e "${DIM}  Opening $url...${NC}"
        if command -v xdg-open &>/dev/null; then
            xdg-open "$url" 2>/dev/null &
        elif command -v open &>/dev/null; then
            open "$url" 2>/dev/null &
        elif command -v google-chrome &>/dev/null; then
            google-chrome "$url" 2>/dev/null &
        elif command -v chromium-browser &>/dev/null; then
            chromium-browser "$url" 2>/dev/null &
        fi

        if command -v qrencode &>/dev/null; then
            echo ""
            echo -e "${SILVER}  Scan for mobile access:${NC}"
            qrencode -t ANSIUTF8 "$url" 2>/dev/null | sed 's/^/  /'
        fi
    fi

    echo ""
    press_enter
}

#!/bin/bash
# clone.sh - Clone/migrate full setup between drives

# Runtime/transient data that should never be cloned between drives
CLONE_EXCLUDES=(
    "data/backups"
    "data/monitor"
    "data/api.pid"
    "data/api.log"
    "data/api_server.py"
    "data/nodes.conf"
    "data/agent_install.sh"
    "data/.runtime-state"
    "data/caddy"
    "*.log"
    ".git"
)

# Pre-flight: verify the target exists, is writable, and has enough space
clone_preflight() {
    local target="$1"
    [ -z "$target" ] && { echo -e "${RED}Target path required.${NC}"; return 1; }
    [ -d "$target" ] || { echo -e "${RED}Target not found: $target${NC}"; return 1; }
    [ -w "$target" ] || { echo -e "${RED}Target not writable: $target${NC}"; return 1; }

    local source_mb
    source_mb=$(du -sm "$PALLADIUM_HOME" 2>/dev/null | awk '{print $1}')
    local target_free_mb
    target_free_mb=$(df -m "$target" 2>/dev/null | awk 'NR==2 {print $4}')
    [ -z "$source_mb" ] && source_mb=0
    [ -z "$target_free_mb" ] && target_free_mb=0

    echo ""
    echo -e "  Source size: ${BOLD}${source_mb}MB${NC}"
    echo -e "  Target free: ${BOLD}${target_free_mb}MB${NC}"
    echo ""

    if [ "$target_free_mb" -lt "$source_mb" ]; then
        echo -e "  ${RED}Not enough space on target.${NC}"
        echo -e "  ${DIM}Needed: ${source_mb}MB | Available: ${target_free_mb}MB${NC}"
        return 1
    fi
    echo -e "  ${GREEN}✓ Space check passed${NC}"
    return 0
}

clone_menu() {
    if ! license_is_feature_available "multi_node"; then
        license_prompt_upgrade "multi_node" "enterprise"
        return
    fi

    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Clone & Migrate ═══${NC}"
    echo ""
    echo -e "  ${DIM}Copy your entire Palladium setup to another drive.${NC}"
    echo ""
    echo -e "  ${BOLD}[1]${NC}  ${GREEN}Clone to another drive${NC}"
    echo -e "  ${BOLD}[2]${NC}  ${GREEN}Clone from another drive${NC}"
    echo -e "  ${BOLD}[3]${NC}  ${GREEN}Full backup (all data)${NC}"
    echo -e "  ${BOLD}[4]${NC}  ${GREEN}Full restore${NC}"
    echo -e "  ${BOLD}[5]${NC}  ${GREEN}Compare drives${NC}"
    echo -e "  ${BOLD}[0]${NC}  Back"
    echo ""
    read -r -p "  Select: " choice
    case $choice in
        1) clone_to ;;
        2) clone_from ;;
        3) full_backup ;;
        4) full_restore ;;
        5) compare_drives ;;
        0) return ;;
    esac
}

clone_to() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Clone to Another Drive ═══${NC}"
    echo ""

    # Show available drives
    show_usb_info

    local target
    target=$(prompt_value "  Target drive path (e.g. /media/user/MYUSB)")
    [ -z "$target" ] && return

    if [ ! -d "$target" ]; then
        echo -e "${RED}Target not found: $target${NC}"
        press_enter; return
    fi

    # Check space
    local source_size
    source_size=$(du -sh "$PALLADIUM_HOME" 2>/dev/null | cut -f1)
    local target_free
    target_free=$(df -m "$target" 2>/dev/null | awk 'NR==2 {print $4}')

    echo ""
    echo -e "  Source size: ${BOLD}$source_size${NC}"
    echo -e "  Target free: ${BOLD}${target_free}MB${NC}"
    echo ""

    if ! clone_preflight "$target"; then
        echo -e "${RED}  Pre-flight check failed. Clone aborted.${NC}"
        press_enter; return
    fi

    if ! confirm "  Clone Palladium to $target?"; then return; fi

    echo ""
    echo -e "${YELLOW}Cloning...${NC}"

    # Copy everything except transient/runtime data
    if command -v rsync &>/dev/null; then
        local excl=()
        for e in "${CLONE_EXCLUDES[@]}"; do excl+=(--exclude="$e"); done
        rsync -a --progress "${excl[@]}" "$PALLADIUM_HOME/" "$target/palladium/" 2>/dev/null || \
        rsync -a --progress "$PALLADIUM_HOME/" "$target/palladium/" 2>/dev/null
    else
        cp -rv "$PALLADIUM_HOME" "$target/palladium" 2>/dev/null
    fi

    chmod +x "$target/palladium/palladium"
    chmod +x "$target/palladium/install.sh"

    echo ""
    echo -e "${GREEN}  ═══════════════════════════════════${NC}"
    echo -e "${GREEN}  Clone complete!${NC}"
    echo -e "${GREEN}  Target: $target/palladium${NC}"
    echo -e "  ${DIM}Excluded runtime data: backups, monitor logs, api state${NC}"
    echo -e "${GREEN}  ═══════════════════════════════════${NC}"
    press_enter
}

clone_from() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Clone from Another Drive ═══${NC}"
    echo ""

    local source
    source=$(prompt_value "  Source drive path")
    [ -z "$source" ] && return

    if [ ! -d "$source/palladium" ]; then
        echo -e "${RED}No Palladium found at $source/palladium${NC}"
        press_enter; return
    fi

    echo -e "${YELLOW}This will merge/overwrite your current setup.${NC}"
    if ! confirm "  Continue?" "n"; then return; fi

    echo -e "${YELLOW}Cloning...${NC}"
    rsync -av --progress "$source/palladium/" "$PALLADIUM_HOME/" 2>/dev/null || \
    cp -rv "$source/palladium/"* "$PALLADIUM_HOME/" 2>/dev/null

    echo -e "${GREEN}Clone complete!${NC}"
    press_enter
}

full_backup() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Full Backup ═══${NC}"
    echo ""

    local backup_dir="$DATA_DIR/backups"
    mkdir -p "$backup_dir"
    local backup_file
    backup_file="$backup_dir/full-backup-$(date +%Y%m%d_%H%M%S).tar.gz"

    local total_size
    total_size=$(du -sh "$PALLADIUM_HOME" 2>/dev/null | cut -f1)
    echo -e "  Total size: ${BOLD}$total_size${NC}"
    echo ""

    if ! confirm "  Create full backup?"; then return; fi

    echo -e "${YELLOW}Creating full backup...${NC}"

    # Stop services for consistency
    for svc_dir in "$INSTALLED_DIR"/*/; do
        [ -d "$svc_dir" ] || continue
        local name
        name=$(basename "$svc_dir")
        docker compose -f "$svc_dir/docker-compose.yml" down 2>/dev/null
    done

    cd "$PALLADIUM_HOME/.." || return 1
    local excl=()
    for e in "${CLONE_EXCLUDES[@]}"; do excl+=(--exclude="$e"); done
    tar czf "$backup_file" "${excl[@]}" palladium/ 2>/dev/null

    # Restart services
    for svc_dir in "$INSTALLED_DIR"/*/; do
        [ -d "$svc_dir" ] || continue
        cd "$svc_dir" || return 1
        docker compose up -d 2>/dev/null || docker-compose up -d 2>/dev/null
    done

    local backup_size
    backup_size=$(du -sh "$backup_file" 2>/dev/null | cut -f1)
    echo ""
    echo -e "${GREEN}Full backup created: $backup_file ($backup_size)${NC}"
    press_enter
}

full_restore() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Full Restore ═══${NC}"
    echo ""

    local backups=()
    local i=1
    for f in "$DATA_DIR/backups"/full-backup-*.tar.gz; do
        [ -f "$f" ] || continue
        backups+=("$f")
        local size
        size=$(du -sh "$f" 2>/dev/null | cut -f1)
        echo -e "  ${BOLD}[$i]${NC}  $(basename "$f") ($size)"
        ((i++))
    done

    [ ${#backups[@]} -eq 0 ] && { echo -e "  ${DIM}No full backups found.${NC}"; press_enter; return; }

    echo -e "  ${BOLD}[0]${NC}  Back"
    echo ""
    read -r -p "  Select backup: " choice
    [ "$choice" = "0" ] && return

    local selected
    selected="${backups[$((choice-1))]}"
    echo -e "${RED}This will REPLACE your current setup!${NC}"
    if ! confirm "  Are you sure?" "n"; then return; fi

    echo -e "${YELLOW}Restoring...${NC}"
    cd "$PALLADIUM_HOME/.." || return 1
    tar xzf "$selected" 2>/dev/null

    echo -e "${GREEN}Full restore complete!${NC}"
    echo -e "${DIM}You may need to restart services.${NC}"
    press_enter
}

compare_drives() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Compare Drives ═══${NC}"
    echo ""

    local source
    source=$(prompt_value "  Source drive path")
    local target
    target=$(prompt_value "  Target drive path")

    echo ""
    echo -e "${SILVER}Source:${NC}"
    du -sh "$source/palladium" 2>/dev/null || echo "  Not found"
    ls "$source/palladium/data/installed" 2>/dev/null | sed 's/^/  /'

    echo ""
    echo -e "${SILVER}Target:${NC}"
    du -sh "$target/palladium" 2>/dev/null || echo "  Not found"
    ls "$target/palladium/data/installed" 2>/dev/null | sed 's/^/  /'

    echo ""
    echo -e "${SILVER}Differences:${NC}"
    diff <(ls "$source/palladium/data/installed" 2>/dev/null) <(ls "$target/palladium/data/installed" 2>/dev/null) 2>/dev/null || echo "  (comparison shown above)"

    press_enter
}

clone_to_drive() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Clone to Drive ═══${NC}"
    echo ""

    local target
    target=$(prompt_value "  Target path")
    [ -z "$target" ] && return

    if [ ! -d "$target" ]; then
        echo -e "${RED}Target does not exist: $target${NC}"
        press_enter
        return
    fi

    if ! clone_preflight "$target"; then
        echo -e "${RED}  Pre-flight check failed. Clone aborted.${NC}"
        press_enter
        return
    fi

    if ! confirm "  Clone to $target?"; then return; fi

    echo -e "${YELLOW}Cloning Palladium to $target...${NC}"
    if command -v rsync &>/dev/null; then
        local excl=()
        for e in "${CLONE_EXCLUDES[@]}"; do excl+=(--exclude="$e"); done
        rsync -a --progress "${excl[@]}" "$PALLADIUM_HOME/" "$target/palladium/" 2>/dev/null
    else
        cp -ra "$PALLADIUM_HOME" "$target/palladium" 2>/dev/null
    fi

    echo -e "${GREEN}Clone complete.${NC}"
    press_enter
}

clone_from_drive() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Clone from Drive ═══${NC}"
    echo ""

    local source
    source=$(prompt_value "  Source path containing palladium")
    [ -z "$source" ] && return

    if [ ! -d "$source" ]; then
        echo -e "${RED}Source not found: $source${NC}"
        press_enter
        return
    fi

    echo -e "${YELLOW}Cloning from $source...${NC}"
    rsync -av --progress "$source/" "$PALLADIUM_HOME/" 2>/dev/null || \
    cp -ra "$source"/* "$PALLADIUM_HOME/" 2>/dev/null

    echo -e "${GREEN}Clone complete.${NC}"
    press_enter
}

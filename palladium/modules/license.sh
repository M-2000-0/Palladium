#!/bin/bash
# license.sh - License validation, activation, and feature gating
#
# Dual License: Apache 2.0 (non-commercial) + Commercial (paid)
# License tiers: free, pro, enterprise
# Validation: offline (HMAC checksum) + optional online (license server)

LICENSE_FILE="$DATA_DIR/.license"
LICENSE_KEY_FILE="$DATA_DIR/.license_key"
LICENSE_CACHE_DIR="$DATA_DIR/.license_cache"
LICENSE_CACHE_TTL=604800  # 7 days in seconds
LICENSE_GRACE_PERIOD=2592000  # 30 days in seconds
LICENSE_SERVER_URL="https://api.palladium.dev/v1/license"

# HMAC secret for offline key validation (obfuscated, not cryptographically secure against RE)
_LICENSE_HMAC_SECRET="palladium-license-hmac-secret-2024"

# Feature-to-tier mapping
# Usage: FEATURES_TIER_MAP[feature_name]="tier_required"
declare -A FEATURES_TIER_MAP=(
    ["ai_toolkit"]="pro"
    ["advanced_monitoring"]="pro"
    ["advanced_networking"]="pro"
    ["custom_stacks"]="pro"
    ["multi_node"]="enterprise"
    ["rbac"]="enterprise"
    ["audit_logging"]="enterprise"
    ["priority_support"]="enterprise"
)

# Feature display names
declare -A FEATURE_DISPLAY_NAMES=(
    ["ai_toolkit"]="AI Toolkit"
    ["advanced_monitoring"]="Advanced Monitoring"
    ["advanced_networking"]="Advanced Networking"
    ["custom_stacks"]="Custom Stacks"
    ["multi_node"]="Multi-Node / Clone"
    ["rbac"]="RBAC / SSO"
    ["audit_logging"]="Audit Logging"
    ["priority_support"]="Priority Support"
)

# ─── License Key Format ─────────────────────────────────────────────
# PALD-XXXX-XXXX-XXXX-XXXX-XXXX (25 alphanumeric chars, 5 groups)
# Encodes: tier (1 char), expiry (4 chars), payload (14 chars), checksum (6 chars)

# Generate a machine-specific fingerprint (for binding)
license_get_machine_id() {
    local raw=""
    # Hostname
    raw+="$(hostname 2>/dev/null || echo 'unknown')"
    # MAC address (first non-loopback)
    if command -v ip &>/dev/null; then
        raw+="$(ip link show 2>/dev/null | grep -A1 'state UP' | grep 'link/ether' | awk '{print $2}' | head -1)"
    elif command -v ifconfig &>/dev/null; then
        raw+="$(ifconfig 2>/dev/null | grep -A1 'flags.*UP' | grep 'ether' | awk '{print $2}' | head -1)"
    fi
    # Disk serial (first non-removable)
    if command -v lsblk &>/dev/null; then
        raw+="$(lsblk -dno SERIAL,NAME 2>/dev/null | grep -v 'loop\|sr\|ram' | head -1 | awk '{print $1}')"
    fi
    # Fallback: user + home
    raw+="$(whoami 2>/dev/null)"
    raw+="$(echo "$HOME" 2>/dev/null)"

    printf '%s' "$raw" | sha256sum 2>/dev/null | cut -d' ' -f1 | head -c 16
}

# Compute HMAC-SHA256
_license_hmac() {
    local data="$1"
    if command -v openssl &>/dev/null; then
        printf '%s' "$data" | openssl dgst -sha256 -hmac "$_LICENSE_HMAC_SECRET" 2>/dev/null | awk '{print $NF}'
    elif command -v python3 &>/dev/null; then
        printf '%s' "$data" | python3 -c "import hmac,hashlib,sys; print(hmac.new(b'$_LICENSE_HMAC_SECRET',sys.stdin.buffer.read(),hashlib.sha256).hexdigest())" 2>/dev/null
    else
        # Fallback: simple hash (less secure)
        printf '%s' "${data}${_LICENSE_HMAC_SECRET}" | sha256sum 2>/dev/null | cut -d' ' -f1
    fi
}

# Validate license key format
license_validate_format() {
    local key="$1"
    # Format: PALD-XXXX-XXXX-XXXX-XXXX-XXXX
    [[ "$key" =~ ^PALD-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$ ]]
}

# Extract tier from key
license_parse_tier() {
    local key="$1"
    local encoded="${key:5:1}"  # First char after PALD-
    case "$encoded" in
        F) echo "free" ;;
        P) echo "pro" ;;
        E) echo "enterprise" ;;
        *) echo "unknown" ;;
    esac
}

# Extract expiry from key (encoded as days since epoch)
license_parse_expiry() {
    local key="$1"
    local encoded="${key:7:4}"  # 4 chars after tier
    # Decode base36
    local val=0
    local chars="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    for (( i=0; i<${#encoded}; i++ )); do
        local c="${encoded:$i:1}"
        local idx
        idx=$(echo "${chars}" | grep -o ".\{${c}\}" | wc -c)
        val=$(( val * 36 + idx - 1 ))
    done
    # Convert days since epoch to epoch
    echo $(( val * 86400 ))
}

# Validate key checksum
license_validate_checksum() {
    local key="$1"
    local data_part="${key:0:19}"  # PALD-XXXX-XXXX-XXXX-XXXX (without last group)
    local expected_checksum="${key:20:5}"
    local computed
    computed=$(_license_hmac "$data_part")
    local computed_prefix="${computed:0:5}"
    [[ "$computed_prefix" == "$expected_checksum" ]]
}

# Validate key offline
license_validate_offline() {
    local key="$1"

    # Format check
    if ! license_validate_format "$key"; then
        echo "invalid_format"
        return 1
    fi

    # Checksum check
    if ! license_validate_checksum "$key"; then
        echo "invalid_checksum"
        return 1
    fi

    # Expiry check
    local expiry_epoch
    expiry_epoch=$(license_parse_expiry "$key")
    local now_epoch
    now_epoch=$(date +%s)
    if [ "$expiry_epoch" -gt 0 ] && [ "$now_epoch" -gt "$expiry_epoch" ]; then
        echo "expired"
        return 1
    fi

    # Tier check
    local tier
    tier=$(license_parse_tier "$key")
    echo "$tier"
    return 0
}

# Validate key online against license server
license_validate_online() {
    local key="$1"
    local machine_id
    machine_id=$(license_get_machine_id)

    if ! command -v curl &>/dev/null; then
        return 1
    fi

    local response
    response=$(curl -s --max-time 10 \
        -X POST "$LICENSE_SERVER_URL/validate" \
        -H "Content-Type: application/json" \
        -d "{\"key\":\"$key\",\"machine_id\":\"$machine_id\"}" 2>/dev/null)

    if [ -z "$response" ]; then
        return 1
    fi

    # Parse JSON response (minimal parser, no jq dependency)
    local valid
    valid=$(echo "$response" | grep -o '"valid":[a-z]*' | cut -d: -f2)
    local tier
    tier=$(echo "$response" | grep -o '"tier":"[^"]*"' | cut -d'"' -f4)
    local expires
    expires=$(echo "$response" | grep -o '"expires":"[^"]*"' | cut -d'"' -f4)

    if [ "$valid" = "true" ] && [ -n "$tier" ]; then
        # Cache the result
        mkdir -p "$LICENSE_CACHE_DIR"
        cat > "$LICENSE_CACHE_DIR/online_validation.json" << EOF
{
    "key_hash": "$(_license_hmac "$key")",
    "tier": "$tier",
    "expires": "$expires",
    "validated_at": "$(date +%s)",
    "machine_id": "$machine_id"
}
EOF
        echo "$tier"
        return 0
    fi

    return 1
}

# Check online cache (within TTL)
license_check_online_cache() {
    local cache_file="$LICENSE_CACHE_DIR/online_validation.json"
    [ -f "$cache_file" ] || return 1

    local validated_at
    validated_at=$(grep -o '"validated_at":[0-9]*' "$cache_file" | cut -d: -f2)
    local now
    now=$(date +%s)
    local age
    age=$(( now - validated_at ))

    if [ "$age" -gt "$LICENSE_CACHE_TTL" ]; then
        return 1  # Cache expired
    fi

    local tier
    tier=$(grep -o '"tier":"[^"]*"' "$cache_file" | cut -d'"' -f4)
    [ -n "$tier" ] && echo "$tier"
}

# Master license check: offline → online → cache
license_check() {
    # Try local file first
    if [ -f "$LICENSE_KEY_FILE" ]; then
        local key
        key=$(cat "$LICENSE_KEY_FILE" 2>/dev/null)
        if [ -n "$key" ]; then
            # Offline validation
            local tier
            tier=$(license_validate_offline "$key")
            if [ $? -eq 0 ] && [ -n "$tier" ]; then
                echo "$tier"
                return 0
            fi

            # Online validation (non-blocking)
            tier=$(license_validate_online "$key" 2>/dev/null)
            if [ $? -eq 0 ] && [ -n "$tier" ]; then
                echo "$tier"
                return 0
            fi

            # Check online cache
            tier=$(license_check_online_cache)
            if [ $? -eq 0 ] && [ -n "$tier" ]; then
                echo "$tier"
                return 0
            fi

            # Grace period check (if offline validation failed recently)
            local cache_file="$LICENSE_CACHE_DIR/online_validation.json"
            if [ -f "$cache_file" ]; then
                local validated_at
                validated_at=$(grep -o '"validated_at":[0-9]*' "$cache_file" | cut -d: -f2)
                local now
                now=$(date +%s)
                local age
                age=$(( now - validated_at ))
                if [ "$age" -lt "$LICENSE_GRACE_PERIOD" ]; then
                    local cached_tier
                    cached_tier=$(grep -o '"tier":"[^"]*"' "$cache_file" | cut -d'"' -f4)
                    [ -n "$cached_tier" ] && echo "$cached_tier"
                    return 0
                fi
            fi
        fi
    fi

    # No valid license found
    echo "free"
    return 1
}

# Get current license tier (cached for session)
LICENSE_TIER_CACHE=""
license_get_tier() {
    if [ -z "$LICENSE_TIER_CACHE" ]; then
        LICENSE_TIER_CACHE=$(license_check)
    fi
    echo "$LICENSE_TIER_CACHE"
}

# Check if a specific feature is available for current tier
license_is_feature_available() {
    local feature="$1"
    local current_tier
    current_tier=$(license_get_tier)

    # Free tier gets nothing extra
    if [ "$current_tier" = "free" ]; then
        return 1
    fi

    # Enterprise gets everything
    if [ "$current_tier" = "enterprise" ]; then
        return 0
    fi

    # Pro gets pro features
    local required_tier="${FEATURES_TIER_MAP[$feature]}"
    if [ "$required_tier" = "pro" ] && [ "$current_tier" = "pro" ]; then
        return 0
    fi

    # Feature requires higher tier
    return 1
}

# ─── Activation ──────────────────────────────────────────────────────

license_activate() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Activate License ═══${NC}"
    echo ""
    echo -e "  ${DIM}Enter your Palladium license key.${NC}"
    echo -e "  ${DIM}Format: PALD-XXXX-XXXX-XXXX-XXXX-XXXX${NC}"
    echo ""

    local key
    key=$(prompt_value "  License key")
    [ -z "$key" ] && return

    # Normalize: uppercase
    key=$(echo "$key" | tr '[:lower:]' '[:upper:]')

    echo ""
    echo -e "${YELLOW}Validating license key...${NC}"

    # Offline validation
    local tier
    tier=$(license_validate_offline "$key")
    local offline_valid=$?

    if [ $offline_valid -eq 0 ] && [ -n "$tier" ]; then
        echo -e "${GREEN}License validated offline!${NC}"
        echo -e "  Tier: ${BOLD}$tier${NC}"
    else
        echo -e "${YELLOW}Offline validation failed. Trying online...${NC}"
        tier=$(license_validate_online "$key" 2>/dev/null)
        if [ $? -eq 0 ] && [ -n "$tier" ]; then
            echo -e "${GREEN}License validated online!${NC}"
            echo -e "  Tier: ${BOLD}$tier${NC}"
        else
            echo -e "${RED}Invalid license key.${NC}"
            echo -e "  ${DIM}Error: $tier${NC}"
            echo ""
            echo -e "  ${DIM}Get a license key at: https://palladium.dev/pricing${NC}"
            press_enter
            return 1
        fi
    fi

    # Store the key
    printf '%s' "$key" > "$LICENSE_KEY_FILE"
    chmod 600 "$LICENSE_KEY_FILE"

    # Also store tier info in license file
    cat > "$LICENSE_FILE" << EOF
tier=$tier
key_hash=$(_license_hmac "$key")
activated=$(date -Iseconds)
machine_id=$(license_get_machine_id)
EOF
    chmod 600 "$LICENSE_FILE"

    # Reset tier cache
    LICENSE_TIER_CACHE=""

    echo ""
    echo -e "${GREEN}  ═══════════════════════════════════════${NC}"
    echo -e "${GREEN}  License activated successfully!${NC}"
    echo -e "${GREEN}  Tier: $tier${NC}"
    echo -e "${GREEN}  ═══════════════════════════════════════${NC}"
    echo ""
    press_enter
}

license_deactivate() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Deactivate License ═══${NC}"
    echo ""

    if [ ! -f "$LICENSE_KEY_FILE" ]; then
        echo -e "${YELLOW}No license is currently active.${NC}"
        press_enter
        return
    fi

    echo -e "${YELLOW}This will remove your license key and revert to the free tier.${NC}"
    echo ""

    if ! confirm "  Deactivate license?"; then
        return
    fi

    rm -f "$LICENSE_KEY_FILE" "$LICENSE_FILE"
    rm -rf "$LICENSE_CACHE_DIR"
    LICENSE_TIER_CACHE=""

    echo -e "${GREEN}License deactivated.${NC}"
    press_enter
}

license_show() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ License Status ═══${NC}"
    echo ""

    local tier
    tier=$(license_get_tier)

    case "$tier" in
        free)
            echo -e "  ${SILVER}Tier:${NC}        ${DIM}Free${NC}"
            echo -e "  ${SILVER}Status:${NC}      ${YELLOW}No active license${NC}"
            echo ""
            echo -e "  ${DIM}Free tier includes:${NC}"
            echo -e "    ${GREEN}✓${NC} Install & manage services"
            echo -e "    ${GREEN}✓${NC} Marketplace"
            echo -e "    ${GREEN}✓${NC} Pre-built stacks"
            echo -e "    ${GREEN}✓${NC} Secrets vault"
            echo -e "    ${GREEN}✓${NC} Backup & restore"
            echo -e "    ${GREEN}✓${NC} Basic monitoring"
            echo ""
            echo -e "  ${DIM}Upgrade for:${NC}"
            echo -e "    ${YELLOW}○${NC} AI Toolkit (Pro)"
            echo -e "    ${YELLOW}○${NC} Advanced Monitoring (Pro)"
            echo -e "    ${YELLOW}○${NC} Advanced Networking (Pro)"
            echo -e "    ${YELLOW}○${NC} Multi-Node / RBAC (Enterprise)"
            ;;
        pro|enterprise)
            echo -e "  ${SILVER}Tier:${NC}        ${GREEN}${BOLD}$(echo "$tier" | tr '[:lower:]' '[:upper:]')${NC}"
            echo -e "  ${SILVER}Status:${NC}      ${GREEN}Active${NC}"

            if [ -f "$LICENSE_FILE" ]; then
                local activated
                activated=$(grep "^activated=" "$LICENSE_FILE" | cut -d= -f2-)
                [ -n "$activated" ] && echo -e "  ${SILVER}Activated:${NC}   $activated"
            fi

            echo ""
            echo -e "  ${DIM}Included features:${NC}"
            echo -e "    ${GREEN}✓${NC} Install & manage services"
            echo -e "    ${GREEN}✓${NC} Marketplace"
            echo -e "    ${GREEN}✓${NC} Pre-built stacks"
            echo -e "    ${GREEN}✓${NC} Secrets vault"
            echo -e "    ${GREEN}✓${NC} Backup & restore"
            echo -e "    ${GREEN}✓${NC} Basic monitoring"
            echo -e "    ${GREEN}✓${NC} AI Toolkit"
            echo -e "    ${GREEN}✓${NC} Advanced Monitoring"
            echo -e "    ${GREEN}✓${NC} Advanced Networking"
            echo -e "    ${GREEN}✓${NC} Custom Stacks"
            if [ "$tier" = "enterprise" ]; then
                echo -e "    ${GREEN}✓${NC} Multi-Node / Clone"
                echo -e "    ${GREEN}✓${NC} RBAC / SSO"
                echo -e "    ${GREEN}✓${NC} Audit Logging"
                echo -e "    ${GREEN}✓${NC} Priority Support"
            fi
            ;;
        *)
            echo -e "  ${SILVER}Tier:${NC}        ${YELLOW}Unknown${NC}"
            ;;
    esac

    echo ""
    press_enter
}

# ─── Upgrade Prompt ──────────────────────────────────────────────────

license_prompt_upgrade() {
    local feature="$1"
    local required_tier="${2:-pro}"
    local display_name="${FEATURE_DISPLAY_NAMES[$feature]:-$feature}"

    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ Premium Feature ═══${NC}"
    echo ""
    echo -e "  ${YELLOW}$display_name${NC} requires a ${BOLD}$required_tier${NC} license."
    echo ""
    echo -e "  ${BOLD}[1]${NC}  Activate license key"
    echo -e "  ${BOLD}[2]${NC}  Learn more / Purchase"
    echo -e "  ${BOLD}[0]${NC}  Back"
    echo ""
    read -r -p "  Select: " choice
    case $choice in
        1) license_activate ;;
        2)
            echo -e "${DIM}Opening https://palladium.dev/pricing ...${NC}"
            if command -v xdg-open &>/dev/null; then
                xdg-open "https://palladium.dev/pricing" 2>/dev/null &
            elif command -v open &>/dev/null; then
                open "https://palladium.dev/pricing" 2>/dev/null &
            elif command -v start &>/dev/null; then
                start "https://palladium.dev/pricing" 2>/dev/null &
            fi
            press_enter
            ;;
        0) return ;;
    esac
}

# ─── Menu ────────────────────────────────────────────────────────────

license_menu() {
    clear 2>/dev/null || true
    echo -e "${SILVER}${BOLD}  ═══ License ═══${NC}"
    echo ""

    local tier
    tier=$(license_get_tier)

    case "$tier" in
        free)
            echo -e "  ${SILVER}Tier:${NC}        ${DIM}Free${NC}"
            echo -e "  ${SILVER}Status:${NC}      ${YELLOW}No active license${NC}"
            ;;
        pro|enterprise)
            echo -e "  ${SILVER}Tier:${NC}        ${GREEN}${BOLD}$(echo "$tier" | tr '[:lower:]' '[:upper:]')${NC}"
            echo -e "  ${SILVER}Status:${NC}      ${GREEN}Active${NC}"
            ;;
    esac

    echo ""
    echo -e "  ${BOLD}[1]${NC}  Activate license key"
    echo -e "  ${BOLD}[2]${NC}  View license details"
    echo -e "  ${BOLD}[3]${NC}  Deactivate license"
    echo -e "  ${BOLD}[4]${NC}  Upgrade plan"
    echo -e "  ${BOLD}[0]${NC}  Back"
    echo ""
    read -r -p "  Select: " choice
    case $choice in
        1) license_activate ;;
        2) license_show ;;
        3) license_deactivate ;;
        4)
            echo -e "${DIM}Opening https://palladium.dev/pricing ...${NC}"
            if command -v xdg-open &>/dev/null; then
                xdg-open "https://palladium.dev/pricing" 2>/dev/null &
            elif command -v open &>/dev/null; then
                open "https://palladium.dev/pricing" 2>/dev/null &
            elif command -v start &>/dev/null; then
                start "https://palladium.dev/pricing" 2>/dev/null &
            fi
            press_enter
            ;;
        0) return ;;
    esac
}

# ─── Status Bar Helper ───────────────────────────────────────────────

license_status_bar() {
    local tier
    tier=$(license_get_tier)
    case "$tier" in
        free)       echo -e "${DIM}[Free]${NC}" ;;
        pro)        echo -e "${GREEN}[Pro]${NC}" ;;
        enterprise) echo -e "${MAGENTA}[Enterprise]${NC}" ;;
        *)          echo -e "${DIM}[?]${NC}" ;;
    esac
}

# ─── Initialization ──────────────────────────────────────────────────

license_init() {
    mkdir -p "$LICENSE_CACHE_DIR"

    # Check license on first load (non-blocking)
    if [ -f "$LICENSE_KEY_FILE" ]; then
        LICENSE_TIER_CACHE=$(license_check 2>/dev/null)
    else
        LICENSE_TIER_CACHE="free"
    fi
}

# Run initialization when sourced
license_init

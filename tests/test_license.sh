#!/bin/bash
# test_license.sh - Unit tests for license.sh
#
# Usage: bash tests/test_license.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PALLADIUM_DIR="$(dirname "$SCRIPT_DIR")"
MODULES_DIR="$PALLADIUM_DIR/modules"
DATA_DIR="$PALLADIUM_DIR/data"

# Minimal stubs for missing functions
confirm() { return 0; }
prompt_value() { echo "test"; }
prompt_password() { echo "testpass"; }
press_enter() { :; }
find_docker_cli() { return 1; }
detect_usb_drive() { return 1; }

# Source core first (defines colors)
source "$MODULES_DIR/core.sh"

# Source license
source "$MODULES_DIR/license.sh"

# Test counters
PASS=0
FAIL=0

assert() {
    local desc="$1"
    local result="$2"
    local expected="$3"
    if [ "$result" = "$expected" ]; then
        echo -e "  ${GREEN}PASS${NC} $desc"
        ((PASS++))
    else
        echo -e "  ${RED}FAIL${NC} $desc (got: '$result', expected: '$expected')"
        ((FAIL++))
    fi
}

assert_true() {
    local desc="$1"
    local result="$2"
    if [ "$result" -eq 0 ]; then
        echo -e "  ${GREEN}PASS${NC} $desc"
        ((PASS++))
    else
        echo -e "  ${RED}FAIL${NC} $desc (returned non-zero)"
        ((FAIL++))
    fi
}

assert_false() {
    local desc="$1"
    local result="$2"
    if [ "$result" -ne 0 ]; then
        echo -e "  ${GREEN}PASS${NC} $desc"
        ((PASS++))
    else
        echo -e "  ${RED}FAIL${NC} $desc (returned zero)"
        ((FAIL++))
    fi
}

# ─── Test: Format Validation ────────────────────────────────────────

echo ""
echo -e "${SILVER}${BOLD}  ═══ License Tests ═══${NC}"
echo ""
echo -e "${SILVER}Format Validation:${NC}"

# Valid format
license_validate_format "PALD-P001-ABCD-1234-EFGH-5678" && r=0 || r=1
assert_true "Valid format accepted" "$r"

# Invalid: wrong prefix
license_validate_format "XXXX-P001-ABCD-1234-EFGH" && r=0 || r=1
assert_false "Wrong prefix rejected" "$r"

# Invalid: too short
license_validate_format "PALD-P001-ABCD" && r=0 || r=1
assert_false "Too short rejected" "$r"

# Invalid: lowercase
license_validate_format "pald-p001-abcd-1234-efgh-5678" && r=0 || r=1
assert_false "Lowercase rejected" "$r"

# Invalid: special chars
license_validate_format "PALD-P001-ABCD-1234-@#$%-5678" && r=0 || r=1
assert_false "Special chars rejected" "$r"

# ─── Test: Tier Parsing ─────────────────────────────────────────────

echo ""
echo -e "${SILVER}Tier Parsing:${NC}"

tier=$(license_parse_tier "PALD-P001-ABCD-1234-EFGH-5678")
assert "Pro tier parsed correctly" "$tier" "pro"

tier=$(license_parse_tier "PALD-E001-ABCD-1234-EFGH-5678")
assert "Enterprise tier parsed correctly" "$tier" "enterprise"

tier=$(license_parse_tier "PALD-F001-ABCD-1234-EFGH-5678")
assert "Free tier parsed correctly" "$tier" "free"

# ─── Test: Machine ID ───────────────────────────────────────────────

echo ""
echo -e "${SILVER}Machine ID:${NC}"

machine_id=$(license_get_machine_id)
assert_true "Machine ID is generated" $?
assert_true "Machine ID is not empty" $([ -n "$machine_id" ] && echo 0 || echo 1)

machine_id2=$(license_get_machine_id)
assert "Machine ID is consistent" "$machine_id" "$machine_id2"

# ─── Test: HMAC ─────────────────────────────────────────────────────

echo ""
echo -e "${SILVER}HMAC:${NC}"

hmac1=$(_license_hmac "test_data")
hmac2=$(_license_hmac "test_data")
assert "HMAC is deterministic" "$hmac1" "$hmac2"

hmac3=$(_license_hmac "other_data")
assert_true "HMAC differs for different input" $([ "$hmac1" != "$hmac3" ] && echo 0 || echo 1)

# ─── Test: Feature Gating ───────────────────────────────────────────

echo ""
echo -e "${SILVER}Feature Gating:${NC}"

# Test with free tier (no license file)
rm -f "$LICENSE_KEY_FILE" "$LICENSE_FILE"
LICENSE_TIER_CACHE=""
LICENSE_TIER_CACHE=$(license_check)

tier=$(license_get_tier)
assert "Default tier is free" "$tier" "free"

license_is_feature_available "ai_toolkit" && r=0 || r=1
assert_false "AI toolkit not available on free" "$r"

license_is_feature_available "multi_node" && r=0 || r=1
assert_false "Multi-node not available on free" "$r"

# ─── Test: Status Bar ───────────────────────────────────────────────

echo ""
echo -e "${SILVER}Status Bar:${NC}"

LICENSE_TIER_CACHE="free"
status=$(license_status_bar 2>/dev/null)
assert_true "Status bar returns output for free" $([ -n "$status" ] && echo 0 || echo 1)

LICENSE_TIER_CACHE="pro"
status=$(license_status_bar 2>/dev/null)
assert_true "Status bar returns output for pro" $([ -n "$status" ] && echo 0 || echo 1)

LICENSE_TIER_CACHE="enterprise"
status=$(license_status_bar 2>/dev/null)
assert_true "Status bar returns output for enterprise" $([ -n "$status" ] && echo 0 || echo 1)

# ─── Test: Feature Map ──────────────────────────────────────────────

echo ""
echo -e "${SILVER}Feature Map:${NC}"

assert "AI toolkit requires pro" "${FEATURES_TIER_MAP[ai_toolkit]}" "pro"
assert "Advanced monitoring requires pro" "${FEATURES_TIER_MAP[advanced_monitoring]}" "pro"
assert "Advanced networking requires pro" "${FEATURES_TIER_MAP[advanced_networking]}" "pro"
assert "Custom stacks requires pro" "${FEATURES_TIER_MAP[custom_stacks]}" "pro"
assert "Multi-node requires enterprise" "${FEATURES_TIER_MAP[multi_node]}" "enterprise"
assert "RBAC requires enterprise" "${FEATURES_TIER_MAP[rbac]}" "enterprise"
assert "Audit logging requires enterprise" "${FEATURES_TIER_MAP[audit_logging]}" "enterprise"
assert "Priority support requires enterprise" "${FEATURES_TIER_MAP[priority_support]}" "enterprise"

# ─── Test: Feature Display Names ────────────────────────────────────

echo ""
echo -e "${SILVER}Feature Display Names:${NC}"

assert "AI toolkit display name" "${FEATURE_DISPLAY_NAMES[ai_toolkit]}" "AI Toolkit"
assert "Multi-node display name" "${FEATURE_DISPLAY_NAMES[multi_node]}" "Multi-Node / Clone"
assert "RBAC display name" "${FEATURE_DISPLAY_NAMES[rbac]}" "RBAC / SSO"

# ─── Test: License Key Storage ──────────────────────────────────────

echo ""
echo -e "${SILVER}License Key Storage:${NC}"

# Clean up test data
rm -f "$LICENSE_KEY_FILE" "$LICENSE_FILE"
rm -rf "$LICENSE_CACHE_DIR"

assert_true "License files cleaned up" $([ ! -f "$LICENSE_KEY_FILE" ] && echo 0 || echo 1)

# ─── Results ─────────────────────────────────────────────────────────

echo ""
echo -e "${SILVER}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "  ${GREEN}Passed: $PASS${NC}"
if [ $FAIL -gt 0 ]; then
    echo -e "  ${RED}Failed: $FAIL${NC}"
else
    echo -e "  ${GREEN}Failed: 0${NC}"
fi
echo -e "${SILVER}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# Cleanup
LICENSE_TIER_CACHE=""
rm -f "$LICENSE_KEY_FILE" "$LICENSE_FILE"
rm -rf "$LICENSE_CACHE_DIR"

if [ $FAIL -gt 0 ]; then
    exit 1
fi

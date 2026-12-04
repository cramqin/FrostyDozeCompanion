#!/system/bin/sh
# DozeScope — On-demand action script for toggling Doze / Frosty protections
# Usage:
#   sh action.sh android_doze <pkg> <on|off>
#   sh action.sh frosty_doze  <pkg> <on|off>
#   sh action.sh frosty_ram   <pkg> <on|off>
#   sh action.sh frosty_patch <pkg> <on|off>
#   sh action.sh bg_restrict  <pkg> <on|off>   (appops RUN_ANY_IN_BACKGROUND)
#   sh action.sh bucket       <pkg> <active|working_set|frequent|rare|restricted>
#   sh action.sh protect_all  <pkg>
#   sh action.sh preset       <pkg> <overnight|notify|keepalive|maxsave|default>
#   sh action.sh batch <subaction> <val_or_dash> <pkg1> [pkg2 ...]

ACTION="$1"
FROSTY_CFG="/data/adb/modules/Frosty/config"

validate_pkg() {
    case "$1" in
        ""|*[!a-zA-Z0-9._]*) return 1 ;;
        *) return 0 ;;
    esac
}

list_add() {
    file="$1"
    pkg="$2"
    mkdir -p "$(dirname "$file")" 2>/dev/null
    [ -f "$file" ] || : > "$file"
    if ! grep -Fxq "$pkg" "$file" 2>/dev/null; then
        if [ -s "$file" ]; then
            last_char=$(tail -c 1 "$file" 2>/dev/null | wc -l)
            [ "$last_char" -eq 0 ] && printf '\n' >> "$file"
        fi
        printf '%s\n' "$pkg" >> "$file"
    fi
}

list_remove() {
    file="$1"
    pkg="$2"
    [ -f "$file" ] || return 0
    tmp="${file}.dozescope.$$"
    grep -Fxv "$pkg" "$file" > "$tmp" 2>/dev/null || true
    mv "$tmp" "$file"
}

apply_one() {
    act="$1"
    pkg="$2"
    val="$3"
    case "$act" in
        android_doze)
            if [ "$val" = "on" ]; then
                dumpsys deviceidle whitelist "+$pkg" >/dev/null 2>&1
            elif [ "$val" = "off" ]; then
                dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
            else
                return 2
            fi
            ;;
        frosty_doze)
            [ -d "$FROSTY_CFG" ] || return 3
            if [ "$val" = "on" ]; then
                list_add "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
            elif [ "$val" = "off" ]; then
                list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
            else
                return 2
            fi
            ;;
        frosty_ram)
            [ -d "$FROSTY_CFG" ] || return 3
            if [ "$val" = "on" ]; then
                list_add "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
            elif [ "$val" = "off" ]; then
                list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
            else
                return 2
            fi
            ;;
        frosty_patch)
            [ -d "$FROSTY_CFG" ] || return 3
            if [ "$val" = "on" ]; then
                list_add "$FROSTY_CFG/doze_patches.txt" "$pkg"
                list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
            elif [ "$val" = "off" ]; then
                list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
            else
                return 2
            fi
            ;;
        bg_restrict)
            case "$val" in
                on) cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND ignore >/dev/null 2>&1 ;;
                off) cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1 ;;
                *) return 4 ;;
            esac
            ;;
        bucket)
            case "$val" in
                active|working_set|frequent|rare|restricted)
                    case "$val" in
                        frequent|rare|restricted)
                            # An Android doze exemption pins the app to bucket 5, so drop it
                            dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                            [ -d "$FROSTY_CFG" ] && list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                            ;;
                    esac
                    am set-standby-bucket "$pkg" "$val" >/dev/null 2>&1
                    ;;
                *)
                    return 4
                    ;;
            esac
            ;;
        protect_all)
            apply_one preset "$pkg" overnight
            ;;
        preset)
            # Frosty-specific steps are skipped when Frosty is not installed
            case "$val" in
                overnight)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    # Full protection: runs freely while screen is off
                    dumpsys deviceidle whitelist "+$pkg" >/dev/null 2>&1
                    am set-standby-bucket "$pkg" active >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_add "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_add "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
                    fi
                    ;;
                notify)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    # Gets pushes/jobs on time but can still be RAM-cleaned
                    dumpsys deviceidle whitelist "+$pkg" >/dev/null 2>&1
                    am set-standby-bucket "$pkg" active >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_add "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
                    fi
                    ;;
                keepalive)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    # Never force-stopped, but still subject to normal Doze
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_add "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
                    fi
                    am set-standby-bucket "$pkg" working_set >/dev/null 2>&1
                    ;;
                maxsave)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND ignore >/dev/null 2>&1
                    # Maximum battery saving: no exemptions, strictest bucket
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                        list_add "$FROSTY_CFG/doze_patches.txt" "$pkg"
                    fi
                    am set-standby-bucket "$pkg" restricted >/dev/null 2>&1
                    ;;
                restrict)
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND ignore >/dev/null 2>&1
                    am set-standby-bucket "$pkg" restricted >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
                    fi
                    ;;
                battery_saver|default)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    # Remove all custom protections; let Android decide
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
                    fi
                    am set-standby-bucket "$pkg" working_set >/dev/null 2>&1
                    ;;
                *)
                    return 4
                    ;;
            esac
            ;;
        *)
            return 5
            ;;
    esac
    return 0
}

# Batch mode: sh action.sh batch <subaction> <val_or_dash> <pkg1> [pkg2 ...]
if [ "$ACTION" = "batch" ]; then
    SUB="$2"
    VAL="$3"
    shift 3 2>/dev/null || { echo '{"ok":false,"error":"missing_args"}'; exit 1; }
    COUNT=0
    for p in "$@"; do
        validate_pkg "$p" || continue
        apply_one "$SUB" "$p" "$VAL"
        rc=$?
        if [ "$rc" -eq 3 ]; then
            echo '{"ok":false,"error":"frosty_not_installed"}'
            exit 1
        elif [ "$rc" -ne 0 ]; then
            echo '{"ok":false,"error":"invalid_batch_action"}'
            exit 1
        fi
        COUNT=$((COUNT + 1))
    done
    printf '{"ok":true,"count":%d}\n' "$COUNT"
    exit 0
fi

# Single-app mode
PKG="$2"
VAL="$3"
if ! validate_pkg "$PKG"; then
    echo '{"ok":false,"error":"invalid_package"}'
    exit 1
fi

apply_one "$ACTION" "$PKG" "$VAL"
RC=$?
case "$RC" in
    0) ;;
    2) echo '{"ok":false,"error":"invalid_value"}'; exit 1 ;;
    3) echo '{"ok":false,"error":"frosty_not_installed"}'; exit 1 ;;
    4) echo '{"ok":false,"error":"invalid_bucket"}'; exit 1 ;;
    *) echo '{"ok":false,"error":"unknown_action"}'; exit 1 ;;
esac

# Return fresh single-app state
BUCKET=$(am get-standby-bucket "$PKG" 2>/dev/null | tr -d '\r\n ')
case "$BUCKET" in
    ''|*[!0-9]*) BUCKET=-1 ;;
esac

AW=0
AW_LINE=$(dumpsys deviceidle whitelist 2>/dev/null | grep ",${PKG}," | head -n 1)
case "$AW_LINE" in
    user,*) AW=1 ;;
    system,*) AW=2 ;;
    system-excidle,*) AW=3 ;;
esac

FD=0; FR=0; FP=0
if [ -d "$FROSTY_CFG" ]; then
    grep -Fxq "$PKG" "$FROSTY_CFG/doze_whitelist.txt" 2>/dev/null && FD=1
    grep -Fxq "$PKG" "$FROSTY_CFG/ram_clean_whitelist.txt" 2>/dev/null && FR=1
    grep -Fxq "$PKG" "$FROSTY_CFG/doze_patches.txt" 2>/dev/null && FP=1
fi

BR=0
cmd appops get "$PKG" RUN_ANY_IN_BACKGROUND 2>/dev/null | grep -q "ignore" && BR=1

printf '{"ok":true,"p":"%s","b":%d,"aw":%d,"fd":%d,"fr":%d,"fp":%d,"br":%d}\n' "$PKG" "$BUCKET" "$AW" "$FD" "$FR" "$FP" "$BR"

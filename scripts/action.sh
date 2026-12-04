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

set_hyperos_bg() {
    # $1=pkg $2=bgControl (noRestrict|miuiAuto|restrictBg|noBg)
    _pkg="$1"
    _bg="$2"
    _uri="content://com.miui.powerkeeper.configure/userTable"
    _has=$(content query --uri "$_uri" --projection pkgName --where "pkgName='$_pkg' AND userId=0" 2>/dev/null | grep -c "Row:")
    if [ "$_bg" = "restrictBg" ]; then
        if [ "$_has" -gt 0 ] 2>/dev/null; then
            content update --uri "$_uri" --where "pkgName='$_pkg' AND userId=0" --bind "bgControl:s:$_bg" --bind "bgDelayMin:i:10" >/dev/null 2>&1
        else
            content insert --uri "$_uri" --bind "userId:i:0" --bind "pkgName:s:$_pkg" --bind "bgControl:s:$_bg" --bind "bgDelayMin:i:10" >/dev/null 2>&1
        fi
    else
        if [ "$_has" -gt 0 ] 2>/dev/null; then
            content update --uri "$_uri" --where "pkgName='$_pkg' AND userId=0" --bind "bgControl:s:$_bg" >/dev/null 2>&1
        else
            content insert --uri "$_uri" --bind "userId:i:0" --bind "pkgName:s:$_pkg" --bind "bgControl:s:$_bg" >/dev/null 2>&1
        fi
    fi
}

apply_one() {
    act="$1"
    pkg="$2"
    val="$3"
    case "$act" in
        battery_mode)
            case "$val" in
                no_restrict)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    set_hyperos_bg "$pkg" noRestrict
                    dumpsys deviceidle whitelist "+$pkg" >/dev/null 2>&1
                    am set-standby-bucket "$pkg" active >/dev/null 2>&1
                    ;;
                battery_saver)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    set_hyperos_bg "$pkg" miuiAuto
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    am set-standby-bucket "$pkg" working_set >/dev/null 2>&1
                    ;;
                close_10m)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    set_hyperos_bg "$pkg" restrictBg
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    am set-standby-bucket "$pkg" rare >/dev/null 2>&1
                    ;;
                restrict)
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND ignore >/dev/null 2>&1
                    set_hyperos_bg "$pkg" noBg
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    am set-standby-bucket "$pkg" restricted >/dev/null 2>&1
                    ;;
                *)
                    return 4
                    ;;
            esac
            ;;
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
            # Frosty-specific steps are only for Protect Overnight (or cleared on other presets)
            case "$val" in
                overnight)
                    # HyperOS: No restrictions + Android Doze WL + Frosty Doze & RAM WL
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    set_hyperos_bg "$pkg" noRestrict
                    dumpsys deviceidle whitelist "+$pkg" >/dev/null 2>&1
                    am set-standby-bucket "$pkg" active >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_add "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_add "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/doze_patches.txt" "$pkg"
                    fi
                    ;;
                battery_saver|default)
                    # HyperOS: Battery saver (recommended / default) — no Frosty overrides
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    set_hyperos_bg "$pkg" miuiAuto
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                    fi
                    am set-standby-bucket "$pkg" working_set >/dev/null 2>&1
                    ;;
                maxsave)
                    # HyperOS: Close apps after 10 min of background activity — no Frosty overrides
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND default >/dev/null 2>&1
                    set_hyperos_bg "$pkg" restrictBg
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                    fi
                    am set-standby-bucket "$pkg" rare >/dev/null 2>&1
                    ;;
                restrict)
                    # HyperOS: Restrict background apps — no Frosty overrides
                    cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND ignore >/dev/null 2>&1
                    set_hyperos_bg "$pkg" noBg
                    dumpsys deviceidle whitelist "-$pkg" >/dev/null 2>&1
                    if [ -d "$FROSTY_CFG" ]; then
                        list_remove "$FROSTY_CFG/doze_whitelist.txt" "$pkg"
                        list_remove "$FROSTY_CFG/ram_clean_whitelist.txt" "$pkg"
                    fi
                    am set-standby-bucket "$pkg" restricted >/dev/null 2>&1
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


# Export mode: sh action.sh export [file_path]
if [ "$ACTION" = "export" ]; then
    OUT_FILE="${2:-/storage/emulated/0/Download/DozeScope-backup.json}"
    OUT_DIR=$(dirname "$OUT_FILE")
    mkdir -p "$OUT_DIR" 2>/dev/null
    WORK="/data/local/tmp/dozescope_exp_$$"
    mkdir -p "$WORK"

    dumpsys deviceidle whitelist 2>/dev/null | tr -d '\r' | awk -F',' '/^user,/{print $2}' > "$WORK/aw.txt"
    cmd appops query-op --user 0 RUN_ANY_IN_BACKGROUND ignore 2>/dev/null | tr -d '\r' > "$WORK/br.txt"
    content query --uri content://com.miui.powerkeeper.configure/userTable --projection pkgName:bgControl --where "userId=0" 2>/dev/null | tr -d '\r' > "$WORK/mc.txt"

    if [ -d "$FROSTY_CFG" ]; then
        cat "$FROSTY_CFG/doze_whitelist.txt" 2>/dev/null | tr -d '\r' > "$WORK/fd.txt"
        cat "$FROSTY_CFG/ram_clean_whitelist.txt" 2>/dev/null | tr -d '\r' > "$WORK/fr.txt"
        cat "$FROSTY_CFG/doze_patches.txt" 2>/dev/null | tr -d '\r' > "$WORK/fp.txt"
    else
        : > "$WORK/fd.txt"; : > "$WORK/fr.txt"; : > "$WORK/fp.txt"
    fi

    TS=$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || echo "")
    awk -v ts="$TS" -v f_aw="$WORK/aw.txt" -v f_br="$WORK/br.txt" -v f_mc="$WORK/mc.txt" -v f_fd="$WORK/fd.txt" -v f_fr="$WORK/fr.txt" -v f_fp="$WORK/fp.txt" '
    function trim(x) { gsub(/^[ \t]+|[ \t]+$/, "", x); return x }
    function read_arr(path, arr,   line, n) {
        n = 0
        while ((getline line < path) > 0) {
            sub(/#.*/, "", line)
            line = trim(line)
            if (line != "") arr[++n] = line
        }
        close(path)
        return n
    }
    function emit_arr(name, arr, n,   i) {
        printf "  \"%s\": [", name
        for (i = 1; i <= n; i++) {
            if (i > 1) printf ","
            printf "\"%s\"", arr[i]
        }
        printf "]"
    }
    BEGIN {
        n_aw = read_arr(f_aw, aw)
        n_br = read_arr(f_br, br)
        n_fd = read_arr(f_fd, fd)
        n_fr = read_arr(f_fr, fr)
        n_fp = read_arr(f_fp, fp)
        n_mc = 0
        while ((getline line < f_mc) > 0) {
            if (match(line, /pkgName=[^, ]+/)) {
                mp = substr(line, RSTART+8, RLENGTH-8)
                if (match(line, /bgControl=[^, ]+/)) {
                    mb = substr(line, RSTART+10, RLENGTH-10)
                    if (mb != "" && mb != "miuiAuto") {
                        mc_p[++n_mc] = mp
                        mc_v[n_mc] = mb
                    }
                }
            }
        }
        close(f_mc)

        printf "{\n"
        printf "  \"version\": 1,\n"
        printf "  \"exportedAt\": \"%s\",\n", ts
        emit_arr("aw", aw, n_aw); printf ",\n"
        emit_arr("br", br, n_br); printf ",\n"
        emit_arr("fd", fd, n_fd); printf ",\n"
        emit_arr("fr", fr, n_fr); printf ",\n"
        emit_arr("fp", fp, n_fp); printf ",\n"
        printf "  \"mc\": {"
        for (i = 1; i <= n_mc; i++) {
            if (i > 1) printf ","
            printf "\"%s\":\"%s\"", mc_p[i], mc_v[i]
        }
        printf "}\n"
        printf "}\n"
    }' > "$OUT_FILE"
    RC=$?
    TOTAL=$(grep -o '"[a-zA-Z0-9._-]*"' "$OUT_FILE" 2>/dev/null | wc -l)
    rm -rf "$WORK"
    if [ "$RC" -eq 0 ] && [ -s "$OUT_FILE" ]; then
        printf '{"ok":true,"path":"%s"}
' "$OUT_FILE"
        exit 0
    else
        echo '{"ok":false,"error":"export_failed"}'
        exit 1
    fi
fi

# Import mode: sh action.sh import <file_path>
if [ "$ACTION" = "import" ]; then
    IN_FILE="${2:-/storage/emulated/0/Download/DozeScope-backup.json}"
    if [ ! -f "$IN_FILE" ]; then
        echo '{"ok":false,"error":"file_not_found"}'
        exit 1
    fi
    WORK="/data/local/tmp/dozescope_imp_$$"
    mkdir -p "$WORK"
    pm list packages 2>/dev/null | tr -d '\r' | sed 's/^package://' > "$WORK/installed.txt"
    dumpsys deviceidle whitelist 2>/dev/null | tr -d '\r' | awk -F',' '/^user,/{print $2}' > "$WORK/cur_aw.txt"
    cmd appops query-op --user 0 RUN_ANY_IN_BACKGROUND ignore 2>/dev/null | tr -d '\r' > "$WORK/cur_br.txt"
    content query --uri content://com.miui.powerkeeper.configure/userTable --projection pkgName:bgControl --where "userId=0" 2>/dev/null | tr -d '\r' > "$WORK/cur_mc.txt"

    if [ -d "$FROSTY_CFG" ]; then
        cat "$FROSTY_CFG/doze_whitelist.txt" 2>/dev/null | tr -d '\r' > "$WORK/cur_fd.txt"
        cat "$FROSTY_CFG/ram_clean_whitelist.txt" 2>/dev/null | tr -d '\r' > "$WORK/cur_fr.txt"
        cat "$FROSTY_CFG/doze_patches.txt" 2>/dev/null | tr -d '\r' > "$WORK/cur_fp.txt"
    else
        : > "$WORK/cur_fd.txt"; : > "$WORK/cur_fr.txt"; : > "$WORK/cur_fp.txt"
    fi

    # Parse JSON and diff against current state in a single awk pass
    awk -v f_inst="$WORK/installed.txt" -v f_aw="$WORK/cur_aw.txt" -v f_br="$WORK/cur_br.txt" -v f_mc="$WORK/cur_mc.txt" \
        -v f_fd="$WORK/cur_fd.txt" -v f_fr="$WORK/cur_fr.txt" -v f_fp="$WORK/cur_fp.txt" -v out_dir="$WORK" '
    function load_set(path, arr,   line) {
        while ((getline line < path) > 0) {
            sub(/#.*/, "", line)
            gsub(/^[ \t]+|[ \t]+$/, "", line)
            if (line != "") arr[line] = 1
        }
        close(path)
    }
    BEGIN {
        load_set(f_inst, inst)
        load_set(f_aw, c_aw)
        load_set(f_br, c_br)
        load_set(f_fd, c_fd)
        load_set(f_fr, c_fr)
        load_set(f_fp, c_fp)
        while ((getline line < f_mc) > 0) {
            if (match(line, /pkgName=[^, ]+/)) {
                mp = substr(line, RSTART+8, RLENGTH-8)
                c_mc_has[mp] = 1
                if (match(line, /bgControl=[^, ]+/)) {
                    c_mc[mp] = substr(line, RSTART+10, RLENGTH-10)
                }
            }
        }
        close(f_mc)
    }
    { txt = txt " " $0 }
    END {
        gsub(/[\r\n]/, " ", txt)
        applied = 0; skipped = 0
        f_ops = out_dir "/ops.txt"
        f_aw_add = out_dir "/aw_add.txt"
        f_fd_add = out_dir "/fd_add.txt"
        f_fr_add = out_dir "/fr_add.txt"
        f_fp_add = out_dir "/fp_add.txt"

        split("aw br fd fr fp", keys, " ")
        for (k in keys) {
            key = keys[k]
            pat = "\"" key "\"[[:space:]]*:[[:space:]]*\\[[^\\]]*\\]"
            if (match(txt, pat)) {
                seg = substr(txt, RSTART, RLENGTH)
                sub(/^[^\[]*\[/, "", seg)
                sub(/\].*$/, "", seg)
                n = split(seg, items, ",")
                for (i = 1; i <= n; i++) {
                    gsub(/[^a-zA-Z0-9._-]/, "", items[i])
                    p = items[i]
                    if (p == "") continue
                    if (!(p in inst)) { skipped++; continue }
                    applied++
                    if (key == "aw") { if (!(p in c_aw)) print "+" p > f_aw_add }
                    else if (key == "br") { if (!(p in c_br)) print "br " p > f_ops }
                    else if (key == "fd") { if (!(p in c_fd)) print p > f_fd_add }
                    else if (key == "fr") { if (!(p in c_fr)) print p > f_fr_add }
                    else if (key == "fp") { if (!(p in c_fp)) print p > f_fp_add }
                }
            }
        }
        if (match(txt, /"mc"[[:space:]]*:[[:space:]]*\{[^}]*\}/)) {
            seg = substr(txt, RSTART, RLENGTH)
            sub(/^[^\{]*\{/, "", seg)
            sub(/\}.*$/, "", seg)
            n = split(seg, pairs, ",")
            for (i = 1; i <= n; i++) {
                if (split(pairs[i], kv, ":") == 2) {
                    gsub(/[^a-zA-Z0-9._-]/, "", kv[1])
                    gsub(/[^a-zA-Z0-9._-]/, "", kv[2])
                    p = kv[1]; v = kv[2]
                    if (p == "" || v == "") continue
                    if (!(p in inst)) { skipped++; continue }
                    applied++
                    if (c_mc[p] != v) print "mc " p " " v " " (c_mc_has[p] ? 1 : 0) > f_ops
                }
            }
        }
        printf "%d %d\n", applied, skipped > (out_dir "/counts.txt")
    }' "$IN_FILE"

    if [ -s "$WORK/aw_add.txt" ]; then
        dumpsys deviceidle whitelist $(tr '\n' ' ' < "$WORK/aw_add.txt") >/dev/null 2>&1
    fi
    if [ -d "$FROSTY_CFG" ]; then
        [ -s "$WORK/fd_add.txt" ] && cat "$WORK/fd_add.txt" >> "$FROSTY_CFG/doze_whitelist.txt"
        [ -s "$WORK/fr_add.txt" ] && cat "$WORK/fr_add.txt" >> "$FROSTY_CFG/ram_clean_whitelist.txt"
        [ -s "$WORK/fp_add.txt" ] && cat "$WORK/fp_add.txt" >> "$FROSTY_CFG/doze_patches.txt"
    fi
    if [ -s "$WORK/ops.txt" ]; then
        _uri="content://com.miui.powerkeeper.configure/userTable"
        while read -r op pkg val has_row; do
            case "$op" in
                br) cmd appops set "$pkg" RUN_ANY_IN_BACKGROUND ignore >/dev/null 2>&1 ;;
                mc)
                    if [ "$val" = "restrictBg" ]; then
                        if [ "$has_row" = "1" ]; then
                            content update --uri "$_uri" --where "pkgName='$pkg' AND userId=0" --bind "bgControl:s:$val" --bind "bgDelayMin:i:10" >/dev/null 2>&1
                        else
                            content insert --uri "$_uri" --bind "userId:i:0" --bind "pkgName:s:$pkg" --bind "bgControl:s:$val" --bind "bgDelayMin:i:10" >/dev/null 2>&1
                        fi
                    else
                        if [ "$has_row" = "1" ]; then
                            content update --uri "$_uri" --where "pkgName='$pkg' AND userId=0" --bind "bgControl:s:$val" >/dev/null 2>&1
                        else
                            content insert --uri "$_uri" --bind "userId:i:0" --bind "pkgName:s:$pkg" --bind "bgControl:s:$val" >/dev/null 2>&1
                        fi
                    fi
                    ;;
            esac
        done < "$WORK/ops.txt"
    fi

    read -r APPLIED SKIPPED < "$WORK/counts.txt"
    rm -rf "$WORK"
    printf '{"ok":true,"applied":%d,"skipped":%d}\n' "${APPLIED:-0}" "${SKIPPED:-0}"
    exit 0
fi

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

MC=$(content query --uri content://com.miui.powerkeeper.configure/userTable --projection bgControl --where "pkgName='$PKG' AND userId=0" 2>/dev/null | sed -n "s/.*bgControl=\([^, ]*\).*/\1/p" | head -n 1)
printf '{"ok":true,"p":"%s","b":%d,"aw":%d,"fd":%d,"fr":%d,"fp":%d,"br":%d,"mc":"%s"}\n' "$PKG" "$BUCKET" "$AW" "$FD" "$FR" "$FP" "$BR" "$MC"

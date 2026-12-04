#!/system/bin/sh
# DozeScope — On-demand inspector (zero background daemon)
# Usage: sh inspect.sh [--scope user|system]

SCOPE="user"
while [ $# -gt 0 ]; do
    case "$1" in
        --scope)
            shift
            [ "$1" = "system" ] && SCOPE="system" || SCOPE="user"
            ;;
        --system)
            SCOPE="system"
            ;;
    esac
    shift
done

FROSTY_DIR="/data/adb/modules/Frosty"
FROSTY_INSTALLED=0
FROSTY_VER=""
DD_ENABLED=0
DD_LEVEL="none"
DD_ALWAYS=0
CAD_ENABLED=0
SOO_ENABLED=0
RAM_MODE="off"
RAM_DELAY="0"
RAM_STATUS='{"running":false,"apps":0,"freed":0}'
RESTRICTED_COUNT=0

if [ -d "$FROSTY_DIR" ] && [ ! -f "$FROSTY_DIR/disable" ] && [ ! -f "$FROSTY_DIR/remove" ]; then
    FROSTY_INSTALLED=1
    if [ -f "$FROSTY_DIR/module.prop" ]; then
        FROSTY_VER=$(grep '^version=' "$FROSTY_DIR/module.prop" 2>/dev/null | head -n 1 | cut -d= -f2 | tr -d '\r"')
    fi
    if [ -f "$FROSTY_DIR/config/user_prefs" ]; then
        get_pref() {
            grep "^${1}=" "$FROSTY_DIR/config/user_prefs" 2>/dev/null | tail -n 1 | cut -d= -f2 | tr -d '\r "'
        }
        v=$(get_pref ENABLE_DEEP_DOZE); [ -n "$v" ] && DD_ENABLED="$v"
        v=$(get_pref DEEP_DOZE_LEVEL); [ -n "$v" ] && DD_LEVEL="$v"
        v=$(get_pref DEEP_DOZE_ALWAYS); [ -n "$v" ] && DD_ALWAYS="$v"
        v=$(get_pref ENABLE_CUSTOM_APP_DOZE); [ -n "$v" ] && CAD_ENABLED="$v"
        v=$(get_pref ENABLE_SCREEN_OFF_OPT); [ -n "$v" ] && SOO_ENABLED="$v"
        v=$(get_pref SOO_RAM_CLEAN_MODE); [ -n "$v" ] && RAM_MODE="$v"
        v=$(get_pref SOO_RAM_CLEAN_DELAY); [ -n "$v" ] && RAM_DELAY="$v"
    fi
    if [ -f "$FROSTY_DIR/tmp/ram_clean_status.json" ]; then
        raw_rc=$(tr -d '\r\n' < "$FROSTY_DIR/tmp/ram_clean_status.json" 2>/dev/null)
        case "$raw_rc" in
            \{*\}) RAM_STATUS="$raw_rc" ;;
        esac
    fi
    if [ -f "$FROSTY_DIR/tmp/deep_doze_restricted.txt" ]; then
        RESTRICTED_COUNT=$(grep -c '^[a-zA-Z0-9._]' "$FROSTY_DIR/tmp/deep_doze_restricted.txt" 2>/dev/null || echo 0)
    fi
fi

# Device & Doze state
MODEL=$(getprop ro.product.model 2>/dev/null | tr -d '\r\n"' | sed 's/\\/\\\\/g')
ANDROID_VER=$(getprop ro.build.version.release 2>/dev/null | tr -d '\r\n"')
DEEP_STATE=$(dumpsys deviceidle get deep 2>/dev/null | head -n 1 | tr -d '\r\n"')
LIGHT_STATE=$(dumpsys deviceidle get light 2>/dev/null | head -n 1 | tr -d '\r\n"')
[ -z "$DEEP_STATE" ] && DEEP_STATE="UNKNOWN"
[ -z "$LIGHT_STATE" ] && LIGHT_STATE="UNKNOWN"

# Temporary working dir in /dev or /data/local/tmp
TMPDIR_BASE="/dev"
[ -w "$TMPDIR_BASE" ] || TMPDIR_BASE="/data/local/tmp"
WORK="$TMPDIR_BASE/.dozescope_$$"
mkdir -p "$WORK" 2>/dev/null || WORK="/tmp/.dozescope_$$"
mkdir -p "$WORK" 2>/dev/null

cleanup() {
    rm -rf "$WORK" 2>/dev/null
}
trap cleanup EXIT

# Collect bulk data in single fast invocations (~0.1-0.2s total)
if [ "$SCOPE" = "system" ]; then
    : > "$WORK/user.txt"
    pm list packages -s 2>/dev/null | sed 's/^package://' | tr -d '\r' > "$WORK/sys.txt"
else
    pm list packages -3 2>/dev/null | sed 's/^package://' | tr -d '\r' > "$WORK/user.txt"
    : > "$WORK/sys.txt"
fi

am get-standby-bucket 2>/dev/null | tr -d '\r' > "$WORK/buckets.txt"
cmd appops query-op --user 0 RUN_ANY_IN_BACKGROUND ignore 2>/dev/null | tr -d '\r' > "$WORK/br.txt"
content query --uri content://com.miui.powerkeeper.configure/userTable --projection pkgName:bgControl --where "userId=0" 2>/dev/null | tr -d '\r' > "$WORK/mc.txt"
dumpsys deviceidle whitelist 2>/dev/null | tr -d '\r' > "$WORK/aw.txt"
dumpsys deviceidle 2>/dev/null | tr -d '\r' | awk '/^  Idling history:/{flag=1;next} /^  [A-Z]/{flag=0} flag{print}' | tail -n 30 > "$WORK/history.txt"

if [ "$FROSTY_INSTALLED" -eq 1 ]; then
    cat "$FROSTY_DIR/config/doze_whitelist.txt" 2>/dev/null | tr -d '\r' > "$WORK/fd.txt"
    cat "$FROSTY_DIR/config/ram_clean_whitelist.txt" 2>/dev/null | tr -d '\r' > "$WORK/fr.txt"
    cat "$FROSTY_DIR/config/doze_patches.txt" 2>/dev/null | tr -d '\r' > "$WORK/fp.txt"
    cat "$FROSTY_DIR/tmp/deep_doze_restricted.txt" 2>/dev/null | tr -d '\r' > "$WORK/dr.txt"
else
    : > "$WORK/fd.txt"
    : > "$WORK/fr.txt"
    : > "$WORK/fp.txt"
    : > "$WORK/dr.txt"
fi

# Emit JSON via a single fast awk pass
awk \
    -v model="$MODEL" \
    -v android_ver="$ANDROID_VER" \
    -v deep_state="$DEEP_STATE" \
    -v light_state="$LIGHT_STATE" \
    -v f_inst="$FROSTY_INSTALLED" \
    -v f_ver="$FROSTY_VER" \
    -v dd_en="$DD_ENABLED" \
    -v dd_lvl="$DD_LEVEL" \
    -v dd_alw="$DD_ALWAYS" \
    -v cad_en="$CAD_ENABLED" \
    -v soo_en="$SOO_ENABLED" \
    -v ram_mode="$RAM_MODE" \
    -v ram_delay="$RAM_DELAY" \
    -v ram_status="$RAM_STATUS" \
    -v rest_cnt="$RESTRICTED_COUNT" \
    -v f_user="$WORK/user.txt" \
    -v f_sys="$WORK/sys.txt" \
    -v f_buckets="$WORK/buckets.txt" \
    -v f_aw="$WORK/aw.txt" \
    -v f_fd="$WORK/fd.txt" \
    -v f_fr="$WORK/fr.txt" \
    -v f_fp="$WORK/fp.txt" \
    -v f_br="$WORK/br.txt" \
    -v f_mc="$WORK/mc.txt" \
    -v f_dr="$WORK/dr.txt" \
    -v f_hist="$WORK/history.txt" \
'
function trim(s) {
    sub(/^[ \t]+/, "", s)
    sub(/[ \t]+$/, "", s)
    return s
}
function jesc(s) {
    gsub(/\\/, "\\\\", s)
    gsub(/"/, "\\\"", s)
    return s
}
function load_list(path, arr,    line) {
    while ((getline line < path) > 0) {
        sub(/#.*$/, "", line)
        line = trim(line)
        if (line != "") arr[line] = 1
    }
    close(path)
}
BEGIN {
    # 1. Standby buckets: "com.pkg: 40"
    while ((getline line < f_buckets) > 0) {
        n = split(line, parts, ": ")
        if (n >= 2) {
            pkg = trim(parts[1])
            bval = trim(parts[2]) + 0
            if (pkg != "") bucket[pkg] = bval
        }
    }
    close(f_buckets)

    # 2. Android deviceidle whitelist: "user,pkg,uid" / "system,pkg,uid" / "system-excidle,pkg,uid"
    while ((getline line < f_aw) > 0) {
        n = split(line, parts, ",")
        if (n >= 2) {
            kind = trim(parts[1])
            pkg = trim(parts[2])
            if (pkg != "") {
                if (kind == "user") {
                    aw[pkg] = 1
                } else if (kind == "system") {
                    if (!(pkg in aw) || aw[pkg] == 3) aw[pkg] = 2
                } else if (kind == "system-excidle") {
                    if (!(pkg in aw)) aw[pkg] = 3
                }
            }
        }
    }
    close(f_aw)

    # 3. Frosty lists
    load_list(f_fd, fd)
    load_list(f_fr, fr)
    load_list(f_fp, fp)
    load_list(f_br, br)
    while ((getline line < f_mc) > 0) {
        if (match(line, /pkgName=[^, ]+/)) {
            mp = substr(line, RSTART+8, RLENGTH-8)
            if (match(line, /bgControl=[^, ]+/)) {
                mc[mp] = substr(line, RSTART+10, RLENGTH-10)
            }
        }
    }
    close(f_mc)

    # 4. Frosty runtime deep_doze_restricted.txt: "pkg 40"
    while ((getline line < f_dr) > 0) {
        n = split(line, parts, /[ \t]+/)
        if (n >= 1 && parts[1] != "") dr[parts[1]] = 1
    }
    close(f_dr)

    # 5. Package list (user first, then optional system)
    count = 0
    while ((getline pkg < f_user) > 0) {
        pkg = trim(pkg)
        if (pkg != "" && !(pkg in seen)) {
            seen[pkg] = 1
            pkgs[++count] = pkg
            issys[pkg] = 0
        }
    }
    close(f_user)

    while ((getline pkg < f_sys) > 0) {
        pkg = trim(pkg)
        if (pkg != "" && !(pkg in seen)) {
            seen[pkg] = 1
            pkgs[++count] = pkg
            issys[pkg] = 1
        }
    }
    close(f_sys)

    # 6. Built-in Android Idling history: "deep-idle: -16m16s229ms (reason)"
    hcount = 0
    while ((getline line < f_hist) > 0) {
        line = trim(line)
        cpos = index(line, ":")
        if (cpos > 1) {
            hst = trim(substr(line, 1, cpos - 1))
            rest = trim(substr(line, cpos + 1))
            hr = ""
            p1 = index(rest, "(")
            if (p1 > 0) {
                ht = trim(substr(rest, 1, p1 - 1))
                hr = substr(rest, p1 + 1)
                sub(/\)[ \t]*$/, "", hr)
                hr = trim(hr)
            } else {
                ht = rest
            }
            if (hst != "" && ht != "") {
                hcount++
                h_state[hcount] = hst
                h_time[hcount] = ht
                h_reason[hcount] = hr
            }
        }
    }
    close(f_hist)

    # Emit JSON
    printf "{"
    printf "\"device\":{\"model\":\"%s\",\"android\":\"%s\",\"deepState\":\"%s\",\"lightState\":\"%s\"},", model, android_ver, deep_state, light_state
    printf "\"frosty\":{\"installed\":%s,\"version\":\"%s\",\"deepDozeEnabled\":%s,\"deepDozeLevel\":\"%s\",\"deepDozeAlways\":%s,\"customAppDozeEnabled\":%s,\"screenOffOptEnabled\":%s,\"ramCleanMode\":\"%s\",\"ramCleanDelay\":\"%s\",\"ramCleanStatus\":%s,\"restrictedCount\":%d},", \
        (f_inst == 1 ? "true" : "false"), f_ver, \
        (dd_en == 1 ? "true" : "false"), dd_lvl, \
        (dd_alw == 1 ? "true" : "false"), \
        (cad_en == 1 ? "true" : "false"), \
        (soo_en == 1 ? "true" : "false"), \
        ram_mode, ram_delay, ram_status, rest_cnt + 0

    printf "\"history\":["
    for (i = 1; i <= hcount; i++) {
        if (i > 1) printf ","
        printf "{\"s\":\"%s\",\"t\":\"%s\",\"r\":\"%s\"}", jesc(h_state[i]), jesc(h_time[i]), jesc(h_reason[i])
    }
    printf "],"

    printf "\"apps\":["
    for (i = 1; i <= count; i++) {
        p = pkgs[i]
        b = (p in bucket) ? bucket[p] : -1
        a = (p in aw) ? aw[p] : 0
        d = (p in fd) ? 1 : 0
        r = (p in fr) ? 1 : 0
        fpv = (p in fp) ? 1 : 0
        drv = (p in dr) ? 1 : 0
        brv = (p in br) ? 1 : 0
        mcv = (p in mc) ? mc[p] : ""
        if (i > 1) printf ","
        printf "{\"p\":\"%s\",\"s\":%d,\"b\":%d,\"aw\":%d,\"fd\":%d,\"fr\":%d,\"fp\":%d,\"dr\":%d,\"br\":%d,\"mc\":\"%s\"}", p, issys[p], b, a, d, r, fpv, drv, brv, mcv
    }
    printf "]}\n"
}
'

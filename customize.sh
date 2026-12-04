#!/system/bin/sh
# DozeScope — Frosty Doze Companion Installer

SKIPUNZIP=0

ui_print "****************************************"
ui_print "  DozeScope — Frosty Doze Companion"
ui_print "  Zero-Daemon WebUI Module"
ui_print "****************************************"

ui_print "- Setting script permissions..."
set_perm_recursive "$MODPATH/scripts" 0 0 0755 0755
set_perm_recursive "$MODPATH/webroot" 0 0 0755 0644

if [ -d "/data/adb/modules/Frosty" ]; then
    FROSTY_VER=$(grep '^version=' /data/adb/modules/Frosty/module.prop 2>/dev/null | cut -d= -f2)
    ui_print "- Frosty detected (${FROSTY_VER:-installed}) — full integration enabled"
else
    ui_print "- Frosty not detected — running in standalone Android Doze mode"
    ui_print "  (Frosty integration will auto-activate if you install Frosty later)"
fi

ui_print "- Zero background processes: runs only when WebUI is opened"
ui_print "- Done! Reboot and open WebUI from KernelSU / APatch / WebUI-X."

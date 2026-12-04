#!/system/bin/sh
# LiteGapps WebUI status
# by The LiteGapps Open Source Project
#
# Prints what the WebUI shows as key=value lines, one per line. It only
# reads: it changes nothing on the device. The WebUI runs this script and
# nothing else, with no arguments.
#
#   info.<key>      litegapps info block of /system/bin/litegapps (the copy
#                   Android uses), without the litegapps_ prefix
#   module.<key>    this module's module.prop and its disable/remove flags
#   device.<key>    the device and the root manager
#   <app>.<key>     the same checks as action.sh, for gms, vending and gsf,
#                   and aurora (Aurora Store, part of LiteGapps microG)

MODDIR=${0%/webroot/*}
[ -d "$MODDIR" ] || MODDIR=/data/adb/modules/litegapps

# kv <key> <value>: one line, newlines removed
kv(){ printf '%s=%s\n' "$1" "$(printf '%s' "$2" | tr -d '\r\n')"; }

# litegapps info block
if [ -f /system/bin/litegapps ]; then
	sed -n '/^# >>> litegapps info/,/^# <<< litegapps info/p' /system/bin/litegapps |
		grep -E '^litegapps_[a-z0-9_]+=' | sed 's/^litegapps_/info./'
fi

# module
if [ -f "$MODDIR/module.prop" ]; then
	grep -E '^(version|versionCode|author|litegapps_[a-z0-9_]+)=' "$MODDIR/module.prop" | sed 's/^/module./'
fi
[ -f "$MODDIR/disable" ] && kv module.disable 1
[ -f "$MODDIR/remove" ] && kv module.remove 1
[ -f /system/etc/kopi/modules/litegapps/module.prop ] && kv kopi.present 1

# device
kv device.brand "$(getprop ro.product.brand)"
kv device.model "$(getprop ro.product.model)"
kv device.codename "$(getprop ro.product.device)"
kv device.android "$(getprop ro.build.version.release)"
kv device.sdk "$(getprop ro.build.version.sdk)"
kv device.abi "$(getprop ro.product.cpu.abi)"
kv device.rom "$(getprop ro.build.display.id)"
kv device.patch "$(getprop ro.build.version.security_patch)"
kv device.selinux "$(getenforce 2>/dev/null)"
kv device.kernel "$(uname -r)"
if [ -x /data/adb/apd ]; then
	kv device.root apatch
	kv device.root_version "$(/data/adb/apd -V 2>/dev/null | head -n1)"
elif [ -x /data/adb/ksud ]; then
	kv device.root kernelsu
	kv device.root_version "$(/data/adb/ksud -V 2>/dev/null | head -n1)"
elif command -v magisk >/dev/null 2>&1; then
	kv device.root magisk
	kv device.root_version "$(magisk -v 2>/dev/null | head -n1)"
fi

# app_check <id> <package>: the checks action.sh prints
app_check(){
	local id=$1 pkg=$2 current dump system apk
	kv $id.package $pkg
	current=$(pm path $pkg 2>/dev/null | head -n1 | sed 's/^package://')
	if [ -z "$current" ]; then
		kv $id.installed 0
		return 0
	fi
	kv $id.installed 1
	kv $id.path_app "$current"
	if pm list packages -d 2>/dev/null | grep -qx "package:$pkg"; then
		kv $id.enabled 0
	else
		kv $id.enabled 1
	fi
	# the first block of dumpsys is the package in use; an updated system app
	# also has a "Hidden system packages" block with the copy on the partition
	dump=$(dumpsys package $pkg 2>/dev/null | awk -v id=$id '
		/^ *Package \[/ { inpkg = 1 }
		!inpkg { next }
		/codePath=/ {
			p = $0; sub(/.*codePath=/, "", p)
			if (p !~ /^\/data\// && !sys) sys = p
		}
		/versionName=/ && !vn { vn = $0; sub(/.*versionName=/, "", vn); print id ".version=" vn }
		/minSdk=/ && !mn { mn = $0; sub(/.*minSdk=/, "", mn); sub(/ .*/, "", mn); print id ".min_sdk=" mn }
		/targetSdk=/ && !tg { tg = $0; sub(/.*targetSdk=/, "", tg); sub(/ .*/, "", tg); print id ".target_sdk=" tg }
		END { if (sys) print id ".code_path=" sys }
	')
	[ -n "$dump" ] && printf '%s\n' "$dump"
	system=$(printf '%s\n' "$dump" | sed -n "s/^$id\.code_path=//p")
	[ -n "$system" ] || return 0
	apk=$(ls "$system"/*.apk 2>/dev/null | head -n1)
	[ -n "$apk" ] || return 0
	kv $id.path_system "$apk"
	kv $id.mode "$(stat -c %a "$apk" 2>/dev/null)"
	kv $id.selinux "$(ls -Zd "$apk" 2>/dev/null | tr ' ' '\n' | grep -m1 '^u:object_r:')"
}

app_check gms com.google.android.gms
app_check vending com.android.vending
app_check gsf com.google.android.gsf
app_check aurora com.aurora.store
kv status.done 1

# Copyright 2020 - 2026 The Litegapps Project
# customize.sh 
#

print(){ ui_print "$1"; }
del (){ rm -rf "$@"; }
cdir (){ mkdir -p "$@"; }
printlog(){
	print "$1"
	if [ "$1" != " " ]; then
		echo "$1 [$(date '+%d/%m/%Y %H:%M:%S')]" >> $log
	else
		print "$1" >> $log
	fi
	}
sedlog(){
	echo "[Processing]  $1 [$(date '+%d/%m/%Y %H:%M:%S')]" >> $log
	}
	
while_log(){
	echo "$1" | tee -a $log
	}
listlog(){
	echo " " >> $log
	echo "---------- Folder List : $1 ----------" >> $log
	for w in $(find "$1" -type f); do
		echo "| $(du -sah $w | cut -f 1) | $w" >> $log
	done
	echo "--------------------------------------" >> $log
	echo " " >> $log
	}

getp(){ grep "^$1=" "$2" | head -n1 | cut -d = -f 2-; }

abort(){
	print " " | tee -a $log
	print "!!! $1" | tee -a $log
	print " " | tee -a $log
	exit 1
	}
	
find_slot() {
  local slot=$(getprop ro.boot.slot_suffix 2>/dev/null);
  [ "$slot" ] || slot=$( grep -o 'androidboot.slot_suffix=.*$' /proc/cmdline |  cut -d\  -f1 |  cut -d= -f2);
  if [ ! "$slot" ]; then
    slot=$(getprop ro.boot.slot 2>/dev/null);
    [ "$slot" ] || slot=$( grep -o 'androidboot.slot=.*$' /proc/cmdline |  cut -d\  -f1 |  cut -d= -f2);
    [ "$slot" ] && slot=_$slot;
  fi;
  [ "$slot" ] && echo "$slot";
}

# log_tool <applet>: how to run tar/gzip here, or nothing. An applet linked on
# PATH first; otherwise through busybox or toybox by name, because some TWRP
# builds ship busybox (or toybox) without applet symlinks. The zip's own toybox
# comes last: it has tar but no gzip, and is missing for a foreign architecture.
log_tool() {
    local t="$1" m
    if command -v "$t" >/dev/null 2>&1; then
        echo "$t"
        return 0
    fi
    for m in busybox /sbin/busybox /system/xbin/busybox toybox /system/bin/toybox "$TOYBOX"; do
        [ -n "$m" ] || continue
        command -v "$m" >/dev/null 2>&1 || [ -x "$m" ] || continue
        if "$m" --list 2>/dev/null | grep -qx "$t"; then
            echo "$m $t"      # busybox
            return 0
        fi
        if "$m" 2>/dev/null | tr ' ' '\n' | grep -qx "$t"; then
            echo "$m $t"      # toybox prints its applets with no arguments
            return 0
        fi
    done
    return 1
}

make_log() {
    local log_prefix="litegapps"
    if [ "$(getp litegapps_type "$MODPATH/module.prop")" = "litegappsx" ]; then
        log_prefix="litegappsx"
    fi
    local BASE="$LITEGAPPS/[LOG]${log_prefix}_$(getp version "$MODPATH/module.prop")"
    local LOG_DIR="$LITEGAPPS/log"

    mkdir -p "$LOG_DIR"
    getprop > "$LOG_DIR/get_prop"

    for BLOG in "$SYSTEM" "$PRODUCT" "$SYSTEM_EXT" "$VENDOR"; do
        local BASENAME=$(basename "$BLOG")
        if [ -f "$BLOG/build.prop" ]; then
            cp -pf "$BLOG/build.prop" "$LOG_DIR/${BASENAME}_build.prop"
        else
            echo "! /${BASENAME} build.prop not found at <$BLOG/build.prop>" > "$LOG_DIR/${BASENAME}_build.prop"
        fi
    done

    for TR in "$TMPDIR" "$MODPATH" "$LITEGAPPS"; do
        [ -d "$TR" ] && listlog "$TR"
    done

    # Pack with tar + gzip from the environment, never with a binary shipped in
    # this zip (those are missing on exactly the failure that most needs a
    # log, e.g. a zip for another architecture). tar is a toybox applet since
    # Android 7 and gzip since Android 9; Magisk, KernelSU and APatch run
    # installers with busybox, and TWRP builds carry busybox or toybox. Without
    # gzip the log is a plain .tar, and with no tar at all the folder is kept.
    local TAR GZIP
    TAR="$(log_tool tar)"
    GZIP="$(log_tool gzip)"

    rm -f "$BASE.tar.gz" "$BASE.tar"
    if [ -n "$TAR" ] && ( cd "$LITEGAPPS" && $TAR -czf "$BASE.tar.gz" log ) >/dev/null 2>&1; then
        LOG_RESULT="$BASE.tar.gz"
        rm -rf "$LOG_DIR"
    elif [ -n "$TAR" ] && ( cd "$LITEGAPPS" && $TAR -cf "$BASE.tar" log ) >/dev/null 2>&1; then
        rm -f "$BASE.tar.gz"
        if [ -n "$GZIP" ] && $GZIP -f "$BASE.tar" >/dev/null 2>&1; then
            LOG_RESULT="$BASE.tar.gz"
        else
            LOG_RESULT="$BASE.tar"
        fi
        rm -rf "$LOG_DIR"
    else
        rm -f "$BASE.tar.gz" "$BASE.tar"
        LOG_RESULT="$LOG_DIR"
    fi
    # Nothing below may write to the log file any more: it is packed or kept.
    log=/dev/null
}

report_bug(){
	printlog " "
	printlog "___________________________"
	printlog "| installation failed !!! |"
	printlog "|_________________________|"
	printlog " known error •> $1"
	printlog "___________________________"
	# Written before make_log, so the reason is inside the log it packs.
	make_log
	print " Please report bug !"
	print " send log : $LOG_RESULT"
	print " send in group telegram https://t.me/litegappsgroup"
	print "____________________________"
	print " "
	del $MODPATH
	[ "$TYPEINSTALL" = "kopi" ] && del $KOPIMOD
	
	if ! $BOOTMODE; then
		#umount
		print "- Umounting partitions";
		restore_env
	fi
	exit 1
}

GET_PROP(){
	local LIST_PROP="
	$SYSTEM/build.prop
	$VENDOR/build.prop
	$PRODUCT/build.prop
	$SYSTEM_EXT/build.prop
	"
	local HJ VARPROP
	for HJ in $LIST_PROP; do
		if [ -f $HJ ] && grep -q "^$1=" "$HJ" 2>/dev/null; then
			VARPROP=`grep "^$1=" "$HJ" | head -n1 | cut -d = -f 2-`
			break
		fi
	done
	
	if [ "$VARPROP" ]; then
		echo "$VARPROP"
	elif [ "$(getprop $1)" ]; then
		getprop $1
	else
		return 1
	fi
	
	}
get_android_codename(){
	local input=$1
	case $input in
		21) echo "Lollipop" ;;
		22) echo "Lollipop" ;;
		23) echo "Marshmallow" ;;
		24) echo "Nougat" ;;
		25) echo "Nougat" ;;
		26) echo "Oreo" ;;
		27) echo "Oreo" ;;
		28) echo "Pie" ;;
		29) echo "Quince Tart" ;;
		30) echo "Red Velvet Cake" ;;
		31) echo "Snow Cone" ;;
		32) echo "Snow Cone" ;;
		33) echo "Tiramisu" ;;
		34) echo "Upside Down Cake" ;;
		35) echo "Vanilla Ice Cream" ;;
		36) echo "Baklava" ;;
		37) echo "Cinnamon Bun";;
		*) echo "null" ;;
	 esac
	}
INFO(){
MODULEVERSION=`getp version $MODPATH/module.prop`
MODULECODE=`getp versionCode $MODPATH/module.prop`
MODULENAME=`getp name $MODPATH/module.prop`
MODULEANDROID=`getp android $MODPATH/module.prop`
MODULEDATE=`getp date $MODPATH/module.prop`
MODULEAUTHOR=`getp author $MODPATH/module.prop`

printlog "____________________________________"
printlog "|"
case $1 in
install)
printlog "| Mode            : Install"
;;
uninstall)
printlog "| Mode            : Uninstall"
;;
*)
printlog "| Mode            : Not Detected"
;;
esac
printlog "| Name            : $MODULENAME"
printlog "| Version         : $MODULEVERSION"
printlog "| Build date      : $MODULEDATE"
printlog "| By              : $MODULEAUTHOR"
if [ "$TYPEINSTALL" = systemless ]; then
	# Quoted: these are unset outside their own root manager, and an empty
	# unquoted operand makes `[` fail with "true: unknown operand".
	if [ "$KSU_NEXT" = true ]; then
		KSUD_MOUNT=`ksud module mount | head -n1 | cut -d : -f 2`
		printlog "| Install As      : systemless (KernelSU-Next Module $KSUD_MOUNT)"
	elif [ "$KSU" = true ]; then
		printlog "| Install As      : systemless (KSU Module)"
	elif [ "$APATCH" = true ]; then
		printlog "| Install As      : systemless (APATCH Module)"
	else
		printlog "| Install As      : systemless (Magisk Module)"
	fi
	
else
		printlog "| Install As      : non systemless"

fi
printlog "|___________________________________"
printlog "|"
printlog "| Website         : https://litegapps.github.io"
printlog "| Telegram        : https://t.me/litegapps"
printlog "|___________________________________"
printlog "|              Device Info"
printlog "| Name Rom        : $(GET_PROP ro.build.display.id)"
if [ "$(GET_PROP ro.product.vendor.model)" ]; then
printlog "| Device          : $(GET_PROP ro.product.vendor.model)"
elif [ "$(GET_PROP ro.product.model)" ]; then
printlog "| Device          : $(GET_PROP ro.product.model)"
else
printlog "| Device          : null"
fi

if [ "$(GET_PROP ro.product.vendor.device)" ]; then
printlog "| Codename        : $(GET_PROP ro.product.vendor.device)"
elif [ "$(GET_PROP ro.product.device)" ]; then
printlog "| Codename        : $(GET_PROP ro.product.device)"
else
printlog "| Codename        : null"
fi
# Ambil nilai ke variabel dulu agar aman
ANDROID_VER=$(GET_PROP ro.build.version.release)
SDK_VER=$(GET_PROP ro.build.version.sdk)
CODENAME=$(get_android_codename "$SDK_VER")

printlog "| Android Version : $ANDROID_VER ($CODENAME)"
printlog "| Architecture    : $ARCH"
printlog "| Api             : $(GET_PROP ro.build.version.sdk)"
printlog "| Density         : $(GET_PROP ro.sf.lcd_density)"
if [ $(getprop ro.build.ab_update) = "true" ]; then
	printlog "| Seamless        : A/B (slot $(find_slot))"
else
	printlog "| Seamless        : A only"
fi
sedlog "| BootMode        : $BOOTMODE"
sedlog "| System          : $SYSTEM"
printlog "|___________________________________"
sedlog "|          Developer Mode"
sedlog "| Boot Mode    : $BOOTMODE"
sedlog "| System       : $SYSTEM"
if [ -f /dev/block/by-name/super ]; then
	dynamic3=true
else
	dynamic3=false
fi
sedlog "| Dynamic Partition : $dynamic3"
sedlog "| Litegapps Type : $(getp litegapps_type $MODPATH/module.prop)"
sedlog "| Litegapps Compress : $(getp litegapps_apk_compress $MODPATH/module.prop)"
sedlog "|___________________________________"
sedlog "             Memory Info"
for W897 in /data /system /product /system_ext /vendor /dev; do
		if [ -d $W897 ]; then
		local FILESYSTEM=`df -h $W897 | tail -n 1 | tr -s ' ' | cut -d' ' -f1`
		sedlog " Partition  = $W897"
		sedlog " Filesystem = $FILESYSTEM"
		sedlog " Mounted on = $(df -h $W897 | tail -n 1 | tr -s ' ' | cut -d' ' -f6)"
		sedlog " Free       = $(df -h $W897 | tail -n 1 | tr -s ' ' | cut -d' ' -f4)"
		sedlog " Usage      = $(df -h $W897 | tail -n 1 | tr -s ' ' | cut -d' ' -f3)"
		sedlog " Total      = $(df -h $W897 | tail -n 1 | tr -s ' ' | cut -d' ' -f2)"
		sedlog " Used %     = $(df -h $W897 | tail -n 1 | tr -s ' ' | cut -d' ' -f5)"
		sedlog " Type       = $(mount | grep $FILESYSTEM | tail -n 1 | tr -s ' ' | cut -d' ' -f5)"
		sedlog "____________________________________________"
		sedlog " "
		fi
done
}

ch_con(){
chcon -h u:object_r:system_file:s0 "$1" || sedlog "Failed chcon $1"
}

ch_con_r(){
chcon -hR u:object_r:system_file:s0 "$1" || sedlog "Failed chcon $1"
}

terminal_tips(){
	print " "
	print "  Thanks for using litegapps 😁"
	print " "
	print "*Tips"
	print "- Open Terminal"
	print "- su"
	print "- litegapps"
	print " "
	print " "
	}

	
partition_check(){
    printlog "- Checking Partition"
    mount > "$LITEGAPPS/log/mount.txt"
    for R in $SYSTEM $PRODUCT $SYSTEM_EXT; do
        if [ -d "$R" ] && [ "$(ls -A "$R")" ]; then
            # Supress error message dengan 2>/dev/null
            if touch "$R/litegapps_4678" 2>/dev/null; then
                sedlog "<$R> is mount RW"
                del "$R/litegapps_4678"
            else
                sedlog "<$R> is mount RO"
            fi
        fi
    done
}

get_android_version(){
	local input=$1
	case $input in
		21) echo 5.0 ;;
		22) echo 5.1 ;;
		23) echo 6.0 ;;
		24) echo 7.0 ;;
		25) echo 7.1 ;;
		26) echo 8.0 ;;
		27) echo 8.1 ;;
		28) echo 9.0 ;;
		29) echo 10.0 ;;
		30) echo 11.0 ;;
		31) echo 12.0 ;;
		32) echo 12.1 ;;
		33) echo 13.0 ;;
		34) echo 14.0 ;;
		35) echo 15.0 ;;
		36) echo 16.0 ;;
		37) echo 17.0 ;;
		*) echo null ;;
	 esac
	}
litegappsx(){
	test ! -d $TMPDIR/$ARCH/$API && cdir $TMPDIR/$ARCH/$API
	#sdk
	if [ -d $TMPDIR/cross_sdk/$API ]; then
		cp -af $TMPDIR/cross_sdk/$API/* $TMPDIR/$ARCH/$API/
	else
		# arch/ is optional (microG ships every ABI inside its APKs)
		if [ -d $TMPDIR/arch ]; then
			print "+ Architecture Support"
			for A1 in $(ls -1 $TMPDIR/arch); do
				printlog "         $A1"
			done
		fi
		print "+ Android Version Support"
		for A2 in $(ls -1 $TMPDIR/cross_sdk); do
			printlog "         $(get_android_version $A2) (SDK $A2)"
		done
		report_bug "this zip does not support Android $(get_android_version $API) (SDK $API) - LiteGappsX"
	fi

	#arch
	if [ -d $TMPDIR/arch/$ARCH ]; then
		if [ $API -gt 28 ]; then
			cdir  $TMPDIR/$ARCH/$API/system/product
			cp -af $TMPDIR/arch/$ARCH/system/* $TMPDIR/$ARCH/$API/system/product/
		else
			cp -af $TMPDIR/arch/$ARCH/* $TMPDIR/$ARCH/$API/
		fi
	fi
	
	#croos system
	if [ -d $TMPDIR/cross_system ]; then
		if [ $API -gt 28 ]; then
			cdir $TMPDIR/$ARCH/$API/system/product
			cp -af $TMPDIR/cross_system/system/* $TMPDIR/$ARCH/$API/system/product
		else
			cp -af $TMPDIR/cross_system/* $TMPDIR/$ARCH/$API/
		fi
	fi
	
	
	}
	
	
INITIALIZE_LITEGAPPS_PATH() {
    # Tambahkan /data/media/0 (Path asli internal storage) agar lebih kuat
    local potential_paths="
    /data/media/0/Android
    /sdcard/Android
    /external_sd
    /sdcard1
    /usb_otg
    /cache
    /tmp
    "

    for path in $potential_paths; do
        # Cek apakah direktori ada DAN bisa ditulis
        if [ -d "$path" ] && touch "$path/litegapps_write_test" 2>/dev/null; then
            rm "$path/litegapps_write_test" # Hapus file tes
            
            # Set variabel global
            LITEGAPPS="$path/litegapps"
            log="$LITEGAPPS/log/litegapps.log"
            
            # Buat folder log
            mkdir -p "$LITEGAPPS/log"
            
            return 0 
        fi
    done

    # Fallback terakhir
    LITEGAPPS="/tmp/litegapps"
    log="$LITEGAPPS/log/litegapps.log"
    mkdir -p "$LITEGAPPS/log"
}


INITIAL(){
    local mode=$1
    #path logic
    # /mnt/system is used by LineageOS recovery, /system_root by older TWRP
    SYSTEM=
    for SYSTEM_TRY in /system_root/system /system_root /system/system /mnt/system/system /mnt/system /system; do
        if [ -f "$SYSTEM_TRY/build.prop" ]; then
            SYSTEM=$SYSTEM_TRY
            break
        fi
    done
    [ -n "$SYSTEM" ] || SYSTEM=/system

    if [ ! -L $SYSTEM/vendor ]; then VENDOR=$SYSTEM/vendor; else VENDOR=/vendor; fi
    if [ ! -L $SYSTEM/product ]; then PRODUCT=$SYSTEM/product; else PRODUCT=/product; fi
    if [ ! -L $SYSTEM/system_ext ]; then SYSTEM_EXT=$SYSTEM/system_ext; else SYSTEM_EXT=/system_ext; fi
    
    [ "$TMPDIR" ] || TMPDIR=/tmp
    
    # 1. Cari lokasi storage
    INITIALIZE_LITEGAPPS_PATH
    
    # 2. Pastikan folder log ada (Double check)
    if [ -n "$LITEGAPPS" ]; then
        mkdir -p "$LITEGAPPS/log" 2>/dev/null
    fi
    
    # 3. Baru print lokasi log (Sekarang aman karena printlog sudah anti-crash)
    printlog "- Using $LITEGAPPS for logs and files."
    
    files="$MODPATH/files"

    #detected build.prop
    [ ! -f $SYSTEM/build.prop ] && report_bug "System build.prop not found"

    [ $API ] || API=$(getp ro.build.version.sdk $SYSTEM/build.prop)
    [ $ARCH ] || ARCH=$(getp ro.product.cpu.abi $SYSTEM/build.prop | cut -d '-' -f -1)

    case $ARCH in
    arm64) ARCH=arm64 ;;
    armeabi | arm) ARCH=arm ;;
    x86) ARCH=x86 ;;
    x86_64 | x64) ARCH=x86_64 ;;
    *) report_bug " <$ARCH> Your Architecture Not Support" ;;
    esac
    
    if [ ! "$TYPEINSTALL" ]; then TYPEINSTALL=systemless; fi
    
    # Test /data rw partition
    if [ "$TYPEINSTALL" = "systemless" ]; then
        DIR_TEST=/data/adb/test8989
        cdir $DIR_TEST
        touch $DIR_TEST/io
        [ -f $DIR_TEST/io ] && del $DIR_TEST || report_bug "/data partition is encrypt or read only"
    fi

    for CCACHE in $LITEGAPPS/log; do
        test -d $CCACHE && del $CCACHE && cdir $CCACHE || cdir $CCACHE
    done

    INFO $mode
    print " "     
}


SET_PERM_PARTITION (){
	#Permissions
	printlog "- Set Permissions"
	for setperm_dir in $(find $MODPATH/system -type d 2>/dev/null); do
		sedlog "- Set chcon dir : $setperm_dir"
		ch_con $setperm_dir
		sedlog "- Set chmod 755 dir : $setperm_dir"
		chmod 755 $setperm_dir
		chown 0:0 $setperm_dir
	done

	for setperm_file in $(find $MODPATH/system -type f 2>/dev/null); do
		sedlog "- Set chcon file : $setperm_file"
		ch_con $setperm_file
		sedlog "- Set chmod 644 file : $setperm_file"
		chmod 644 $setperm_file
		chown 0:0 $setperm_file
	done
	
	}
	
# Helper function untuk memeriksa satu partisi
# Argumen: 1=Nama Partisi, 2=Path Partisi, 3=Path Direktori Sumber
# Helper function untuk memeriksa satu partisi (POSIX-compliant untuk TWRP)
# Argumen: 1=Nama Partisi, 2=Path Partisi, 3=Path Direktori Sumber
_check_space() {
    local partition_name="$1"
    local partition_path="$2"
    local source_dir="$3"

    # Keluar jika direktori sumber tidak ada atau kosong
    if [ ! -d "$source_dir" ] || [ -z "$(ls -A "$source_dir")" ]; then
        return 0
    fi

    printlog "- Checking space for $partition_name partition..."

    local mem_install=$(du -sk "$source_dir" | cut -f1)
    local mem_available=$(df -k "$partition_path" | tail -n 1 | tr -s ' ' | cut -d' ' -f4)

    # Validasi apakah mem_available adalah angka, menggunakan 'case' (aman untuk TWRP)
    case "$mem_available" in
        # Jika variabel kosong ATAU mengandung karakter BUKAN angka
        ''|*[!0-9]*)
            sedlog "! Could not detect available size for $partition_path"
            return 1
            ;;
        # Jika lolos (hanya berisi angka), lanjutkan
        *)
            ;;
    esac

    local mem_install_mb=$((mem_install / 1024))
    local mem_available_mb=$((mem_available / 1024))

    sedlog "  Path: $partition_path"
    sedlog "  Memory required: ${mem_install_mb} MB"
    sedlog "  Available memory: ${mem_available_mb} MB"

    if [ "$mem_available" -gt "$mem_install" ]; then
        sedlog "  Status: [OK]"
    else
        printlog "! Status: [ERROR] Insufficient space on $partition_name"
        report_bug "$partition_name ($partition_path) Insufficient memory partition"
    fi
}

#PARTITION_MEM_CHECK(){
    # cheking memory partition
    # $STSTEM $PRODUCT $SYSTEM_EXT is variable in kopi installer
   # if [ $TYPEINSTALL = kopi ]; then
       # printlog "- Checking Memory"
        # Cek partisi utama (jika ada file di root-nya tapi tidak ada subdir product/system_ext)
        #if [ -d $MODPATH/system ] && [ ! -d $MODPATH/system/product ] && [ ! -d $MODPATH/system/system_ext ] && [ "$(ls -A $MODPATH/system)" ]; then
       #      _check_space "system" "$SYSTEM" "$MODPATH/system"
       # fi
        
        # Cek sub-partisi secara spesifik
       # _check_space "product" "$PRODUCT" "$MODPATH/system/product"
       # _check_space "system_ext" "$SYSTEM_EXT" "$MODPATH/system/system_ext"

    #else
        # Untuk mode systemless (misal Magisk), cek di /data
        #if $BOOTMODE && [ -d $MODPATH/system ] && [ "$(ls -A $MODPATH/system)" ]; then
            #_check_space "/data" "/data" "$MODPATH/system"
       # fi
    #fi
#}

PARTITION_MEM_CHECK(){
    # --- [MODIFIKASI] Cek file flag untuk menonaktifkan pengecekan ---
    local SKIP_MEM_CHECK=false
    local flag_file_name="disable_secure" # Nama file flag
    local check_paths="
    /data/media/0
    /sdcard
    /sdcard1
    /tmp
    /cache
    /data
    /system
    /product
    /system_ext
    "
    
    # Loop untuk mencari file flag
    for path in $check_paths; do
        if [ -f "$path/$flag_file_name" ]; then
            SKIP_MEM_CHECK=true
            
            # --- PESAN PERINGATAN BAHAYA (UI PRINT) ---
            print " "
            print "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
            print "!          WARNING: DANGEROUS MODE            !"
            print "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
            print "! Memory Safety Check is DISABLED!            !"
            print "! Trigger found at:                           !"
            print "! $path/$flag_file_name "
            print "!                                             !"
            print "! Installation will proceed WITHOUT checking  !"
            print "! available disk space.                       !"
            print "!                                             !"
            print "! RISK: BOOTLOOP OR SYSTEM CORRUPTION         !"
            print "! IF PARTITION SPACE IS FULL!                 !"
            print "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
            print " "
            
            # Masuk ke log juga
            printlog "-! [WARNING] SECURE CHECK DISABLED BY USER via $path/$flag_file_name"
            break 
        fi
    done
    # --- [MODIFIKASI SELESAI] ---

    # Hanya jalankan pengecekan jika flag_file TIDAK ditemukan
    if [ "$SKIP_MEM_CHECK" = "false" ]; then
        # cheking memory partition
        if [ "$TYPEINSTALL" = "kopi" ]; then
            printlog "- Checking Memory"
            # Cek partisi utama (jika ada file di root-nya tapi tidak ada subdir product/system_ext)
            if [ -d "$MODPATH/system" ] && [ ! -d "$MODPATH/system/product" ] && [ ! -d "$MODPATH/system/system_ext" ] && [ "$(ls -A "$MODPATH/system")" ]; then
                 _check_space "system" "$SYSTEM" "$MODPATH/system"
            fi
            
            # Cek sub-partisi secara spesifik
            _check_space "product" "$PRODUCT" "$MODPATH/system/product"
            _check_space "system_ext" "$SYSTEM_EXT" "$MODPATH/system/system_ext"

        else
            # Untuk mode systemless (misal Magisk), cek di /data
            if $BOOTMODE && [ -d "$MODPATH/system" ] && [ "$(ls -A "$MODPATH/system")" ]; then
                _check_space "/data" "/data" "$MODPATH/system"
            fi
        fi
    else
        printlog "-! Memory check skipped (Flag override active)."
    fi
}

PAR_CHECK_MB_TOTAL(){
    # Check Total Partition Size (MB)
    # $1 = Path Target
    if [ -d "$1" ]; then
        # Ambil kolom ke-2 (1K-blocks / Total)
        local MEM_KB=$(df -k "$1" | tail -n 1 | tr -s ' ' | cut -d' ' -f2)
        # Validasi: Pastikan hasil adalah angka
        case "$MEM_KB" in ''|*[!0-9]*) MEM_KB=0 ;; esac
        echo $((MEM_KB / 1024))
    else
        echo 0
    fi
}

PAR_CHECK_MB(){
    # Check Free/Available Space (MB)
    # $1 = Path Target
    if [ -d "$1" ]; then
        # [FIX] Ubah f3 (Used) jadi f4 (Available) agar akurat membaca SISA memori
        local MEM_KB=$(df -k "$1" | tail -n 1 | tr -s ' ' | cut -d' ' -f4)
        # Validasi: Pastikan hasil adalah angka
        case "$MEM_KB" in ''|*[!0-9]*) MEM_KB=0 ;; esac
        echo $((MEM_KB / 1024))
    else
        echo 0
    fi
}

MEM_CHECK_TMP (){
    # 1. Cek Ruang di MODPATH (Lokasi Instalasi/Extract)
    local T1=$(PAR_CHECK_MB "$MODPATH")
    local L1=$(PAR_CHECK_MB_TOTAL "$MODPATH")
    
    if [ "$T1" -lt 200 ]; then
        # [FIX] Koreksi typo: Log harusnya menampilkan $MODPATH, bukan $TMPDIR di sini
        printlog "[!] <$MODPATH> partition under 200MB (FREE=${T1}MB TOTAL=${L1}MB)"
    else
        sedlog "[+] <$MODPATH> Partition Free Space $T1 MB TOTAL=${L1}MB"
    fi
    
    # 2. Cek Ruang di TMPDIR (Hanya jika bukan mode bootmode/magisk manager)
    if ! $BOOTMODE; then
        local T2=$(PAR_CHECK_MB "$TMPDIR")
        local L2=$(PAR_CHECK_MB_TOTAL "$TMPDIR")
        
        if [ "$T2" -lt 200 ]; then
            printlog "[!] <$TMPDIR> partition under 200MB (FREE=${T2}MB TOTAL=${L2}MB)"
        else
            sedlog "[+] <$TMPDIR> Partition Free Space $T2 MB TOTAL=${L2}MB"
        fi
    fi
}

set_prop() {
  local property="$1"
  local value="$2"
  file_location="$3"
  if grep -q "${property}" "${file_location}"; then
    sed -i "s/\(${property}\)=.*/\1=${value}/g" "${file_location}"
  else
    echo "${property}=${value}" >>"${file_location}"
  fi
}
SETUP_WIZARD(){
	case $TYPEINSTALL in
	systemless)
	PROP_DIR=$MODPATH/system.prop
	touch $PROP_DIR
	set_prop "setupwizard.feature.baseline_setupwizard_enabled" "true" "$PROP_DIR"
	set_prop "ro.setupwizard.enterprise_mode" "1" "$PROP_DIR"
	set_prop "ro.setupwizard.rotation_locked" "true" "$PROP_DIR"
	set_prop "setupwizard.enable_assist_gesture_training" "true" "$PROP_DIR"
	set_prop "setupwizard.theme" "glif_v3_light" "$PROP_DIR"
	set_prop "setupwizard.feature.skip_button_use_mobile_data.carrier1839" "true" "$PROP_DIR"
	set_prop "setupwizard.feature.show_pai_screen_in_main_flow.carrier1839" "false" "$PROP_DIR"
	set_prop "setupwizard.feature.show_pixel_tos" "false" "$PROP_DIR"
	set_prop "ro.setupwizard.network_required" "false" "$PROP_DIR"
	;;
	kopi)
	PROP_FILE=$SYSTEM/build.prop
	sedlog "- Backuping $PROP_FILE TO $DIR_BACKUP/build.prop"
	cp -pf $PROP_FILE $DIR_BACKUP/build.prop
	set_prop "setupwizard.feature.baseline_setupwizard_enabled" "true" "$PROP_FILE"
	set_prop "ro.setupwizard.enterprise_mode" "1" "$PROP_FILE"
	set_prop "ro.setupwizard.rotation_locked" "true" "$PROP_FILE"
	set_prop "setupwizard.enable_assist_gesture_training" "true" "$PROP_FILE"
	set_prop "setupwizard.theme" "glif_v3_light" "$SYSTEM/product/build.prop"
	set_prop "setupwizard.feature.skip_button_use_mobile_data.carrier1839" "true" "$PROP_FILE"
	set_prop "setupwizard.feature.show_pai_screen_in_main_flow.carrier1839" "false" "$PROP_FILE"
	set_prop "setupwizard.feature.show_pixel_tos" "false" "$PROP_FILE"
	set_prop "ro.setupwizard.network_required" "false" "$PROP_FILE"
	;;
	esac
	}
	
MODULE_INSTALL(){
	local DIR_BACKUP=$LITEGAPPS/backup
	local packagename=`getp package.name $MODULE_TMP/litegapps-prop`
	local packageid=`getp package.id $MODULE_TMP/litegapps-prop`
	local packagesize=`getp package.size $MODULE_TMP/litegapps-prop`
	cdir $DIR_BACKUP
	
	
	#fix bootloop jika google files di instal di rom crdroid
	#if [ "$(GET_PROP ro.crdroid.display.version)" ] && [ $packageid = Files ] && [ $API -le 30 ]; then
		#printlog "[SKIP] $packagename in crdroid ROM"
		#return 0
	#fi
	
	# skip biar gk bootlop di miui atau hyper
	if [ -f $SYSTEM/framework/boot-miui-framework.vdex ]; then
		local RT="
		CarrierServices
		SetupWizard
		PixelSetupWizard
		"
		for YR in $RT; do
		if [ $packageid = $YR ]; then
			printlog "[SKIP] $packagename In MIUI/Hyper os"
			return 0
		fi
		done
	fi
	
	# litegapps config enable dan disable
	if [ $FCONFIG ]; then
		if [ $(getp $packageid $FCONFIG) = false ]; then
			printlog "[SKIP] $packagename by config"
			return 0
		fi
	fi
	
	# fix bootloop jika partisi /data tidak di clean flash dalam mode systemless
	local list1="
	GoogleKeyboard
	DeskClockGoogle
	"
	for A8 in $list1; do
		local blacklist=false
	  if [ $A8 = $packageid ]; then
	    local blacklist=true
	    break
	  fi
	 done
	
	if [ -f /data/system/packages.xml ] && [ $blacklist = true ]; then
		printlog "-[!] Skipping $packagename -> This Package For Non Systemless only"
		return 0
	elif [ $TYPEINSTALL = systemless ] && [ $blacklist = true ]; then
		printlog "-[!] Skipping $packagename -> This Package For Non Systemless Only"
		return 0
	else
		printlog "- Installing $packagename"
	fi
	
	
	#check package 
	if [ ! "$SDK" -eq "$(getp android_sdk $MODULE_TMP/module.prop)" ]; then
		printlog "-! This package for sdk : $(getp android_sdk $MODULE_TMP/module.prop)"
		printlog "-! Your sdk version : $SDK"
		printlog " "
		printlog "-! Install package $packagename Failed !!!"
		return 1
	fi
	if [ "$ARCH" != "$(getp android_arch $MODULE_TMP/module.prop)" ]; then
		printlog "! This package for arch : $(getp android_arch $MODULE_TMP/module.prop)"
		printlog "! Your arch version : $ARCH"
		printlog " "
		printlog "! Install package $packagename Failed !!!"
		return 1
	fi
	# Baca list remove sekali saja dan simpan ke variabel
    local LIST_REMOVE=""
    if [ -f "$MODULE_TMP/list-rm" ]; then
        LIST_REMOVE=$(cat "$MODULE_TMP/list-rm")
    fi
	# remove file and backup
	if [ -n "$LIST_REMOVE" ]; then
	for Y in $SYSTEM $PRODUCT $SYSTEM_EXT; do
     for G in app priv-app; do
        for P in $LIST_REMOVE; do
           if [ -d $Y/$G/$P ]; then
             if [ $TYPEINSTALL = systemless ]; then
             	if [ "$KSU_NEXT" = true ] || [ "$KSU" = true ] || [ "$APATCH" = true ]; then
             	# debloat by ksu/apatch 
             		if [ $SYSTEM = $Y ]; then
             			printlog "- Debloating KSU/APATCH $Y/$G/$P"
             			mkdir -p $MODPATH/system/$G
             			mknod $MODPATH/system/$G/$P c 0 0
                	elif [ $SYSTEM_EXT = $Y ]; then
                		printlog "- Debloating KSU/APATCH $Y/$G/$P"
                		mkdir -p $MODPATH/system/system_ext/$G
                		mknod $MODPATH/system/system_ext/$G/$P c 0 0
                	elif [ $PRODUCT = $Y ]; then
                    	printlog "- Debloating KSU/APATCH $Y/$G/$P"
                    	mkdir -p $MODPATH/system/product/$G
                    	mknod $MODPATH/system/product/$G/$P c 0 0
                	fi
             	else
             	# debloat by magisk
             		if [ $SYSTEM = $Y ]; then
             			printlog "- Debloating systemless2 $Y/$G/$P"
             			mkdir -p $MODPATH/system/$G/$P/.replace
                	elif [ $SYSTEM_EXT = $Y ]; then
                		printlog "- Debloating systemless2 $Y/$G/$P"
                		mkdir -p $MODPATH/system/system_ext/$G/$P/.replace
                	elif [ $PRODUCT = $Y ]; then
                    	printlog "- Debloating systemless2 $Y/$G/$P"
                    	mkdir -p $MODPATH/system/product/$G/$P/.replace
                	fi
             	fi
             elif [ $TYPEINSTALL = kopi ]; then
               #[ ! -d $MODPATH/system/etc/kopi/modules/litegapps ] && mkdir -p $MODPATH/system/etc/kopi/modules/litegapps
               [ ! -d $KOPIMOD ] && mkdir -p $KOPIMOD
               printlog "-+ Removing  $Y/$G/$P"
               echo "$P" >> $KOPIMOD/list-package-remove
               echo "$Y/$G/$P" >> $KOPIMOD/list-debloat
               del $Y/$G/$P
             fi
           fi
        done
     done
	done
	fi
	
	# Copying files
	sedlog "- Copying <$MODULE_TMP/system> to <$MODPATH/system>"
	cp -rdf $MODULE_TMP/system/* $MODPATH/system/
	listlog $MODPATH/system
	[ $SYSTEMLESSUP ] || SYSTEMLESSUP=$MODPATH
	
	if [ $packageid = "SetupWizard" ]; then
	#add buildprop config
	printlog "-+ Add config Setup Wizard in build.prop"
	SETUP_WIZARD
	fi
}

MODULE_UNINSTALL(){
	
	local DIR_BACKUP=$LITEGAPPS/backup

cdir $DIR_BACKUP
printlog "- Uninstalling $(getp package.name $MODULE_TMP/litegapps-prop)"
if [ -f $DIR_BACKUP/list-debloat ]; then
	for P in $(cat $DIR_BACKUP/list-debloat); do
		[ ! -d $P ] && cdir $P
		printlog "- Restoring $P"
		sedlog "- copying $DIR_BACKUP${P} T0 $DIR_i/"
		cp -rdf $DIR_BACKUP${P}/* $P/
		#set permissions
		chmod 644 $P/$(basename $P).apk
		chcon -h u:object_r:system_file:s0 $P/$(basename $P).apk
		chmod 755 $P
		chcon -h u:object_r:system_file:s0 $P
	done
fi


# restore product/build.prop
if [ -f $DIR_BACKUP/build.prop ]; then
	cp -pf $DIR_BACKUP/build.prop $SYSTEM/build.prop
fi
del $DIR_BACKUP

	

	}

# info_value <text>: only [A-Za-z0-9._,:-], so a value can never break or run
# anything in the shell script it is written into.
info_value(){ printf '%s' "$1" | tr -cd 'A-Za-z0-9._,:-'; }

# put_lines <file> <marker line> <lines file>: the lines in place of the marker.
# Two plain passes rather than r and d in one: every sed does these alike.
put_lines(){
	sed -i "/^$2\$/r $3" "$1"
	sed -i "/^$2\$/d" "$1"
}

# info_apps <dir> <kind>: app folders under any app/ or priv-app/ in <dir>,
# comma separated. kind "installed" leaves out debloat entries (an empty folder
# with .replace for Magisk, a 0:0 char device for KernelSU/APatch); kind
# "removed" lists only those.
info_apps(){
	local d
	[ -d "$1" ] || return 0
	find "$1" \( -type d -o -type c \) 2>/dev/null | grep -E '/(priv-)?app/[^/]+$' | while IFS= read -r d; do
		if [ -c "$d" ] || [ -e "$d/.replace" ]; then
			[ "$2" = removed ] && echo "${d##*/}"
		else
			[ "$2" = installed ] && echo "${d##*/}"
		fi
	done | sort -u | tr '\n' ',' | sed 's/,$//'
}

# write_litegapps_info <menu script>: finish the litegapps info block in
# /system/bin/litegapps, the one LiteGapps file an app (Lico) can read without
# root - a custom ro.* prop gets the default_prop label, which apps cannot
# read. The build already wrote what it knows (_litegapps_write_info in
# lib/litegapps.sh) and left "# @LITEGAPPS_INSTALL_INFO@" for this install's
# part. The names use "_" because the lines are shell: "a.b=c" would run as a
# command. Every install writes its own copy, so with both a kopi and a
# systemless install, the copy Android shows at /system/bin/litegapps (the
# module's, while it is enabled) names the install that is actually in use.
write_litegapps_info(){
	local target="$1" prop="$MODPATH/module.prop" info="$TMPDIR/litegapps_info"
	local manager removed sdk android built
	[ -f "$target" ] || return 0
	if [ "$TYPEINSTALL" = systemless ]; then
		if [ "$KSU_NEXT" = true ]; then manager=kernelsu_next
		elif [ "$KSU" = true ]; then manager=kernelsu
		elif [ "$APATCH" = true ]; then manager=apatch
		else manager=magisk
		fi
		removed="$(info_apps "$MODPATH/system" removed)"
	else
		# kopi deletes the ROM's apps for real and keeps their names
		[ "$BOOTMODE" = true ] && manager=android || manager=recovery
		[ -f "$KOPIMOD/list-package-remove" ] && removed="$(sort -u "$KOPIMOD/list-package-remove" | tr '\n' ',' | sed 's/,$//')"
	fi
	{
		echo "litegapps_install_type=$(info_value "$TYPEINSTALL")"
		echo "litegapps_install_manager=$manager"
		echo "litegapps_install_date=$(date +%Y-%m-%d)"
		echo "litegapps_install_time=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
		echo "litegapps_installed=$(info_value "$(info_apps "$MODPATH/system" installed)")"
		echo "litegapps_removed=$(info_value "$removed")"
		# a universal zip (LiteGapps microG) names no arch or SDK in its build
		# part, only litegapps_target_*: write the device's own here
		if grep -q '^# @LITEGAPPS_INSTALL_INFO@$' "$target" && ! grep -q '^litegapps_arch=' "$target"; then
			echo "litegapps_arch=$(info_value "$ARCH")"
			echo "litegapps_sdk=$(info_value "$API")"
			echo "litegapps_android=$(info_value "$(get_android_version "$API")")"
		fi
	} > "$info.install"
	if grep -q '^# @LITEGAPPS_INSTALL_INFO@$' "$target"; then
		put_lines "$target" "# @LITEGAPPS_INSTALL_INFO@" "$info.install"
	else
		# a zip built before the build wrote its part: all of it from module.prop
		sdk="$(getp litegapps_sdk "$prop")"
		[ -n "$sdk" ] || sdk=$API
		android="$(getp litegapps_android "$prop")"
		[ -n "$android" ] || android="$(get_android_version "$sdk")"
		# zips before litegapps_build_date only have date=DD-MM-YYYY
		built="$(getp litegapps_build_date "$prop")"
		[ -n "$built" ] || built="$(getp date "$prop" | sed -n 's/^\([0-9][0-9]\)-\([0-9][0-9]\)-\([0-9][0-9][0-9][0-9]\)$/\3-\2-\1/p')"
		{
			echo "# >>> litegapps info: written by the build and the installer, read by Lico. Do not edit."
			echo "litegapps_version=$(info_value "$(getp version "$prop")")"
			echo "litegapps_version_code=$(info_value "$(getp versionCode "$prop")")"
			echo "litegapps_variant=$(info_value "$(getp litegapps_variant "$prop")")"
			echo "litegapps_arch=$(info_value "$ARCH")"
			echo "litegapps_sdk=$(info_value "$sdk")"
			echo "litegapps_android=$(info_value "$android")"
			echo "litegapps_build_status=$(info_value "$(getp litegapps_status "$prop")")"
			echo "litegapps_builder=$(info_value "$(getp author "$prop")")"
			echo "litegapps_build_date=$(info_value "$built")"
			cat "$info.install"
			echo "# <<< litegapps info"
		} > "$info"
		if grep -q '^# @LITEGAPPS_INFO@$' "$target"; then
			put_lines "$target" "# @LITEGAPPS_INFO@" "$info"
		else
			# a menu script without either marker: the block under the shebang
			sed -i "1r $info" "$target"
		fi
	fi
	sedlog "- LiteGapps info written to <$target>"
	sed -n '/^# >>> litegapps info/,/^# <<< litegapps info/p' "$target" >> $log
	del "$info" "$info.install"
}

# warn_other_install: LiteGapps installed both ways at once. Android then reads
# the systemless module's copy of every file both installs have, while the
# module is enabled.
warn_other_install(){
	local other
	case $TYPEINSTALL in
	systemless)
		other="$SYSTEM/etc/kopi/modules/litegapps/module.prop"
		if [ -f "$other" ]; then
			printlog "! LiteGapps $(getp version "$other") is also installed in the system (kopi)."
			printlog "  While this module is enabled, Android uses the module's files."
		fi
	;;
	kopi)
		other="/data/adb/modules/litegapps"
		if [ -f "$other/module.prop" ] && [ ! -f "$other/remove" ] && [ ! -f "$other/disable" ]; then
			printlog "! LiteGapps $(getp version "$other/module.prop") is also installed as a systemless module."
			printlog "  While that module is enabled, Android uses its files, not this system install."
		fi
	;;
	esac
}


# main path
INITIAL install

#bin
bin=$MODPATH/bin/$ARCH

# Check the zip was built for this device before anything else: an arm zip on
# an arm64 device has no bin/arm64, and every later step would fail with a
# less useful message. Zips record their target in module.prop; older ones do
# not, so fall back to whether binaries for this architecture are bundled.
ZIP_ARCH="$(getp litegapps_arch $MODPATH/module.prop)"
ZIP_SDK="$(getp litegapps_sdk $MODPATH/module.prop)"
if [ -n "$ZIP_ARCH" ] && [ "$ZIP_ARCH" != "$ARCH" ]; then
	report_bug "this zip is for $ZIP_ARCH, but this device is $ARCH - download the $ARCH build"
fi
if [ -n "$ZIP_SDK" ] && [ "$ZIP_SDK" != "$API" ]; then
	report_bug "this zip is for Android $(get_android_version $ZIP_SDK) (SDK $ZIP_SDK), but this device runs Android $(get_android_version $API) (SDK $API) - download the SDK $API build"
fi
if [ ! -d "$bin" ]; then
	ZIP_BINS=""
	for D in "$MODPATH"/bin/*/; do
		[ -d "$D" ] && ZIP_BINS="$ZIP_BINS $(basename "$D")"
	done
	report_bug "this zip has no binaries for $ARCH (it has:${ZIP_BINS:- none}) - download the $ARCH build"
fi

chmod -R 755 $bin

MEM_CHECK_TMP

#checking format file
if [ -f $files/files.tar.xz ]; then
	format_file=xz
elif [ -f $files/files.tar.br ]; then
	format_file=brotli
else
	report_bug "File Gapps not found or format not support"
	listlog $files
fi
sedlog "Format file : $format_file"

#checking architecture executable support
test ! -f $bin/tar && report_bug "your architecture is not supported or not compatible with your device"

#checking executable (zip is no longer needed on the device: logs are tar.gz)
for W in $format_file tar; do
	test ! -f $bin/$W && report_bug "Please add executable <$W> in <$bin/$W>"
done

MEM_CHECK_TMP

#extracting file format
printlog "- Extracting Gapps"
case $format_file in
xz)
	$bin/xz -d $files/files.tar.xz || report_bug "Failed extract <files.tar.xz>"
;;
brotli)
	$bin/brotli -dj $files/files.tar.br || report_bug "Failed extract <files.tar.br>"
	;;
*)
	report_bug "File format not support"
	listlog $files ;;
esac

MEM_CHECK_TMP

#extract tar files
printlog "- Extracting Archive"
if [ -f $files/files.tar ]; then
	sedlog "Extracting $files/$ARCH.tar"
	$bin/tar -xf $files/files.tar -C $TMPDIR
	listlog $files
else
	report_bug "File <files.tar> not found !!!"
fi

MEM_CHECK_TMP


#### Diference litegappsX
if [ $(getp litegapps_type $MODPATH/module.prop) = litegappsx ]; then
	sedlog "LiteGapps Type : LiteGapps X"
	litegappsx
else
	sedlog "LiteGapps Type : LiteGapps Reguler"
fi
#### End defference litegappsX

MEM_CHECK_TMP

#checking sdk files
if [ ! -d $TMPDIR/$ARCH/$API ]; then
	print "+ Architecture Support"
	for A1 in $(ls -1 $TMPDIR); do
		printlog "         $A1"
	done
	print "+ Android Version Support"
	for A2 in $(ls -1 $TMPDIR/$ARCH); do
		printlog "         $(get_android_version $A2)"
	done
	report_bug "Your Android Version Not Support"
fi


#copying file
printlog "- Copying Gapps"
sysdirtarget=$MODPATH/system
vendirtarget=$MODPATH/system/vendor
cdir $sysdirtarget
#cdir $vendirtarget

MEM_CHECK_TMP

if [ -d $TMPDIR/$ARCH/$API/system ]; then
	sedlog "- Copying system"
	listlog $TMPDIR
	cp -af $TMPDIR/$ARCH/$API/system/* $sysdirtarget/
	del TMPDIR/$ARCH/$API/system
fi

MEM_CHECK_TMP


if [ -d $TMPDIR/$ARCH/$API/vendor ]; then
	sedlog "- Copying vendor"
	listlog $TMPDIR
	cp -af $TMPDIR/$ARCH/$API/vendor/* $vendirtarget/
	del $TMPDIR/$ARCH/$API/vendor
fi


# modules
list_config="
/sdcard
/data/media/0
/system
/vendor
/product
/system_ext
/data
/dev
"

for YY in $list_config; do
	if [ -f $YY/litegapps.config ]; then
		FCONFIG=$YY/litegapps.config
		printlog "- Config Detected : $FCONFIG"
		break
	fi
done

MEM_CHECK_TMP

SDK=$API
ARCH=$ARCH
MODULES="$MODPATH/modules"
MODULE_TMP="$TMPDIR/module_tmp"

# [FIX 1] Cek apakah folder modules ada DAN ada isinya (tanpa mencoba menghapusnya)
if [ -d "$MODULES" ] && [ "$(ls -A "$MODULES")" ]; then
    printlog "- Modules Detected"
    
    # [FIX 2] Loop file dengan aman
    for LIST_MODULES in $(find "$MODULES" -type f 2>/dev/null); do
        if [ -f "$LIST_MODULES" ]; then
            sedlog "- Extracting <$LIST_MODULES>"
            
            # Bersihkan tmp sebelum mulai
            del "$MODULE_TMP"
            cdir "$MODULE_TMP"
            
            sedlog "- Unzip <$LIST_MODULES> to <$MODULE_TMP>"
            
            # [FIX 3] Silent unzip (agar tidak terlihat error merah di log)
            unzip -o "$LIST_MODULES" -d "$MODULE_TMP" >/dev/null 2>&1
            
            # listlog "$MODULE_TMP" # Opsional
            
            if [ -f "$MODULE_TMP/litegapps-prop" ]; then
                MODULE_INSTALL
                sedlog "- Remove processed: $LIST_MODULES"
                del "$LIST_MODULES"
            else
                printlog "! Failed installing module <$(basename "$LIST_MODULES")> (litegapps-prop not found)"
                # [FIX 4] Hapus 'continue' agar script tetap menjalankan pembersihan di bawah
            fi
            
            # Bersihkan folder temp setelah proses (sukses maupun gagal)
            del "$MODULE_TMP"
        fi
    done
    
    # Hapus folder modules utama jika sudah kosong
    rmdir "$MODULES" 2>/dev/null
fi

MEM_CHECK_TMP

SET_PERM_PARTITION


#addon.d
if [ $TYPEINSTALL = kopi ]; then
	printlog "- Installing addon.d"
	test ! -d $SYSTEM/addon.d && mkdir -p $SYSTEM/addon.d
	cp -pf $MODPATH/bin/27-litegapps.sh $SYSTEM/addon.d/
	chmod 755 $SYSTEM/addon.d/27-litegapps.sh
fi

#litegapps menu
cdir $MODPATH/system/bin
cp -pf $MODPATH/bin/litegapps $MODPATH/system/bin/
chmod 755 $MODPATH/system/bin/litegapps
chmod 755 $MODPATH/action.sh
write_litegapps_info $MODPATH/system/bin/litegapps
warn_other_install

#Litegapps service
if [ ! -f $LITEGAPPS/disable_post_fs ] && [ $TYPEINSTALL = systemless ]; then
	printlog "- Installing litegapps post-fs"
	cp -pf $MODPATH/bin/litegapps-post-fs $MODPATH/service.sh
	chmod 755 $MODPATH/service.sh
fi

#check partition ro/rw
partition_check

ls -alZR $MODPATH/system > $LITEGAPPS/log/system_modpath
for T in $SYSTEM $PRODUCT $SYSTEM_EXT; do
	if [ -d $T ] && [ "$(ls -A $T)" ]; then
		ls -alZR $T > $LITEGAPPS/log/$(basename ${T}).old
	else
		sedlog "! <$T> not found"
	fi

done


# Checking memory partition
MEM_CHECK_TMP
PARTITION_MEM_CHECK


printlog "- Cleaning cache"
LIST_CACHE="
$files
$MODPATH/modules
"
for W in $LIST_CACHE ; do
	sedlog "- removing cache $W"
	del $W
done

if [ $TYPEINSTALL = systemless ]; then
# creating log
make_log
fi

# terminal tips
terminal_tips

if [ $TYPEINSTALL = kopi ] && [ ! -d $SYSTEM/addon.d ]; then
	printlog "! Your ROM does not support addon.d ... and you must install litegapps after reinstalling or updating the ROM."
	printlog " "
fi



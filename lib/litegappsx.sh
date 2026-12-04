#################################################
# lib/litegappsx.sh
#
# LiteGappsX product: restore / make / clean.
# Sourced by build.sh (shared helpers + globals, see lib/litegapps.sh header).
#
# Copyright 2020 - 2026 The LiteGapps Project
#################################################

# per-variant config reader (BASED is set by the caller loop)
read_config(){ getp "$1" "$BASED/config"; }

#################################################
# litegapps info block of the zip's bin/litegapps (see lib/litegapps.sh,
# _litegapps_write_info, and .claude/rules/litegapps-info.md). The zip is
# universal, so instead of litegapps_arch / litegapps_sdk it names what it
# supports (litegapps_target_*), and the installer adds the device's own
# arch, sdk and android to the install part.
# _litegappsx_write_info <bin/litegapps in the build tree> <zip name>
#################################################
_litegappsx_write_info(){
	local target="$1" zipname="$2" info="$tmp/litegapps_info" sdks first last apps commit
	if [ ! -f "$target" ] || ! grep -q '^# @LITEGAPPS_INFO@$' "$target"; then
		printlog "! <$target> has no # @LITEGAPPS_INFO@ line, litegapps info not written"
		return 0
	fi
	sdks="$(ls -1 "$BASED/gapps/cross_sdk" 2>/dev/null | grep -E '^[0-9]+$' | sort -n)"
	first="$(echo "$sdks" | head -n1)"
	last="$(echo "$sdks" | tail -n1)"
	apps="$(find "$BASED/gapps/cross_system" -type d 2>/dev/null | grep -E '/(priv-)?app/[^/]+$' | sed 's|.*/||' | sort -u | tr '\n' ',' | sed 's/,$//')"
	commit="$(git -C "$base" rev-parse --short HEAD 2>/dev/null)"
	{
		echo "# >>> litegapps info: written by the build and the installer, read by Lico. Do not edit."
		echo "litegapps_version=$(_litegapps_info_value "v$PROP_VERSION")"
		echo "litegapps_version_code=$(_litegapps_info_value "$PROP_VERSIONCODE")"
		echo "litegapps_codename=$(_litegapps_info_value "$(get_config codename)")"
		echo "litegapps_variant=$(_litegapps_info_value "$VARIANT")"
		echo "litegapps_type=litegappsx"
		echo "litegapps_target_arch=arm,arm64,x86,x86_64"
		echo "litegapps_target_sdk=$(_litegapps_info_value "$(echo "$sdks" | tr '\n' ',' | sed 's/,$//')")"
		echo "litegapps_target_android=$(_litegapps_info_value "$(get_android_version "$first")-$(get_android_version "$last")")"
		echo "litegapps_build_status=$(_litegapps_info_value "$PROP_STATUS")"
		echo "litegapps_builder=$(_litegapps_info_value "$PROP_BUILDER")"
		echo "litegapps_build_date=$(date +%Y-%m-%d)"
		echo "litegapps_build_time=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
		echo "litegapps_build_commit=$(_litegapps_info_value "$commit")"
		echo "litegapps_zip=$(_litegapps_info_value "$zipname")"
		echo "litegapps_gapps_source=sdk.zip,cross_system.zip"
		echo "litegapps_compression=$(_litegapps_info_value "$(get_config compression)")"
		echo "litegapps_compression_level=$(_litegapps_info_value "$(get_config compression.level)")"
		echo "litegapps_zip_level=$(_litegapps_info_value "$(get_config zip.level)")"
		echo "litegapps_gapps=$(_litegapps_info_value "$apps")"
		echo "litegapps_apps_version=$(_litegapps_info_value "$(read_config apps.version)")"
		echo "# @LITEGAPPS_INSTALL_INFO@"
		echo "# <<< litegapps info"
	} > "$info"
	sed -i "/^# @LITEGAPPS_INFO@\$/r $info" "$target"
	sed -i '/^# @LITEGAPPS_INFO@$/d' "$target"
	sedlog "- litegapps info in <$target>"
	cat "$info" >> $log
	rm -f "$info"
}

#################################################
# Build one flashable zip for the current $BASED variant
#################################################
make_flashable_litegappsx(){
		tmp77=$tmp
		cdir $tmp77
		printlog "- Build flashable"
		# one zip for every device: the installer runs bin/<device arch>
		for YR in arm arm64 x86 x86_64; do
			copy_binary_flashable $YR $tmp77/bin/$YR
		done
			# copy installer payload (kopi installer)
			for W in 27-litegapps.sh litegapps-post-fs litegapps; do
				if [ -f $utils/$W ]; then
					cp -pf $utils/$W $tmp77/bin/
				else
					ERROR "utils <$utils/$W> not found"
				fi
			done
			# LICENSE
			if [ -f $utils/LICENSE ]; then
				cp -pf $utils/LICENSE $tmp77/
			else
				ERROR "LICENSE <$utils/LICENSE> not found"
			fi

			cp -af $utils/kopi/* $tmp77/

		# action.sh
			if [ -f $utils/action.sh ]; then
				cp -pf $utils/action.sh $tmp77/
			else
				ERROR "action.sh <$utils/action.sh> not found"
			fi
		# WebUI of the systemless module (the root manager opens <module>/webroot)
			if [ -f $utils/webroot/index.html ]; then
				cp -af $utils/webroot $tmp77/
			else
				ERROR "webroot <$utils/webroot> not found"
			fi
		# Customize.sh
			if [ -f $utils/customize.sh ]; then
				cp -pf $utils/customize.sh $tmp77/
			else
				ERROR "Customize.sh <$utils/customize.sh> not found"
			fi
		# copy file.tar.(type archive) in tmp
		cdir $tmp77/files
		if [ $(get_config litegapps.tar) = "multi" ] && [ -f $tmpfiles/files.tar.$(get_config compression) ]; then
		cp -pf $tmpfiles/files.tar.$(get_config compression) $tmp77/files/
		else
		cp -pf $tmp/files.tar.$(get_config compression) $tmp77/files/
		rm -rf $tmp/files.tar.$(get_config compression)
		fi

		# add modules files
		if [ $(read_config modules) = true ]; then
			test ! -d $tmp77/modules && cdir $tmp77/modules
			if [ -d $BASED/modules/$W_ARCH/$W_SDK ]; then
				cp -af $BASED/modules/$W_ARCH/$W_SDK/* $tmp77/modules/
			else
				printlog "[ERROR] <$BASED/modules/$W_ARCH/$W_SDK> not found"
				sleep 3s
				return 1
			fi
		else
			print "# Modules is disable"
		fi

		local MODULE_PROP=$tmp77/module.prop
		local MODULE_DESC=`read_config desc`
		local MODULE_UPDATE=https://raw.githubusercontent.com/litegapps/updater/main/core/litegappsx/$(read_config dir_name)/update.json
		SED "$(getp litegapps_type $MODULE_PROP)" "litegappsx" $MODULE_PROP
		SED "$(getp name $MODULE_PROP)" "$NAME $PROP_STATUS" $MODULE_PROP
		SED "$(getp id $MODULE_PROP)" "litegapps" $MODULE_PROP
		SED "$(getp author $MODULE_PROP)" "$PROP_BUILDER" $MODULE_PROP
		SED "$(getp version $MODULE_PROP)" "v${PROP_VERSION}" $MODULE_PROP
		SED "$(getp versionCode $MODULE_PROP)" "$PROP_VERSIONCODE" $MODULE_PROP
		SED "$(getp date $MODULE_PROP)" "$(date +%d-%m-%Y)" $MODULE_PROP
		SED "$(getp description $MODULE_PROP)" "$MODULE_DESC" $MODULE_PROP
		sed -i 's,'"$(getp updateJson $MODULE_PROP)"','"${MODULE_UPDATE}"',g' $MODULE_PROP
		# What the installer writes into the litegapps info block of
		# /system/bin/litegapps. No litegapps_arch / litegapps_sdk: this zip is
		# for every arch and SDK, so the installer takes the device's own.
		sed -i '/^litegapps_variant=/d;/^litegapps_status=/d;/^litegapps_build_date=/d' $MODULE_PROP
		{
			echo "litegapps_variant=$VARIANT"
			echo "litegapps_status=$PROP_STATUS"
			echo "litegapps_build_date=$(date +%Y-%m-%d)"
		} >> $MODULE_PROP

		#set time stamp
		set_time_stamp $tmp77

		local NAME_ZIP="$(read_config name | sed "s/ /-/g")-v${PROP_VERSION}-${PROP_STATUS}.zip"
		local OUT_ZIP=$out/litegappsx/$(read_config dir_name)/v${PROP_VERSION}/$NAME_ZIP
		_litegappsx_write_info $tmp77/bin/litegapps "$NAME_ZIP"
		make_zip $tmp77 $OUT_ZIP
	}

#################################################
# Build the current $VARIANT / $BASED
#################################################
_litegappsx_build_variant(){
	NAME=`read_config name`
	BIN_ARCH=arm
	sedlog "Building $NAME"
	printmid "Building $NAME"
	printlog " "
	printlog "Version : $PROP_VERSION (${PROP_VERSIONCODE})"
	printlog "Builder : $PROP_BUILDER"
	printlog "Status  : $PROP_STATUS"
	printlog "Compressions : $PROP_COMPRESSION"
	printlog "Compressions Level : $PROP_COMPRESSION_LEVEL"
	printlog " "
	[ -d $tmp ] && del $tmp && cdir $tmp || cdir $tmp
	#copying gapps
	if [ -d $BASED/gapps ]; then
	cp -af $BASED/gapps/* $tmp/
	else
	printlog "[ERROR] <$BASED/gapps/> not found"
	sleep 3s
	return 1
	fi
	# litegapps system compress
	if [ "$apk_compessed_type" = litegapps_compress ]; then
	lgapps_unzip
	make_tar
	fi
	make_tar_arch
	make_archive
	make_flashable_litegappsx
}

#################################################
# restore / make / clean entrypoints
#################################################
litegappsx_variants(){
	local d
	for d in "$base"/core/litegappsx/*/; do
		[ -f "${d}config" ] && basename "$d"
	done
}

litegappsx_restore(){
	local i
	for i in $(get_config litegappsx.restore | sed "s/,/ /g"); do
		BASED="$base/core/litegappsx/$i"
		if [ -d "$BASED" ]; then
			_litegappsx_restore_variant
		else
			printlog "! [SKIP] litegappsx variant <$i> not found"
		fi
	done
}

litegappsx_make(){
	local LIST i
	if [ "$VARIANT" ]; then
	LIST=$VARIANT
	else
	LIST=`get_config litegappsx.type | sed "s/,/ /g"`
	fi
	for i in $LIST; do
		export VARIANT=$i
		BASED="$base/core/litegappsx/$i"
		if [ ! -d "$BASED" ]; then
			ERROR "[ERROR] litegappsx variant <$i> not found <$BASED>"
		fi
		_litegappsx_build_variant
	done
}

litegappsx_clean(){
	local v
	for v in $(litegappsx_variants); do
		clean_variant_dirs "$base/core/litegappsx/$v"
	done
}

#################################################
# restore body
#
# The sources are files-server/litegappsx/<dir_name>/{sdk,cross_system}.zip
# on SourceForge (and its Drive mirror), fetched with fetch_source like the
# litegapps variants. They used to come from gitlab.com/litegapps, which no
# longer exists.
#   sdk.zip          cross_sdk/<sdk>/system/...  framework files per Android
#   cross_system.zip cross_system/system/...     microG, Companion, GsfProxy,
#                                                Aurora and their permissions
# The installer can also take an arch/<arch>/ tree (arch.zip); microG needs
# none, since its APKs carry the libraries of every ABI.
#################################################
_litegappsx_restore_variant(){
	local GAPPS_FILES=$BASED/files GAPPS=$BASED/gapps DIR NUM=0 W ZIP
	DIR=$(read_config dir_name)
	cdir $GAPPS_FILES
	printlog " "
	printlog "        LiteGappsX $DIR restore"
	printlog " "
	# a fresh tree, so nothing of an older source is left behind
	del $GAPPS
	cdir $GAPPS
	for W in sdk cross_system; do
		NUM=$((NUM + 1))
		ZIP=$GAPPS_FILES/$W.zip
		# a cached zip is only trusted when it tests clean
		if [ -f "$ZIP" ] && unzip -tq "$ZIP" >/dev/null 2>&1; then
			printlog "${NUM}. Available •> <$ZIP>"
		else
			del "$ZIP"
			printlog "${NUM}. Downloading : litegappsx/$DIR/$W.zip"
			fetch_source "litegappsx/$DIR/$W.zip" "$ZIP"
			printlog "     File size : $(du -sh "$ZIP" 2>/dev/null | cut -f1)"
		fi
		printlog "     Extracting : $W.zip"
		if unzip -o "$ZIP" -d "$GAPPS" >/dev/null 2>&1; then
			printlog "     Extract status : Successful"
		else
			printlog "     Extract status : Failed !!"
			printlog "     REMOVING FILES"
			del "$ZIP" "$GAPPS"
			exit 1
		fi
	done
}

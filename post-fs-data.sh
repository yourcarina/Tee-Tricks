#!/system/bin/sh

MODPATH=${0%/*}

source "${MODPATH}/variable.sh" || exit 1
source "${MODPATH}/function.sh" || exit 1

if [ -x /data/adb/ksud ] && [ "$(/data/adb/ksud -V)" -lt 10818 ]; then
	touch "${MODPATH}/disable"
fi

# 清理和替换属性，避免与service.sh重复
for prop in $(getprop | grep -E "lineage|aosp_|eng.|dev-keys|test-keys|userdebug" | cut -d ":" -f 1 | tr -d '[]'); do
	replace_value_resetprop "$prop" "lineageos." ""
	replace_value_resetprop "$prop" "lineage_" ""
	replace_value_resetprop "$prop" "aosp_" ""
	replace_value_resetprop "$prop" "eng." ""
	replace_value_resetprop "$prop" "dev-keys" "release-keys"
	replace_value_resetprop "$prop" "test-keys" "release-keys"
	replace_value_resetprop "$prop" "userdebug" "user"
done

# 处理前缀（已优化以避免冗余检查）
for prefix in system vendor system_ext product oem odm vendor_dlkm odm_dlkm bootimage; do
	# 每个前缀仅检查和重置属性一次
	check_resetprop "ro.${prefix}.build.tags" release-keys
	check_resetprop "ro.${prefix}.build.type" user

	# 替换所有相关属性中的值
	for prop in ro.${prefix}.build.description ro.${prefix}.build.fingerprint ro.product.${prefix}.name; do
		replace_value_resetprop "$prop" "aosp_" ""
	done
done
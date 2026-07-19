#!/system/bin/sh

MODPATH=${0%/*}

source "${MODPATH}/variable.sh" || exit 1
source "${MODPATH}/function.sh" || exit 1

# 等待设备完全启动
while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 8; done

# 设备首次解锁时等待系统数据解密
until [ -d "/sdcard/Android" ]; do sleep 8; done

# 若标记文件缺失则设置 Zygisk
if [ ! -f "${ZYGISKSU_MARK_FILE}" ]; then
	"${DEP_ZYGISKSU_DAEMON}" memory-type anonymous >/dev/null 2>&1
	"${DEP_ZYGISKSU_DAEMON}" denylist-policy whitelist >/dev/null 2>&1
	"${DEP_ZYGISKSU_DAEMON}" enforce-denylist just_umount >/dev/null 2>&1
	"${DEP_ZYGISKSU_DAEMON}" linker system >/dev/null 2>&1
	touch "${ZYGISKSU_MARK_FILE}"
fi

# 启动 cron 定时任务
crond -c $MODPATH/cron

### Props 属性修改###

# 定期删除自定义 ROM 属性
while true; do
	hexpatch_deleteprop "LSPosed" \
		"marketname" "custom.device" "modversion" "kernel.qemu" \
		"lineage" "aospa" "pixelexperience" "evolution" "pixelos" "pixelage" "crdroid" "crDroid" \
		"aicp" "arter97" "blu_spark" "cyanogenmod" "deathly" "elementalx" "elite" "franco" "hadeskernel" \
		"morokernel" "noble" "optimus" "slimroms" "sultan" "aokp" "bharos" "calyxos" "calyxOS" "divestos" \
		"emteria.os" "grapheneos" "indus" "iodéos" "kali" "nethunter" "omnirom" "paranoid" "replicant" \
		"resurrection" "rising" "remix" "shift" "volla" "icosa" "kirisakura" "infinity" "Infinity"

	# 下次检查前等待1小时
	sleep 3600
done &

### 通用修改 ###

# 为构建属性设置前缀
for prefix in bootimage odm odm_dlkm oem product system system_ext vendor vendor_dlkm; do
	check_resetprop ro.${prefix}.build.type user
	check_resetprop ro.${prefix}.keys release-keys
	check_resetprop ro.${prefix}.build.tags release-keys
done

# 基于启动状态的可能起作用的属性重置
# 例如模块导致的启动状态属性被设置为 rec 模式影响系统正常启动
# 此时重设属性确保系统正常启动
# 注意：此语句与 OTA 升级、正常 rec 刷写有冲突！进行上述操作时务必卸载模块！
for prop in ro.bootmode ro.boot.bootmode ro.boot.mode vendor.bootmode vendor.boot.bootmode vendor.boot.mode; do
	maybe_resetprop "$prop" recovery unknown
done

# SafetyNet/银行应用程序兼容性
check_resetprop sys.oem_unlock_allowed 0
check_resetprop ro.oem_unlock_supported 0
check_resetprop net.tethering.noprovisioning true
check_resetprop ro.boot.verifiedbootstate green

# ADBD/adb_root 状态欺骗
check_resetprop init.svc.adbd stopped
hexpatch_deleteprop init.svc.adb_root

# Init.rc 调整
check_resetprop init.svc.flash_recovery stopped

# 伪装解密状态
check_resetprop ro.crypto.state encrypted

# Secure Boot 锁定属性设置
# 适用于公版 CPU
check_resetprop ro.secure 1
check_resetprop ro.secureboot.devicelock 1
check_resetprop ro.secureboot.lockstate locked

# 禁用网络调试和 ADB
check_resetprop ro.force.debuggable 0
check_resetprop ro.debuggable 0
check_resetprop ro.adb.secure 1

# 对原生桥接（Native Bridge）属性的处理
# 注意：这可能会导致某些应用或功能失效
# 比如使用 AppDome 技术加固的应用
# deleteprop ro.dalvik.vm.native.bridge

# 调整 API 级别以应对软件完整性认证（Attestation）
# [ "$(resetprop -v ro.product.first_api_level)" -eq 33 ] && resetprop -v -n ro.product.first_api_level 32
# [ "$(resetprop -v ro.product.first_api_level)" -ge 34 ] && resetprop -v -n ro.product.first_api_level 34

### 系统设置 ###

# 修复 non-sdk 接口的限制并禁用开发者选项
for global_setting in hidden_api_policy hidden_api_policy_pre_p_apps hidden_api_policy_p_apps; do # adb_enabled development_settings_enabled tether_dun_required
	settings delete global "${global_setting}" >/dev/null 2>&1
done

# 禁用非物理上的触摸事件
# 例如无障碍权限的滥用
for namespace in global system secure; do
	settings put "${namespace}" "block_untrusted_touches" 2 >/dev/null 2>&1
done

### 文件权限 ###

# 隐藏 SELinux | 使用 Toybox 保护 *stat* 访问时间读取
[ -f /sys/fs/selinux/enforce ] && [ "$(toybox cat /sys/fs/selinux/enforce)" == "0" ] && {
	set_permissions /sys/fs/selinux/enforce 640
	set_permissions /sys/fs/selinux/policy 440
}

# 找到 install-recovery.sh 文件并设置权限
find /vendor/bin /system/bin -name install-recovery.sh | while read -r file; do
	set_permissions "$file" 440
done

# 设置其他文件/目录的权限
set_permissions /proc/cmdline 440
set_permissions /proc/net/unix 440
set_permissions /system/addon.d 750
set_permissions /sdcard/TWRP 750

### VBMeta ###

# 从文件中设置 vbmeta verifiedBootHash（如果存在且不为空）
BOOT_HASH_FILE="/data/adb/boot_hash"
if [ -s "${BOOT_HASH_FILE}" ] && grep -qE '^[a-f0-9]{64}$' "${BOOT_HASH_FILE}"; then
	force_resetprop ro.boot.vbmeta.digest "$(tr -d '[:space:]' | tr '[:upper:]' '[:lower:]' <"${BOOT_HASH_FILE}")"
fi

# VBMeta 属性伪装
missing_resetprop ro.boot.vbmeta.avb_version 1.2
missing_resetprop ro.boot.vbmeta.hash_alg sha256
force_resetprop ro.boot.vbmeta.device_state locked
force_resetprop ro.boot.vbmeta.invalidate_on_error yes

# 探测 vbmeta 分区大小并写入对应属性
# 作用：防止因 vbmeta 信息缺失导致无法开机
# 逻辑：优先找当前槽位(_a/_b)
# 否则使用 vbmeta 通用路径作为 fallback
slot_suffix=$(getprop ro.boot.slot_suffix 2>/dev/null)
VBMETA_SIZE=""
for candidate in \
	"/dev/block/by-name/vbmeta${slot_suffix}" \
	"/dev/block/by-name/vbmeta" \
	"/dev/block/by-name/vbmeta_a" \
	"/dev/block/by-name/vbmeta_b"; do
	if [ -b "${candidate}" ]; then
		VBMETA_SIZE=$(blockdev --getsize64 "${candidate}" 2>/dev/null)
		[ -n "${VBMETA_SIZE}" ] && [ "${VBMETA_SIZE}" -gt 0 ] 2>/dev/null && break
		VBMETA_SIZE=""
	fi
done
force_resetprop "ro.boot.vbmeta.size" "${VBMETA_SIZE:-4096}"
#!/system/bin/sh

MODPATH=${0%/*}

source "${MODPATH}/variable.sh" || exit 1
source "${MODPATH}/function.sh" || exit 1

# 查找 install-recovery.sh 文件并将权限恢复为默认值
find /vendor/bin /system/bin -name install-recovery.sh -exec chmod 0755 {} \;

# 恢复其他文件和目录的权限
chmod 644 /proc/cmdline
chmod 644 /proc/net/unix
chmod 755 /system/addon.d
chmod 755 /sdcard/TWRP

# 撤销 service.sh 脚本对设置数据库所做的更改
for namespace in global system secure; do
  settings delete "${namespace}" "block_untrusted_touches" >/dev/null 2>&1
done

# 恢复 SELinux 节点权限
[ -f /sys/fs/selinux/enforce ] && chmod 644 /sys/fs/selinux/enforce
[ -f /sys/fs/selinux/policy ] && chmod 644 /sys/fs/selinux/policy

# 删除数据目录
[ -d "${BASE_DIR}" ] && rm -rf "${BASE_DIR}"
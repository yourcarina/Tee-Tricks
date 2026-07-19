#!/system/bin/sh

source "${MODPATH}/variable.sh" || exit 1
source "${MODPATH}/function.sh" || exit 1

[ -d "${TMP_DIR}" ] || mkdir -p "${TMP_DIR}"
[ -d "${TRICKY_STORE_DIR}" ] || mkdir -p "${TRICKY_STORE_DIR}"
[ -d "${CONFIG_DIR}" ] || mkdir -p "${CONFIG_DIR}"

log "开始基础环境检测："

check_ksu || exit 1
check_platform || exit 1
check_zygisksu || exit 1

set_perm_recursive "${MODPATH}" 0 0 0755 0644
[ -f "${RESETPROP_RS}" ] && chmod 755 "${RESETPROP_RS}"

# 先行启动服务
[ -f "${MODPATH}/service.sh" ] && sh "${MODPATH}/service.sh" 2>&1

log "✓ 安装完毕！进行 OTA 升级或 Dirty Flash 时请先卸载模块！"

exit 0
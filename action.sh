#!/system/bin/sh

MODPATH=${0%/*}

source "${MODPATH}/variable.sh" || exit 1
source "${MODPATH}/function.sh" || exit 1

# 对于每个目录，如果不存在则创建
[ -d "${TMP_DIR}" ] || mkdir -p "${TMP_DIR}"
[ -d "${TRICKY_STORE_DIR}" ] || mkdir -p "${TRICKY_STORE_DIR}"
[ -d "${CONFIG_DIR}" ] || mkdir -p "${CONFIG_DIR}"

# 检查并创建用户白名单文件
[ ! -f "${CONFIG_USER_APP_WHITELIST}" ] && touch "${CONFIG_USER_APP_WHITELIST}"
# 检查并创建系统黑名单文件
[ ! -f "${CONFIG_SYSTEM_APP_BLACKLIST}" ] && touch "${CONFIG_SYSTEM_APP_BLACKLIST}"


# 退出时自动清理所有临时文件
trap 'rm -f "${TMP_MD5}" "${TMP_KEYBOX}" "${TMP_TARGET}" 2>/dev/null' EXIT

# 调用菜单逻辑展示菜单
while true; do
	menu_loop "Tee Tricks 管理菜单" "${MENU_ITEMS}"
	case $? in
		1)
			update_keybox
		;;
		2)
			generate_target_list
		;;
		3)
			show_status
		;;
		4)
			printf "当前 cron 表达式: $(sed -n '1s/sh.*//p' "${MODPATH}/cron/root")\n"
		;;
		5)
			exit 0
		;;
	esac
	sleep 4
done
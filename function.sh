#!/system/bin/sh

#####################
### hexpatch 相关函数 ###
#####################

# 规范化布尔值并返回 0、1 或字符串
# 用法：boolval "value"
function boolval() {
	case "$(printf "%s" "${1:-}" | tr '[:upper:]' '[:lower:]')" in
	1 | true | on | enabled) return 0 ;;    # 逻辑真
	0 | false | off | disabled) return 1 ;; # 逻辑假
	*) return 1 ;;                          # 例外：返回字符串
	esac
}

# 修改过的仅识别布尔值的 boolval 函数
function is_bool() {
	case "$(printf "%s" "${1:-}" | tr '[:upper:]' '[:lower:]')" in
	1 | true | on | enabled | 0 | false | off | disabled) return 0 ;; # 布尔值：true
	*) return 1 ;;                                                    # 非布尔值：false
	esac
}

# 显式判断 resetprop-rs 二进制文件状态
# if ! [ -x "${RESETPROP_RS}" ]; then
#   exit 1
# fi

# 处理文件权限
function set_permissions() {
	[ -e "$1" ] && chmod "$2" "$1" &>/dev/null
}

# resetprop-rs 命令路由
function _rp_get() {
	if [ -n "${RESETPROP_RS}" ]; then
		"${RESETPROP_RS}" "$1" 2>/dev/null
	fi
}

function _rp_set() {
	if [ -n "${RESETPROP_RS}" ]; then
		"${RESETPROP_RS}" "$1" "$2"
	fi
}

function _rp_delete() {
	if [ -n "${RESETPROP_RS}" ]; then
		"${RESETPROP_RS}" -d "$1"
	fi
}

# 如果属性存在就重设该属性
function exist_resetprop() {
	_rp_get "$1" | grep -q '.' && _rp_set "$1" ""
}

# 如果属性存在且其值与期望值不符则重设该属性
function check_resetprop() {
	VALUE="$(_rp_get "$1")"
	[ ! -z "${VALUE}" ] && [ "${VALUE}" != "$2" ] && _rp_set "$1" "$2"
}

# 如果属性值与预期值不符则重设该属性（缺失则自动创建）
function force_resetprop() {
	VALUE="$(_rp_get "$1")"
	[ "${VALUE}" != "$2" ] && _rp_set "$1" "$2"
}

# 仅当属性缺失或为空时才重设属性
function missing_resetprop() {
	VALUE="$(_rp_get "$1")"
	[ -z "${VALUE}" ] && _rp_set "$1" "$2"
}

# 如果属性存在且符合某个模式则重设该属性
function maybe_resetprop() {
	VALUE="$(_rp_get "$1")"
	[ ! -z "${VALUE}" ] && echo "${VALUE}" | grep -q "$2" && _rp_set "$1" "$3"
}

# 替换属性值中的子字符串
function replace_value_resetprop() {
	VALUE="$(_rp_get "$1")"
	[ -z "${VALUE}" ] && return
	VALUE_NEW="$(echo -n "${VALUE}" | sed "s|${2}|${3}|g")"
	[ "${VALUE}" == "${VALUE_NEW}" ] || _rp_set "$1" "${VALUE_NEW}"
}

# 此功能旨在删除或混淆 Android 系统属性中的特定字符串
# 通过将它们替换为与原始字符串长度相匹配的随机十六进制值
# 仅使用 resetprop-rs 的隐蔽删除功能
function hexpatch_deleteprop() {
	[ -z "${RESETPROP_RS}" ] && return 1

	# 遍历所有传入的搜索关键词
	for search_string in "$@"; do
		# 获取所有属性名并筛选出包含关键词的属性
		getprop | cut -d'[' -f2 | cut -d']' -f1 | grep "${search_string}" | while read prop_name; do
			
			# 调用 rs 工具进行底层二进制替换
			# --hexpatch-delete 会自动用随机 Hex 值替换原字符串
			"${RESETPROP_RS}" --hexpatch-delete "${prop_name}" 2>/dev/null
			
			# 结果反馈
			if [ $? -eq 0 ]; then
				log "？已隐蔽删除：${prop_name}"
			fi
		done
	done
}

#################
### 通用工具函数 ###
#################

# 日志函数
function log() {
	echo "[$(date "+%Y年%m月%d日 %H:%M:%S")] $1" | tee -a "${LOG_FILE}"
}

# 检查 KernelSU 实现
function check_ksu() {
	if [ "${KSU}" != "true" ] || { [ "${KSU}" = "true" ] && [ "${KSU_KERNEL_VER_CODE}" -lt 10940 ]; }; then
		log "× KernelSU 版本过低或正在以 Recovery 模式安装！"
		exit 1
	fi
	log "✓ 基础环境校验完毕！"
}

# 检查 zygisk 实现
function check_zygisksu() {
	# 检查 Zygisksu
	if [ -f /data/adb/modules/zygisksu/module.prop ]; then
		USES_ZYGISKSU=1
		ZYGISKSU_VERSION=$(grep versionCode /data/adb/modules/zygisksu/module.prop | sed 's/versionCode=//g')
		log "- Zygisksu 版本：${ZYGISKSU_VERSION}"
	fi
	
	# 检查 ReZygisk
	if [ -f /data/adb/modules/rezygisk/module.prop ]; then
		USES_REZYGISK=1
		REZYGISK_VERSION=$(grep versionCode /data/adb/modules/rezygisk/module.prop | sed 's/versionCode=//g')
		log "- ReZygisk 版本：${REZYGISK_VERSION}"
	fi

	# 检查 Zygisksu 版本
	if [ -n "${USES_ZYGISKSU}" ]; then
		if [ -z "${ZYGISKSU_VERSION}" ] || [ "${ZYGISKSU_VERSION}" -lt 106 ]; then
			log "× Zygisksu 版本过低！"
			exit 1
		fi
	fi
	
	# 检查 ReZygisk 版本
	if [ -n "${USES_REZYGISK}" ]; then
		if [ -z "${REZYGISK_VERSION}" ] || [ "${REZYGISK_VERSION}" -lt 350 ]; then
			log "× ReZygisk 版本过低！"
			exit 1
		fi
	fi
	
	if [[ -z "${USES_ZYGISKSU}" ]] && [[ -z "${USES_REZYGISK}" ]]; then
		log "× 未检测到有效的 Zygisk 实现 (请安装 Zygisksu 或 ReZygisk)！"
		exit 1
	elif [[ -n "${USES_ZYGISKSU}" ]] && [[ -n "${USES_REZYGISK}" ]]; then
		log "× 检测到 Zygisksu 与 ReZygisk 同时存在！"
		exit 1
	fi

}

# 检查设备架构
function check_platform() {
	# 检查架构
	if [ "${ARCH}" != "arm" ] && [ "${ARCH}" != "arm64" ] && [ "${ARCH}" != "x86" ] && [ "${ARCH}" != "x64" ]; then
		log "× 不支持的架构：${ARCH}"
		exit 1
	else
		log "- 设备架构：${ARCH}"
	fi

	if [ "${API}" -lt 29 ]; then
		log "× 仅支持 Android 10+ 设备！"
		exit 1
	fi
}

# 音量键值监测函数
# 返回值 0 为 vol+ 1 为 vol-
function get_volume_key() {
	local vol_tmp="${TMP_DIR}/vol_key"

	# 启动后台监听进程
	getevent -qlc 1 > "${vol_tmp}" 2>/dev/null &
	local ge_pid=$!

	while true; do
		sleep 1 # 监听间隔为一秒
		# 检查后台监听进程是否结束
		if ! kill -0 "${ge_pid}" 2>/dev/null; then
			# 提取键值名称
			local key_code=$(awk '/KEY_/&&/DOWN/{print $3}' "${vol_tmp}" 2>/dev/null)
			
			# 清理后台进程
			wait "${ge_pid}" 2>/dev/null

			case "${key_code}" in
				KEY_VOLUMEUP)   
					rm -f "${vol_tmp}"
					sleep 0.2 # 防止机械抖动带来的底层误报
					return 0
					;;
				KEY_VOLUMEDOWN) 
					rm -f "${vol_tmp}"
					sleep 0.2 # 防止机械抖动带来的底层误报
					return 1
					;;
			esac
			# 如果按下的不是音量键，清空临时文件并重启监听进程，继续等待
			: > "${vol_tmp}"
			getevent -qlc 1 > "${vol_tmp}" 2>/dev/null &
			ge_pid=$!
		fi
	done
}

function install_resetprop_rs() {
	local asset="unknown"

	# 架构匹配
	case "${ARCH}" in
		arm64) asset="resetprop-arm64-v8a" ;;
		arm)   asset="resetprop-armeabi-v7a" ;;
		*)     
			log "× 不支持的架构: ${ARCH}"
			return 1 
			;;
	esac

	log "- 正在获取 resetprop-rs (${asset})..."

	# 执行下载与校验
	if curl -sLo "${RESETPROP_RS}" "${REMOTE_RESETPROP_RS_URL}/${asset}" 2>/dev/null; then
		# 下载成功分支
		chmod 755 "${RESETPROP_RS}"
		
		# 检查二进制文件是否可运行
		if "${RESETPROP_RS}" -h >/dev/null 2>&1; then
			log "✓ resetprop-rs 安装成功！"
			return 0
		else
			# 校验失败
			log "× resetprop-rs 校验失败！"
			rm -f "${RESETPROP_RS}"
			return 1
		fi
	else
		# 下载失败分支
		log "× resetprop-rs 下载失败！"
		# 清理可能存在的损坏文件
		rm -f "${RESETPROP_RS}"
		return 1
	fi
}

###################
#### 菜单操作函数 ####
###################

# 菜单配套循环
function menu_loop() {
	local menu_title="$1"
	local menu_config="$2"
	
	# 解析标题和选项 (POSIX 标准截取)
	local menu_options="${menu_config#}"
	
	local current_index=1
	
	local IFS="|"
	
	# 计算选项总数
	local total_count=0
	for opt in ${menu_options}; do
		total_count=$((total_count + 1))
	done

	while true; do
		clear # 清屏指令
		printf "     %s\n\n" "${menu_title}"
		local i=1
		for opt in ${menu_options}; do
			if [ "$i" -eq "${current_index}" ]; then
				# 选中项高亮显示
				printf "- >>> %s\n" "${opt}"
			else
				printf "-     %s\n" "${opt}"
			fi
			i=$((i + 1))
		done
		printf "\nVol - : [选择] | Vol + : [确认]\n"
		 # 捕获物理按键交互
		get_volume_key
		local key_code=$?
		
		case "${key_code}" in
			0)
				# Vol+ 确认
				return "${current_index}"
				;;
			1)
				# Vol- 切换
				current_index=$((current_index + 1))
				[ "${current_index}" -gt "${total_count}" ] && current_index=1
				;;
		esac
		
	done
	
}

# 菜单调用实现
# menu_loop "菜单标题" "${MENU_ITEMS}"

##################
#### action 函数####
##################

# MD5计算函数
function calc_md5() {
	[ -f "$1" ] && md5sum "$1" | cut -d' ' -f1 || echo ""
}

# 网络连通性检查
function check_network() {
	ping -c 1 -W 2 dcdn.xiaocaiye.cn >/dev/null 2>&1
	if [ "$?" -ne 0 ]; then
		log "× 无法连接服务器"
		return 1
	fi
	return 0
}

# 远程MD5获取函数
function fetch_remote_md5() {
	# 下载远程MD5文件
	curl -sf "${REMOTE_MD5_URL}" -o "${TMP_MD5}" 2>/dev/null
	if [ "$?" -ne 0 ] || [ ! -s "${TMP_MD5}" ]; then
		log "× 远程MD5校验文件获取失败"
		rm -f "${TMP_MD5}" 2>/dev/null
		return 1
	fi

	# 清洗MD5值
	local remote_md5=$(cat "${TMP_MD5}" | tr -cd 'a-fA-F0-9')
	if [ "${#remote_md5}" -ne 32 ]; then
		log "× 远程MD5值格式非法"
		rm -f "${TMP_MD5}" 2>/dev/null
		return 1
	fi

	# 把清洗后的有效MD5写回临时文件
	echo "${remote_md5}" > "${TMP_MD5}"
	return 0
}

# Keybox自动更新核心逻辑
function update_keybox() {
	log "- 开始检查 keybox 更新"
	local local_md5="dummy"
	local remote_md5="dummy"

	# 读取本地已存的MD5值
	[ -f "${LOCAL_MD5_FILE}" ] && local_md5=$(cat "${LOCAL_MD5_FILE}")
	# 获取远程最新MD5值
	fetch_remote_md5 || return 1
	remote_md5=$(cat "${TMP_MD5}")

	# 对比MD5，已经是最新则跳过更新
	if [ "${local_md5}" = "${remote_md5}" ]; then
		log "✓ keybox 已经是最新版本"
		return 0
	fi
	log "- 开始更新 keybox"

	# 下载新的Keybox到临时文件
	curl -sf "${REMOTE_KEYBOX_URL}" -o "${TMP_KEYBOX}" 2>/dev/null
	if [ "$?" -ne 0 ] || [ ! -s "${TMP_KEYBOX}" ]; then
		log "× keybox 文件下载失败"
		rm -f "${TMP_KEYBOX}" 2>/dev/null
		return 1
	fi

	# 校验下载文件的MD5
	local download_md5=$(calc_md5 "${TMP_KEYBOX}")
	if [ "${download_md5}" != "${remote_md5}" ]; then
		log "× keybox 文件校验失败"
		rm -f "${TMP_KEYBOX}" 2>/dev/null
		return 1
	fi

	# 备份原有Keybox并替换新文件
	[ -f "${TARGET_KEYBOX}" ] && mv -f "${TARGET_KEYBOX}" "${KEYBOX_BAK}"
	mv -f "${TMP_KEYBOX}" "${TARGET_KEYBOX}"
	# 更新本地MD5记录
	mv -f "${TMP_MD5}" "${LOCAL_MD5_FILE}"

	log "✓ keybox 更新成功且已备份旧版本至 ${KEYBOX_BAK}"
	return 0
}

# Target.txt自动生成核心逻辑
function generate_target_list() {
	log "- 开始生成target.txt配置文件"

	# 确保名单文件存在，避免后续命令报错
	touch "${CONFIG_USER_APP_WHITELIST}"
	touch "${CONFIG_SYSTEM_APP_BLACKLIST}"

	# 写入默认必须的基础包名
	{
		echo "android"
		echo "com.google.android.gms"
		echo "com.google.android.gsf"
		echo "com.android.vending"
		echo "com.coloros.sceneservice"
	} > "${TMP_TARGET}"

	# 添加所有用户安装的第三方应用
	pm list packages -3 | sed 's/package://g' >> "${TMP_TARGET}"

	# 用用户白名单过滤不需要的包
	if [ -s "${CONFIG_USER_APP_WHITELIST}" ]; then
		grep -Fvxf "${CONFIG_USER_APP_WHITELIST}" "${TMP_TARGET}" > "${TARGET_LIST}"
	else
		mv -f "${TMP_TARGET}" "${TARGET_LIST}"
	fi

	# 添加额外需要处理的系统应用
	cat "${CONFIG_SYSTEM_APP_BLACKLIST}" >> "${TARGET_LIST}"
	# 排序去重
	sort -u "${TARGET_LIST}" -o "${TARGET_LIST}"

	# 清理临时文件
	[ -f "${TMP_TARGET}" ] && rm -f "${TMP_TARGET}" 2>/dev/null
	log "✓ target.txt 生成完成"
	return 0
}

# 状态展示逻辑
function show_status() {
	# 展示当前白名单配置
	printf "\n当前取消隐藏 BL 状态的用户应用列表（${CONFIG_USER_APP_WHITELIST}）：\n"
	if [ -s "${CONFIG_USER_APP_WHITELIST}" ]; then	
		cat "${CONFIG_USER_APP_WHITELIST}"
		echo
	fi

	# 展示当前黑名单配置
	printf "\n当前需要隐藏 BL 状态的系统应用列表（${CONFIG_SYSTEM_APP_BLACKLIST}）：\n"
	if [ -s "${CONFIG_SYSTEM_APP_BLACKLIST}" ]; then
		cat "${CONFIG_SYSTEM_APP_BLACKLIST}"
		echo
	fi
	
	printf "\n当前 target.txt 列表（${TARGET_LIST}）：\n"
	if [ -s "${TARGET_LIST}" ]; then
		cat "${TARGET_LIST}"
		# head -n 256 "$TARGET_LIST"
		echo
	fi
}
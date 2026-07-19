#!/system/bin/sh

BASE_DIR="/data/adb/teetricks"

TRICKY_STORE_DIR="/data/adb/tricky_store"

TMP_DIR="${BASE_DIR}/tmp"
CONFIG_DIR="${BASE_DIR}/config"

# 名单配置
CONFIG_USER_APP_WHITELIST="${CONFIG_DIR}/user_app_whitelist.txt"
CONFIG_SYSTEM_APP_BLACKLIST="${CONFIG_DIR}/system_app_blacklist.txt"
TARGET_LIST="${TRICKY_STORE_DIR}/target.txt"

# 日志文件
LOG_FILE="${TMP_DIR}/teetricks.log"

# 远程资源地址
REMOTE_KEYBOX_URL="https://dcdn.xiaocaiye.cn/keybox/keybox.xml"
REMOTE_MD5_URL="https://dcdn.xiaocaiye.cn/keybox/keybox_md5.txt"
REMOTE_RESETPROP_RS_URL="https://github.com/Enginex0/resetprop-rs/releases/latest/download"

# 本地Keybox相关路径
LOCAL_MD5_FILE="${CONFIG_DIR}/keybox_md5.txt"
TARGET_KEYBOX="${TRICKY_STORE_DIR}/keybox.xml"
KEYBOX_BAK="${TARGET_KEYBOX}.bak"

# 临时文件
TMP_MD5="${TMP_DIR}/md5.tmp.$$.txt"
TMP_KEYBOX="${TMP_DIR}/keybox.tmp.$$.xml"
TMP_TARGET="${TMP_DIR}/target.tmp.$$.txt"

# 可执行文件
RESETPROP_RS="${MODPATH}/resetprop-rs"

# action.sh 菜单字符串
readonly MENU_ITEMS="1. 更新 keybox.xml|2. 更新 target.txt|3. 查看当前 BL 锁隐藏状态|4. 查看当前 cron 表达式|5. 退出菜单"

# zygisk 实现相关目录
ZYGISKSU_MARK_FILE="${CONFIG_DIR}/ZYGISKSU_INIT_MARK_OK"
DEP_ZYGISKSU_DAEMON="/data/adb/modules/zygisksu/bin/zygiskd"
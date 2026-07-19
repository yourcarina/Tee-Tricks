#!/system/bin/sh

MODPATH=${0%/*}

source "${MODPATH}/variable.sh" || exit 1
source "${MODPATH}/function.sh" || exit 1

# 更新目标文件
generate_target_list || exit 1
# 更新 keybox
update_keybox || exit 1
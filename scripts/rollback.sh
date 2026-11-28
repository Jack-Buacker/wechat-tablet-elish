#!/system/bin/sh
# 回滚 device_faker 微信伪装
BAK="$1"
if [ -z "$BAK" ]; then
    BAK=$(ls -t /data/adb/device_faker/config/config.toml.bak_* 2>/dev/null | head -1)
fi
if [ -z "$BAK" ] || [ ! -f "$BAK" ]; then
    echo "未找到备份文件，请手动指定：sh rollback.sh /path/to/config.toml.bak_YYYYMMDD"
    exit 1
fi

echo "使用备份: $BAK"
cp "$BAK" /data/adb/device_faker/config/config.toml && echo "配置已还原"

touch /data/adb/modules/device_faker/disable && echo "device_faker 已停用"

if [ -d /data/adb/modules/wechatpad_scope ]; then
    rm -f /data/adb/modules/wechatpad_scope/disable && echo "wechatpad_scope 已恢复启用"
fi

echo "回滚完成，需重启生效：reboot"

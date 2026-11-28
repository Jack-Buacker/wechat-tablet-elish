#!/system/bin/sh
# 验证微信平板伪装是否生效
echo "=== 全局属性（应保持原值，说明伪装只在微信进程内生效） ==="
echo "ro.product.device        = $(getprop ro.product.device)"
echo "ro.product.model         = $(getprop ro.product.model)"
echo "ro.build.characteristics = $(getprop ro.build.characteristics)"

echo
echo "=== device_faker 模块状态 ==="
if [ -f /data/adb/modules/device_faker/disable ]; then
    echo "device_faker : 已停用 (disable 标记存在)"
else
    echo "device_faker : 已启用"
fi
if [ -f /data/adb/modules/wechatpad_scope/disable ]; then
    echo "wechatpad_scope : 已停用 (预期)"
else
    echo "wechatpad_scope : 启用中（可能与 device_faker 冲突）"
fi

echo
echo "=== 配置中的微信条目 ==="
grep -A9 'package = "com.tencent.mm"' /data/adb/device_faker/config/config.toml 2>/dev/null || echo "未找到微信条目"

echo
echo "=== zygote 是否加载 device_faker ==="
for pid in $(pidof zygote64) $(pidof zygote); do
    echo "zygote pid=$pid"
    grep -c device_faker /proc/$pid/maps 2>/dev/null | sed 's/^/  maps 命中行数: /'
done

echo
echo "=== 启动微信 ==="
am start -n com.tencent.mm/.ui.LauncherUI >/dev/null 2>&1
echo "请在登录页确认是否出现「平板和手机同时登录」蓝色入口"

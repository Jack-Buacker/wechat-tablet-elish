---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: f72ad95995bd6adfd079dd5aba131416_1de795c0eb3211f1b0c5525400cd780f
    ReservedCode1: q1IMmna0I5YHD9zEwkpGxDaeQAmQxzb+kGU6G/1QUNF+55mjqnhRlCHjw82DZ5+jFXa9X0kHLe489pxp7Nh+ME10Fbye/wb0kcf1zBMvk46eUfFlwzXxq4UEA2NjTaaEdlcRFz+z6MK0kK0q5WJaURhoib5qA3bn6mmW/Zl6T45orAoEE2hYptlR4Zs=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: f72ad95995bd6adfd079dd5aba131416_1de795c0eb3211f1b0c5525400cd780f
    ReservedCode2: q1IMmna0I5YHD9zEwkpGxDaeQAmQxzb+kGU6G/1QUNF+55mjqnhRlCHjw82DZ5+jFXa9X0kHLe489pxp7Nh+ME10Fbye/wb0kcf1zBMvk46eUfFlwzXxq4UEA2NjTaaEdlcRFz+z6MK0kK0q5WJaURhoib5qA3bn6mmW/Zl6T45orAoEE2hYptlR4Zs=
---

# wechat-tablet-elish

在**小米手机**上让微信客户端判定为平板设备，且**只作用于微信进程**，系统与其他应用保持手机形态。

实测环境：`Xiaomi 2211133C` / `Android 14` / `HyperOS V816.0.13.0` / `WeChat 8.0.49 (2600)`

---

## 1. 它解决什么问题

小米手机上做微信平板伪装，常见结果是：

- 系统属性已经改成 `tablet`，微信却依然按手机界面运行
- 登录页不出现「平板和手机同时登录」入口
- 全局伪装模块（`resetprop` / 全局 Zygisk 属性改写）能把系统 UI 也改坏

根因不是属性改得不够多，而是**小米在微信的平板判定里走的是独立分支，检查的是一个很少有人改的字段：`Build.DEVICE`**。

## 2. 判定链（反编译自微信 8.0.49）

入口：`com.tencent.mm.ui.zh.A()` → `com.tencent.mm.ui.zh.B()`

`B()` 按顺序短路判断，任一条成立即为平板：

| # | 分支条件 | 命中要求 | 适用机型 |
|---|---|---|---|
| 1 | `d9.a` 静态布尔 | 内部调试开关 | — |
| 2 | `zh.f` 缓存 | 上次计算结果 | — |
| 3 | `Q()` | 折叠屏 / 特殊机型，命中则**直接返回 false** | — |
| 4 | `i84.b.c()` && `R()` | `ro.build.characteristics == tablet` 或 `hasSystemFeature("com.huawei.software.features.pad")` | 华为 |
| 5 | `i84.d.g()` && `W()` | `Build.BRAND` 小写含 `xiaomi` **且** `Build.DEVICE ∈ {enuma, elish, nabu}` | **小米** |
| 6 | `zk.z.h()` && `e0()` | `ro.vivo.device.type == tablet` | vivo |
| 7 | `Z()` | `hasSystemFeature("oplus.hardware.type.tablet")` | OPPO |
| 8 | 型号白名单 | `Lenovo TB-9707F` / `eebbk X2` / `A2` | 联想 / 步步高 |
| 9 | 兜底 | 最短边 dp = `短边px × 160 ÷ 初始密度` ≥ 600 | 全部 |

本机数据：`1080 × 160 ÷ 440 = 392 dp < 600`，兜底必然失败。

因此小米上只有第 5 条可用，而它要求 **DEVICE 命中平板代号白名单**。

> 关键结论：在小米上，只改 `ro.build.characteristics=tablet` 和 `ro.product.model` **永远不会生效**——前者只有华为分支读，后者只有白名单分支读。缺的是 `Build.DEVICE`。

另注：`zh.e()` 反射 `WindowManagerGlobal.getWindowManagerService().getInitialDisplayDensity(0)` 取的是**出厂初始密度**，`wm density` 覆盖读不到，所以改密度骗过 dp 判定这条路也是堵死的。

## 3. 为什么不用其它方案

| 方案 | 结果 |
|---|---|
| `resetprop ro.build.characteristics tablet` | 重启还原；且不命中小米分支 |
| 全局 Zygisk 属性改写（`wechatpadmode` 等） | 只改 characteristics + model，缺 device；且污染系统 UI |
| `wechatpad_scope` 类自编译模块（只改 model/characteristics） | 同上，缺 device，判定失败 |
| `WeChatTablet (top.hookvip.wxtablet) 1.0.4` | DexKit 适配表无 8.0.49(2600) 配置，`handleLoadPackage` 初始化即抛 `No result found for query`，Hook 未落地 |
| **device_faker 按应用伪造 `Build.DEVICE`** | **本仓库方案，实测通过** |

## 4. 前置条件

- 已 root（KernelSU 或 Magisk），已装 **Zygisk Next**
- 已装 [device_faker](https://github.com/Seyud/device_faker) `v1.5.0`（Zygisk 模块，支持按应用伪造 Build 字段与属性）
- 建议同时装 LSPosed（仅用于可选的其它模块，本方案不依赖 LSPosed）

## 5. 部署步骤

### 5.1 备份原配置

```bash
cp /data/adb/device_faker/config/config.toml \
   /data/adb/device_faker/config/config.toml.bak_$(date +%Y%m%d)
```

### 5.2 清掉模板里对微信的引用

device_faker 自带的 `redmi_k_pad` 模板 `packages` 里含 `com.tencent.mm`，其 `brand = "REDMI"`（小写后不含 `xiaomi`），会让第 5 条的 `i84.d.g()` 短路，`W()` 直接返回 false。必须解除该引用：

```toml
[templates.redmi_k_pad]
...
packages = [ ]
```

### 5.3 追加微信专属规则

在 `config.toml` **末尾**追加（`[[apps]]` 必须位于所有 `[templates.*]` 段之后）：

```toml
[[apps]]
package = "com.tencent.mm"
manufacturer = "Xiaomi"
brand = "Xiaomi"          # 满足 i84.d.g()：BRAND 小写含 xiaomi
model = "2211133C Pad"    # 仅影响展示，保留原机型可读性
device = "elish"          # 满足 zh.W()：DEVICE ∈ {enuma, elish, nabu}
product = "elish"
name = "elish"
characteristics = "tablet"
force_denylist_unmount = true
```

字段完整示例见 [`config/device_faker.wechat.toml`](config/device_faker.wechat.toml)。

`device` 三个可选值：`enuma`（小米平板5）、`elish`（小米平板5 Pro）、`nabu`（小米平板5 Pro 5G），任选其一。

### 5.4 停用会冲突的旧模块

```bash
# 避免多个模块同时改写 model/characteristics 造成互相覆盖
touch /data/adb/modules/wechatpad_scope/disable
rm -f /data/adb/modules/device_faker/disable
```

### 5.5 重启

Zygisk 模块只在 zygote 启动时注入，必须重启：

```bash
reboot
```

## 6. 验证

```bash
bash scripts/verify.sh
```

判定标准：

1. **全局属性未变**（只影响微信进程，这是本方案的核心优点）
   ```bash
   getprop ro.product.device      # 期望原值，如 fuxi
   getprop ro.product.model       # 期望原值，如 2211133C
   getprop ro.build.characteristics
   ```
2. **微信登录页出现「平板和手机同时登录」蓝色入口** —— 这是平板判定成立的直接外部证据

## 7. 回滚

```bash
bash scripts/rollback.sh /data/adb/device_faker/config/config.toml.bak_YYYYMMDD
```

## 8. 已知限制

- **「没有资格使用内测权限」提示属服务端灰度**：该提示由微信云端按账号下发，本地机型伪装无法改变。平板判定成立 ≠ 拥有内测资格。
- 微信升级后判定链可能变化。升级后若蓝字消失，先复核 `zh.W()` 的设备代号白名单是否被修改，再复核 `zh.B()` 的分支顺序。
- 仅验证于小米 + HyperOS。其它品牌请对照第 2 节表格走各自分支（华为/OPPO/vivo 已给出判定依据）。
- 伪装后机型信息与真机不一致，可能触发风控，自行评估风险。

## 9. 免责声明

本项目仅用于个人设备上的客户端行为研究与兼容性测试。请勿用于违反服务条款、绕过风控或任何商业用途。使用风险自负。

## License

MIT
*（内容由AI生成，仅供参考）*

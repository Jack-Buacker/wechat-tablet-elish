---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: f72ad95995bd6adfd079dd5aba131416_202c9630eb3211f1b0c5525400cd780f
    ReservedCode1: 09ckaQhcufm7SrMUDY9PQLVDVALJHqWjAlRH+dEn1fdtcvX3ALv3Ct7Jb/ofhzsgNfDgdgUhQc0KkyPLkBjEDEvudu7w7w5WOh4c7DF2n1Kk07hi8t2Q1uk4Zy2pePty+RD6pEBXzxpsMZ8swVbaqsEzZ4DbUNswqD6GJ2shFIFRKX5VK7cE13JX2WI=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: f72ad95995bd6adfd079dd5aba131416_202c9630eb3211f1b0c5525400cd780f
    ReservedCode2: 09ckaQhcufm7SrMUDY9PQLVDVALJHqWjAlRH+dEn1fdtcvX3ALv3Ct7Jb/ofhzsgNfDgdgUhQc0KkyPLkBjEDEvudu7w7w5WOh4c7DF2n1Kk07hi8t2Q1uk4Zy2pePty+RD6pEBXzxpsMZ8swVbaqsEzZ4DbUNswqD6GJ2shFIFRKX5VK7cE13JX2WI=
---

# 判定链原始依据

本文记录结论所依据的反编译细节，便于微信升级后快速复核。

## 目标类

```
classes10.dex  Lcom/tencent/mm/ui/zh;
```

## A()Z

```smali
---- A()Z
new-instance v0, Lcom/tencent/mm/ui/zh$$b;
invoke-direct v0, Lcom/tencent/mm/ui/zh$$b;-><init>()V
new-instance v1, Lvh4/u;
invoke-direct v1, v0, Lvh4/u;-><init>(Lvh4/t;)V
invoke-static v1, Lcom/tencent/mm/ui/zh;->B(Lvh4/u;)Z
move-result v0
return     v0
```

A() 每次新建回调再调 B()，自身无缓存，是理想的 Hook 点（若走 Hook 路线）。

## B(Lvh4/u;)Z 分支骨架

```smali
sget-boolean v0, Lcom/tencent/mm/sdk/platformtools/d9;->a Z
if-eqz v0, +003h
return v1                                   # 1) 调试开关
sget-object v0, Lcom/tencent/mm/ui/zh;->f Ljava/lang/Boolean;
if-eqz v0, +007h
... return booleanValue()                   # 2) 缓存
invoke-static Lcom/tencent/mm/ui/zh;->Q()Z
if-eqz v0, +007h
... return v2                               # 3) 折叠屏/特殊机型 -> false
invoke-static Li84/b;->c()Z
if-eqz v0, +00dh
invoke-static Lcom/tencent/mm/ui/zh;->R()Z
... return v1                               # 4) 华为
invoke-static Li84/d;->g()Z
if-eqz v0, +00dh
invoke-static Lcom/tencent/mm/ui/zh;->W()Z
... return v1                               # 5) 小米
invoke-static Lzk/z;->h()Z
if-eqz v0, +00dh
invoke-static Lcom/tencent/mm/ui/zh;->e0()Z
... return v1                               # 6) vivo
...
const/16   v0, 600
if-lt      v5, v0, +007h
... return v1                               # 9) 兜底：最短边 dp >= 600
sget-object v5, Ljava/lang/Boolean;->FALSE Ljava/lang/Boolean;
sput-object v5, Lcom/tencent/mm/ui/zh;->f Ljava/lang/Boolean;
return v2
```

## W()Z —— 小米分支的核心

```smali
---- W()Z
invoke-static Li84/d;->g()Z
move-result v0
if-eqz v0, +01eh
sget-object v0, Landroid/os/Build;->DEVICE Ljava/lang/String;
const-string v1, "enuma"
invoke-virtual v0, v1, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
move-result v1
if-nez v1, +012h
const-string v1, "elish"
invoke-virtual v0, v1, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
move-result v1
if-nez v1, +00ah
const-string v1, "nabu"
invoke-virtual v0, v1, Ljava/lang/String;->equals(Ljava/lang/Object;)Z
move-result v0
if-eqz v0, +004h
const/4    v0, 1
return     v0
const/4    v0, 0
return     v0
```

即 `Build.BRAND 含 xiaomi && Build.DEVICE ∈ {enuma, elish, nabu}`。

## i84/d;g()Z —— 品牌判定

```smali
---- g()Z
sget-object v0, Landroid/os/Build;->BRAND Ljava/lang/String;
invoke-static v0, Lcom/tencent/mm/sdk/platformtools/a8;->F0(...)Z
...
const-string/jumbo v1, xiaomi
invoke-virtual v0, v1, Ljava/lang/String;->contains(...)Z
```

小写化后 `contains("xiaomi")`，所以 `Xiaomi` / `xiaomi` 均可，`REDMI` 不可。

## R()Z —— 华为分支

反射调用 `com.huawei.android.os.SystemPropertiesEx.get("ro.build.characteristics", "")` 与 `"tablet"` 比较；或 `hasSystemFeature("com.huawei.software.features.pad")`。

## e0()Z / Z()Z

- vivo：`SystemProperties.get("ro.vivo.device.type")` 与 `tablet` 比较
- OPPO：`hasSystemFeature("oplus.hardware.type.tablet")`

## 密度路径为何不可行

`zh.e()` 反射：

```
WindowManagerGlobal.getWindowManagerService().getInitialDisplayDensity(0)
```

取的是**出厂初始密度**，运行时 `wm density` 覆盖不影响它。故 dp 兜底无法通过改密度绕过。

## 复现反编译的方法

本仓库结论由 androguard 直接解析微信 `classes*.dex` 得出，脚本见 `scripts/dump_dex_methods.py`。
*（内容由AI生成，仅供参考）*

# 小米平板 6S Pro：Windows 只读检测准备

本目录已备好官方 `platform-tools`（fastboot 37.0.3）和只读检测脚本。
检测**只读取**设备信息，不刷写、不擦除、不启动镜像、不切换槽位。

## 一、让平板进入 Fastboot

1. 平板关机。
2. 用原装数据线连接 Windows 电脑，尽量插在电脑后置 USB 口（台式机）。
3. 同时按住 **电源键 + 音量减键**，出现 Fastboot 画面后松开。
   - 如果平板已开启 USB 调试，也可以先连接电脑，执行：
     `tools\platform-tools\adb.exe reboot bootloader`

## 二、执行检测

在文件资源管理器里右键 `READONLY-CHECK.ps1` → “使用 PowerShell 运行”；
如果提示执行策略限制，在 PowerShell 里执行：

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Users\Administrator\WorkBuddy\2026-12-07-22-04-36\READONLY-CHECK.ps1"
```

脚本会把 `fastboot devices` 和 7 项 `getvar` 的完整输出同时显示在屏幕上，并保存到：

```text
C:\Users\Administrator\WorkBuddy\2026-12-07-22-04-36\fastboot-check-output.txt
```

把这个文件的内容发回助手即可。

## 三、通过标准（用于核对）

| 项目 | 期望值 | 说明 |
| --- | --- | --- |
| `unlocked` | `yes` | Bootloader 必须已解锁 |
| `current-slot` | `a` | 当前活动槽位为 a |
| `cpuid` | 16 位十六进制，非全 0 | 用于云端构建的 `UNIXNU_UNIQUE_CHIP_ID` |
| `partition-size:linux` | 约 `124748038144` 字节 | 实测值将作为 `linux_capacity_bytes` |
| `partition-size:boot_b` | `201326592` 字节 | 用于校验 `boot_b_max_bytes` |
| `product` | 与 `sheng` 对应 | 确认不是其他机型 |
| `max-download-size` | 正常非零 | 镜像分卷大小参考 |

如某项显示 `FAILED (remote: 'unknown variable')`，把原文照发即可，不代表设备异常。

## 四、红线（检测阶段同样适用）

不要执行以下任何命令：

```text
fastboot flash userdata
fastboot erase userdata
fastboot flash boot_a
fastboot flash boot_b
fastboot set_active b
flash_all_lock
```

也不要刷入其他型号或其他人的镜像。持久双系统、开机菜单属于第二阶段，需第一阶段全部验证后再单独确认。

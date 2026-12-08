# SESSION-HANDOFF

# 会话交接摘要：小米平板 6S Pro 双系统

> 用途：从云端会话切换到 WorkBuddy 本地模式时，把本文件贴进新会话或作为附件上传，让本地模式的助手接着推进。

## 1. 用户目标与设备

- 设备：小米平板 6S Pro，12 GiB + 512 GiB，代号 `sheng`，SM8550。
- 目标：HyperOS/Android + macOS 27.3 双系统；Android 保持可用，macOS 用现有约 116.18 GiB 的 `linux` 分区；先低风险验证，持久双系统/开机菜单放第二阶段。
- 已确认：Bootloader 已解锁；用户有一台 Windows 电脑；用户希望默认安卓、能切换。
- 用户尚未提供：`fastboot getvar` 的真实输出、GitHub 账号/仓库信息。

## 2. 当前结论

- 512G 设备不能分成 Android 256G + macOS 256G，厂商容量是十进制，且系统/固件分区要占空间。
- 当前最稳方案：Android 分区不动；macOS 写入 `linux` 分区；Data 默认 90 GiB；先用 `fastboot boot` 内存启动，不写 `boot_a`/`boot_b`。
- 8 Pro 项目的图形启动菜单真实存在，但属于 `piano`/SM8750 项目，当前 sheng 套件没有；不能跨设备复制。开机菜单属于第二阶段。
- 当前套件尚未在 macOS runner 真正构建，也未上机启动，属于实验性方案。

## 3. 使用的仓库

用户提供过：

- `zus12873/unixnu-huanmeng`：核心依据，提取 `manifest/repos-sync.json` 锁定提交。
- `UniXNU/UniXNU-sheng`：官方上游，未直接使用（落后个人 fork）。
- `lenzhang/UniXNU-xiaomipad8pro`：8 Pro 项目，不用于本设备，只参考启动菜单思路。

套件实际使用 17 个仓库：

- 4 个顶层：`zus12873/UniXNU`、`UniXNU-sheng`、`uefi-sheng`、`NativeMetal`。
- 12 个 fork 子模块：Adreno740、AdrenoMetal、AppleKeyStoreState、ArmCpu、DarwinBoot、GopFramebuffer、SoftwareAES、XnuPrelink、Ath12kWifi、ShengHidInput、ShengNovatekTouch、ShengUfs。
- 补丁来源：`Skylarrkuo/sheng-macos-dualboot-public`（linux 分区双系统补丁，已适配）。

## 4. 已生成的交付物

位置：`/workspace/sheng-macos-dualboot-optimized/`，并打包为 `/workspace/sheng-macos-dualboot-optimized.zip`。

关键文件：

- `README.md`：方案总览。
- `docs/WINDOWS-HOST-GUIDE.md`：Windows 主机逐步操作手册。
- `docs/FLASH-CHECKLIST.md`：上机勾选清单。
- `docs/SESSION-HANDOFF.md`：本文件。
- `manifest/pins.json`：17 个仓库锁定提交。
- `patches/*.patch`：4 份补丁。
- `scripts/prepare-sources.sh`、`apply-params.py`、`verify.py`。
- `.github/workflows/sheng-macos-dualboot-optimized.yml`：云构建工作流。

## 5. 下一步顺序

### 第一步：Windows 电脑只读检测

平板进 Fastboot，PowerShell 执行：

```powershell
fastboot devices
fastboot getvar unlocked
fastboot getvar current-slot
fastboot getvar cpuid
fastboot getvar partition-size:linux
fastboot getvar partition-size:boot_b
```

通过标准：

- `unlocked=yes`
- `current-slot=a`
- `cpuid` 为 16 位十六进制，非全 0
- `partition-size:linux` 预期约 `124748038144` 字节
- `partition-size:boot_b` 预期 `201326592` 字节

把这些输出发回助手，确认后再进入构建阶段。

### 第二步：GitHub 云构建

- 用户需注册 GitHub 账号，新建私有仓库，上传套件全部文件。
- 注意 `.github` 是隐藏目录，必须上传。
- Secrets：
  - `UNIXNU_UNIQUE_CHIP_ID` = cpuid，去掉 `0x`，16 位
  - `UNIXNU_LAB_PASSWORD` = 一次性管理员密码
- Variable：
  - `UNIXNU_ARTIFACT_RECIPIENT` = age 公钥
- Actions 运行 `sheng macOS dual boot (optimized)`：
  - `linux_capacity_bytes` = 实测字节数
  - `data_gib` = 90，失败可降 85/80
  - `boot_b_max_bytes` = 201326592
  - `build_root_storage` = true

### 第三步：下载、解密、校验

Release 草稿下载全部文件和 `SHA256SUMS`。Git Bash 中：

```bash
shasum -a 256 -c SHA256SUMS
cat unixnu-root.img.zst.age.part-* > unixnu-root.img.zst.age
for f in *.age; do age -d -i key.txt -o "${f%.age}" "$f"; done
zstd -d unixnu-root.img.zst -o unixnu-root.img
```

核对 `unixnu-root.json`：`target_partition=linux`，尺寸不超过分区，SHA256 一致。

### 第四步：首次写入与 RAM 预览

```powershell
fastboot flash linux unixnu-root.img
fastboot reboot bootloader
fastboot boot boot.img
```

首次启动选择 **Initialize macOS Data and boot**。验证桌面、Data 可写、重启回 Android 正常。

## 6. 红线

不要执行：

- `fastboot flash userdata`
- `fastboot erase userdata`
- `fastboot flash boot_a`
- `fastboot flash boot_b`
- `fastboot set_active b`
- `flash_all_lock`
- 刷入其他型号/其他人的镜像

持久双系统、开机菜单必须等第一阶段全部验证通过后，再单独确认。

## 7. 风险与成功率

- 云构建可能多次失败，按 Actions 第一个失败的 `step ...` 排查。
- 当前方案没有真机验证；没有可下载成品镜像。
- 保守估计：云构建成功 30–50%；进入 macOS 桌面 10–20%；稳定日常双系统低于 5%。
- Android 保持不动是当前把握最大的部分，但刷机没有 100% 保证。

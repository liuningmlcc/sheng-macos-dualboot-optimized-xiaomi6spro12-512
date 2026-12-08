# sheng macOS dual boot (optimized)

小米平板 6S Pro（`sheng` / SM8550 / 12 GiB）上，在不改动 Android `userdata`、不写 `boot_a` / `boot_b` 的前提下，用现有 `linux` GPT 分区构建并 RAM 预览 macOS 27.3 的实验性套件。

**状态：未完成真机验证，也没有可下载的成品镜像。** 本套件用于在 macOS runner 上生成设备专属产物，然后由用户自行决定是否 `fastboot boot`。

## 方案要点

- Android（HyperOS）保持 A 槽和 `userdata` 原样；macOS 根镜像写入既有 `linux` 分区。
- 首轮用 `fastboot boot boot.img` 内存启动；不刷 `boot_a` / `boot_b`，不 `set_active b`。
- 源码固定到 `zus12873/unixnu-huanmeng` 的 17 个构建仓库提交（见 `manifest/pins.json`）。
- 三份 linux 分区补丁来自 `Skylarrkuo/sheng-macos-dualboot-public`：
  `core.patch`（根镜像目标分区与容量）、`device.patch`（设备侧）、`sheng-ufs.patch`（UFS 驱动）。
- 构建参数来自 Windows 端 `fastboot getvar` 实测值，由 `scripts/apply-params.py` 写入板级配置。

## 文件结构

```text
README.md
build-macos.sh                       # macOS 构建入口（已适配参数化）
pin-wifi-freebsd.py                  # 上游 Wi-Fi 固件固定脚本
docs/
  WINDOWS-HOST-GUIDE.md              # Windows 只读检测与仓库配置
  FLASH-CHECKLIST.md                 # 下载校验与首次上机清单
  SESSION-HANDOFF.md                 # 原始会话交接
  RECONSTRUCTION-NOTES.md            # 本套件的来源与差异说明
manifest/pins.json                   # 17 个仓库锁定提交
patches/core.patch
patches/device.patch
patches/sheng-ufs.patch
scripts/prepare-sources.sh           # 按 pins.json 拉取并打补丁
scripts/apply-params.py              # 写入分区容量/Data 大小/启动镜像上限
scripts/verify.py                    # 产物离线校验（不接触设备）
.github/workflows/sheng-macos-dualboot-optimized.yml
```

## 使用顺序

1. **只读检测**：平板进 Fastboot，在 Windows 执行 `docs/WINDOWS-HOST-GUIDE.md` 中的命令，记录 `cpuid`、`partition-size:linux`、`partition-size:boot_b`。
2. **配置仓库**：把本目录全部文件（包含隐藏的 `.github/`）推送到私有仓库；在 Settings → Secrets and variables → Actions 配置：
   - Secrets：`UNIXNU_UNIQUE_CHIP_ID` = 16 位 cpuid（去掉 `0x`）、`UNIXNU_LAB_PASSWORD` = 一次性管理员密码。
   - Variables：`UNIXNU_ARTIFACT_RECIPIENT` = `age-keygen` 生成的 age 公钥；私钥只留在本机。
3. **运行 Actions**：`sheng macOS dual boot (optimized)` → Run workflow，填入实测字节数、`data_gib=90`（失败可降 85/80）、`boot_b_max_bytes=201326592`、`build_root_storage=true`。
4. **下载校验**：Release 草稿中下载全部文件和 `SHA256SUMS`，按 `docs/FLASH-CHECKLIST.md` 解密与校验。
5. **首次上机**：仅在核对 `unixnu-root.json` 的 `target_partition=linux` 且哈希一致后，才执行 `fastboot flash linux unixnu-root.img` 与 `fastboot boot boot.img`；首次启动选 **Initialize macOS Data and boot**。

## 红线

不要执行：

```text
fastboot flash userdata
fastboot erase userdata
fastboot flash boot_a
fastboot flash boot_b
fastboot set_active b
flash_all_lock
```

也不要刷入其他型号或其他人的镜像。持久双系统与开机菜单属于第二阶段，需第一阶段全部验证后单独确认。

## 风险

云构建可能多次失败，按 Actions 中第一个失败的 step 排查。当前方案没有真机验证，稳定日常双系统的把握很低；Android 不动是当前最有把握的部分，但刷机没有 100% 保证。

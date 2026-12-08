# Windows 主机操作手册

本机只做只读检测、仓库配置和产物校验；不能在 Windows 上构建 macOS 镜像或烧录设备。

## 一、只读检测

工具：官方 platform-tools（fastboot 37.0.3 已验证）。平板关机后，按住 **电源键 + 音量减键** 进入 Fastboot，再用原装数据线连接电脑。

```powershell
fastboot devices
fastboot getvar unlocked
fastboot getvar current-slot
fastboot getvar cpuid
fastboot getvar partition-size:linux
fastboot getvar partition-size:boot_b
```

通过标准：

| 项目 | 期望值 |
| --- | --- |
| `unlocked` | `yes` |
| `current-slot` | `a` |
| `cpuid` | 16 位十六进制，非全 0 |
| `partition-size:linux` | 约 `124748038144` 字节 |
| `partition-size:boot_b` | `201326592` 字节 |

如果某项显示 `FAILED (remote: 'unknown variable')`，照原文记录即可，不代表设备异常。**不要把 cpuid 发到公开场合。**

## 二、准备 GitHub 私有仓库

1. 在 GitHub 新建私有仓库，例如 `sheng-macos-dualboot-optimized`。
2. 上传本套件全部文件；`.github` 是隐藏目录，必须一并上传。也可以在工作目录执行：

```bash
git init
git remote add origin https://github.com/<你的账号>/sheng-macos-dualboot-optimized.git
git add -A
git commit -m "Import sheng optimized dualboot kit"
git branch -M main
git push -u origin main
```

3. Settings → Secrets and variables → Actions：
   - New repository secret：`UNIXNU_UNIQUE_CHIP_ID` = 上一步 cpuid（去掉 `0x`，保留 16 位）。
   - New repository secret：`UNIXNU_LAB_PASSWORD` = 一次性管理员密码。
   - New repository variable：`UNIXNU_ARTIFACT_RECIPIENT` = age 公钥。
4. 本机生成 age 密钥对（私钥不要上传）：

```bash
age-keygen -o key.txt
# 输出里的 public key: age1... 填到变量里
```

## 三、触发构建

Actions → `sheng macOS dual boot (optimized)` → Run workflow：

| 输入 | 值 |
| --- | --- |
| `linux_capacity_bytes` | 实测的 `partition-size:linux` 字节数 |
| `data_gib` | `90`（若镜像过大降到 `85` 或 `80`） |
| `boot_b_max_bytes` | `201326592` |
| `build_root_storage` | `true` |

构建在 `macos-26` runner 上进行，最长 6 小时。失败时会把加密日志放到 Release 草稿，按日志里第一个失败的 step 排查。

## 四、下载与解密

在 Git Bash 中进入 Release 草稿下载目录：

```bash
shasum -a 256 -c SHA256SUMS
cat unixnu-root.img.zst.age.part-* > unixnu-root.img.zst.age
for f in *.age; do age -d -i key.txt -o "${f%.age}" "$f"; done
zstd -d unixnu-root.img.zst -o unixnu-root.img
```

核对 `unixnu-root.json`：

- `target_partition` 必须是 `linux`
- `userdata_bytes` 等于实测分区字节数
- `image_bytes` 与 `unixnu-root.img` 文件大小一致
- `image_sha256` 与本地计算一致

## 五、红线

检测、构建、校验阶段都不要执行：

```text
fastboot flash userdata
fastboot erase userdata
fastboot flash boot_a
fastboot flash boot_b
fastboot set_active b
flash_all_lock
```

只有进入“首次上机”步骤并再次确认后，才按 `FLASH-CHECKLIST.md` 写入 `linux` 分区。

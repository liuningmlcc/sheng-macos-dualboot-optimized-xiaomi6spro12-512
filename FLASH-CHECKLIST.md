# 上机勾选清单

> 清单只覆盖第一阶段：把镜像写进 `linux` 分区并做一次 `fastboot boot` 预览。
> 持久化双系统、开机菜单属于第二阶段，本清单不包含。

## A. 写入前

- [ ] 已在 Windows 完成只读检测，`unlocked=yes`、`current-slot=a`、`cpuid` 16 位非零。
- [ ] 已备份 `linux` 分区中仍需要的文件（写入会覆盖现有 Linux 内容）。
- [ ] 已备份现有 `boot_b` 镜像（仅备份，不重写）。
- [ ] 已下载 Release 草稿的全部文件与 `SHA256SUMS`，`shasum -a 256 -c SHA256SUMS` 全部 OK。
- [ ] age 私钥在本机，已从 `.age` 解密出 `unixnu-root.img.zst`、`boot.img`、`data.dbr`、`unixnu-root.json`。
- [ ] `zstd -d unixnu-root.img.zst -o unixnu-root.img` 成功。
- [ ] `unixnu-root.json` 中 `target_partition=linux`。
- [ ] `userdata_bytes` 等于实测 `partition-size:linux`。
- [ ] `image_bytes` 与 `unixnu-root.img` 文件大小一致。
- [ ] `image_sha256` 与本地 `shasum -a 256 unixnu-root.img` 一致。

## B. 写入与 RAM 预览

```powershell
fastboot devices
fastboot flash linux unixnu-root.img
fastboot reboot bootloader
fastboot boot boot.img
```

- [ ] `fastboot devices` 只显示目标平板一台设备。
- [ ] `fastboot flash linux unixnu-root.img` 成功。
- [ ] 平板回到 bootloader 后，`fastboot boot boot.img` 成功进入 macOS 启动流程。
- [ ] 首次启动选择 **Initialize macOS Data and boot**。
- [ ] 桌面可进入，Data 卷可写。
- [ ] 重启后 HyperOS A 槽仍能正常启动。

## C. 红线：绝对不要执行

```text
fastboot flash userdata
fastboot erase userdata
fastboot flash boot_a
fastboot flash boot_b
fastboot set_active b
fastboot set_active other
flash_all_lock
fastboot oem lock
```

也不要刷入其他型号或其他人的镜像。以上任何一步失败或不确定，先停下来把原文输出发回助手，不要自行换命令重试。

## D. 失败后的处理

- `fastboot boot` 失败：设备仍在 bootloader，Android 未被改写；不要继续刷 `boot_b`。
- 进入 macOS 后 Data 不可写：记录具体报错，考虑用 `data_gib=85` 或 `80` 重新构建。
- 无法回到 Android：先确认是否误动了 `userdata` 或 A 槽；在得到明确确认前不要 `set_active b`。

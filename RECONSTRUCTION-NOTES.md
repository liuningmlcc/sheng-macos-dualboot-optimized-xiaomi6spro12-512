# 重建说明：与云端套件的差异

云端会话生成的 `/workspace/sheng-macos-dualboot-optimized/` 及其 zip 没有同步到本机，本机只保留了 `SESSION-HANDOFF.md`。因此这份套件是**依据可核验的上游来源重建的等效版本，不是原 zip 的字节级副本**。

## 来源

| 本项目 | 来源 |
| --- | --- |
| `patches/core.patch`、`device.patch`、`sheng-ufs.patch` | `Skylarrkuo/sheng-macos-dualboot-public` 原样下载 |
| `build-macos.sh`、`pin-wifi-freebsd.py` | 同仓库原样下载，随后做参数化修改 |
| `manifest/pins.json` | `zus12873/unixnu-huanmeng` 的 `manifest/repos-sync.json`（同步于 2026-12-03），排除文档仓库 `LLM-Docs` 后得到 17 个构建仓库 |
| 工作流、`apply-params.py`、`verify.py`、三份 docs | 依照交接文档描述重新编写 |
| `SESSION-HANDOFF.md` | 云端交接文档原文 |

## 已知差异

1. **补丁数量**：交接文档写“4 份补丁”，但上游公开仓库中与 macOS/linux 分区直接相关的只有上述 3 份。这里没有臆造第 4 份补丁，而是把原本作为 TOML 覆盖层存在的分区参数改写为 `scripts/apply-params.py` + `scripts/verify.py`。
2. **源码提交**：上游 `prepare-sources.sh` 写死的是 2026-11 的提交；本套件改为读取 `pins.json`，使用 2026-12-03 的 17 个新提交。补丁是否在新提交上全部干净应用，只能由云构建验证。
3. **工作流名称与输入**：按交接文档改为 `sheng macOS dual boot (optimized)`，并暴露 `linux_capacity_bytes`、`data_gib`、`boot_b_max_bytes`、`build_root_storage` 四个输入。
4. **校验脚本**：交接文档只提到产物核对清单，本套件额外提供 `scripts/verify.py`，在上传前做离线检查。

## 使用前必读

- 这是实验性方案：没有真机验证，也不能保证云构建成功。
- 所有参数必须来自 Windows 端 `fastboot getvar` 实测值，不要用示例值直接刷机。
- 红线照旧：不写 `userdata`、不写 `boot_a` / `boot_b`、不 `set_active b`、不锁 bootloader。

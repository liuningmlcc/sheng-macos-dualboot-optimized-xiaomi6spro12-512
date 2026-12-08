#!/usr/bin/env bash
# Adapted from Skylarrkuo/sheng-macos-dualboot-public:prepare-sources.sh.
# Differences: reads manifest/pins.json (17 frozen repositories) and applies
# the linux-partition patches from ../patches after checkout.
set -euo pipefail

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bundle=$(cd "$scripts/.." && pwd)
mkdir -p "${1:?Usage: bash scripts/prepare-sources.sh BUILD_WORKSPACE}"
workspace=$(cd "$1" && pwd)

checkout() {
    local path=$1 url=$2 revision=$3 name=$4
    if [[ ! -e "$path/.git" ]]; then
        if [[ -e "$path" ]]; then
            printf 'Expected a dedicated Git checkout at %s\n' "$path" >&2
            exit 1
        fi
        mkdir -p "$path"
        git init -q "$path"
        git -C "$path" remote add origin "$url"
        git -C "$path" fetch --depth 1 origin "$revision"
        git -C "$path" switch --detach FETCH_HEAD
    fi
    local actual
    actual=$(git -C "$path" rev-parse HEAD)
    if [[ $actual != "$revision" ]]; then
        printf 'Expected %s at %s, found %s. Refusing to build with unexpected sources.\n' \
            "$revision" "$name" "$actual" >&2
        exit 1
    fi
    printf 'Pinned %s -> %s\n' "$name" "${revision:0:12}"
}

queue_patch() {
    local repo=$1 patch="$bundle/patches/$2"
    if git -C "$repo" apply -R --check "$patch" 2>/dev/null; then
        printf 'Already applied %s\n' "$2"
    else
        git -C "$repo" apply --check "$patch"
        patch_repos[patch_count]="$repo"
        patches[patch_count]="$patch"
        patch_count=$((patch_count + 1))
    fi
}

# Emit "path<TAB>url<TAB>commit" lines for the pinned top-level repositories.
mapfile -t top_level < <(python3 - "$bundle/manifest/pins.json" <<'PY'
import json
import sys
from pathlib import Path

pins = json.loads(Path(sys.argv[1]).read_text())
for item in pins["repositories"]:
    if item["kind"] == "top_level":
        print(f'{item["repo"]}\t{item["url"]}\t{item["commit"]}')
PY
)

for entry in "${top_level[@]}"; do
    IFS=$'\t' read -r name url commit <<< "$entry"
    checkout "$workspace/$name" "$url" "$commit" "$name"
done

git -C "$workspace/UniXNU" submodule update --init --recursive --depth 1
git -C "$workspace/UniXNU-sheng" submodule update --init --recursive --depth 1

# Re-pin every declared submodule that is present in the assembled tree.
python3 - "$bundle/manifest/pins.json" "$workspace" <<'PY'
import json
import subprocess
import sys
from pathlib import Path

pins = json.loads(Path(sys.argv[1]).read_text())
workspace = Path(sys.argv[2])
for item in pins["repositories"]:
    if item["kind"] != "submodule":
        continue
    path = workspace / item["path"]
    if not (path / ".git").exists():
        print(f"WARNING: pinned submodule not present: {item['path']}")
        continue
    current = subprocess.run(["git", "-C", str(path), "rev-parse", "HEAD"],
                             capture_output=True, text=True, check=True).stdout.strip()
    if current == item["commit"]:
        continue
    subprocess.run(["git", "-C", str(path), "fetch", "--depth", "1", "origin", item["commit"]], check=True)
    subprocess.run(["git", "-C", str(path), "switch", "--detach", "FETCH_HEAD"], check=True)
    print(f"Pinned submodule {item['path']} -> {item['commit'][:12]}")
PY

patch_repos=()
patches=()
patch_count=0
queue_patch "$workspace/UniXNU" core.patch
queue_patch "$workspace/UniXNU-sheng" device.patch
queue_patch "$workspace/UniXNU-sheng/drivers/ShengUfs" sheng-ufs.patch
for ((index = 0; index < patch_count; index++)); do
    git -C "${patch_repos[index]}" apply "${patches[index]}"
done

printf 'Source preparation complete: %d patch(es) applied.\n' "$patch_count"

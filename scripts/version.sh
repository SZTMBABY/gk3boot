#!/usr/bin/env bash
# 打印gk3boot的版本串。版本串进入androidboot.bootloader=gk3boot-<串>与ESP上的EFI/gk3boot/<串>/，
# 只准使用[A-Za-z0-9._+-]：
#   HEAD正好是发布tag vX.Y.Z（或预发布tag vX.Y.Z-rc.N）时为X.Y.Z（X.Y.Z-rc.N）；同一提交上有多个tag时取
#   版本最高者，正式版高于同号的预发布版（git describe会优先附注tag，rc与正式版tag类型不同时会取错）；
#   其后的提交为git describe的形式，如0.2.1-3-g0123456789ab；尚无tag时为0.0.0-g<提交>；
#   工作树有未提交的改动（含未跟踪的文件，build/等已忽略的目录除外）时加.dirty。
#
#   bash scripts/version.sh [仓库目录]
set -euo pipefail
ROOT=${1:-$(cd "$(dirname "$0")/.." && pwd)}
v=$(git -C "$ROOT" -c versionsort.suffix=-rc tag --points-at HEAD --list 'v[0-9]*' --sort=-v:refname | head -n 1)
[ -n "$v" ] || v=$(git -C "$ROOT" describe --tags --match 'v[0-9]*' --abbrev=12 2>/dev/null) ||
    v=v0.0.0-g$(git -C "$ROOT" rev-parse --short=12 HEAD)
[ -z "$(git -C "$ROOT" status --porcelain)" ] || v=$v.dirty
echo "${v#v}"

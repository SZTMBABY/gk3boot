#!/usr/bin/env bash
# 宿主一键：在 arm64 Docker（本机 colima）里打执行端 initramfs fastboot.img（见 README.md）。
#
#   bash scripts/build-fastboot-img.sh                     产物 build/fastboot/fastboot.img
#   缺省：协议守护进程 gk3-fastbootd 在容器里从 fastbootd/ 用 musl 静态编进去（版本串同 scripts/version.sh）
#   GK3_FASTBOOTD=/path/gk3-fastbootd bash scripts/build-fastboot-img.sh   换成现成的静态 aarch64 二进制
#   GK3_FASTBOOTD=none …                                                           只有界面（屏幕上 EXECUTOR MISSING）
#   GK3_DEBIAN_MIRROR=http://mirrors.ustc.edu.cn/debian …         换源（只影响第一次建镜像）
#
# 可复现：SOURCE_DATE_EPOCH取所构建提交（GK3_SRC_REV，缺省HEAD）的提交时间，同一提交的产物逐字节不变
# （工作区有改动时时间也一样 —— 判"是不是同一份"看sha256，别看时间）。
# 镜像 / 容器名都带 fbi- 前缀：另一个会话（gk3-fastbootd）可能同时在用同一个 colima。
# 不碰设备、不碰构建机。用完 colima 要不要停，先看 `docker ps` 有没有别人的容器。
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
IMG=${GK3_DOCKER_PREFIX:-}fbi-gk3boot-build   # GK3_DOCKER_PREFIX：与别的会话共用 colima 时给镜像 / 容器名加前缀
OUTREL=build/fastboot

docker info >/dev/null 2>&1 || { echo "✗ docker 不通 —— 本机先 colima start" >&2; exit 2; }

echo "▶ 构建环境镜像 ${IMG}（scripts/fbi-build.Dockerfile）"
docker build -q -t "$IMG" ${GK3_DEBIAN_MIRROR:+--build-arg GK3_DEBIAN_MIRROR=$GK3_DEBIAN_MIRROR} \
    -f "$ROOT/scripts/fbi-build.Dockerfile" "$ROOT/scripts" >/dev/null \
    || { echo "✗ 镜像构建失败（网络？试 GK3_DEBIAN_MIRROR=…）" >&2; exit 1; }

FBD=${GK3_FASTBOOTD:-}
MNT=(); ARGS=()
if [ "$FBD" = none ]; then
    ARGS=(--no-fastbootd)
    echo "▶ 不带 gk3-fastbootd（只有界面）"
elif [ -n "$FBD" ]; then
    [ -f "$FBD" ] || { echo "✗ $FBD 不存在" >&2; exit 2; }
    MNT=(-v "$(cd "$(dirname "$FBD")" && pwd)/$(basename "$FBD"):/fbd/gk3-fastbootd:ro")
    ARGS=(--fastbootd /fbd/gk3-fastbootd)
    echo "▶ 带上 gk3-fastbootd：$FBD"
fi
REV=${GK3_SRC_REV:-$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)}
EPOCH=$(git -C "$ROOT" log -1 --format=%ct "${REV:-HEAD}" 2>/dev/null || echo 0)
# GK3_FBD_VER：build-prebuilt.sh传入与gk3boot.efi相同的版本串；单独运行时同样取scripts/version.sh
FBD_VER=${GK3_FBD_VER:-$(bash "$ROOT/scripts/version.sh" 2>/dev/null || echo unknown)}

docker run --rm --name "${GK3_DOCKER_PREFIX:-}fbi-build-$$" -v "$ROOT:/src" ${MNT[@]+"${MNT[@]}"} -e SOURCE_DATE_EPOCH="$EPOCH" -e FBD_VER="$FBD_VER" -w /src "$IMG" \
    bash initramfs/build.sh --out "$OUTREL" ${ARGS[@]+"${ARGS[@]}"}
f=$ROOT/$OUTREL/fastboot.img
[ -s "$f" ] || { echo "✗ 没有产物 $f" >&2; exit 1; }
echo "   宿主路径：$f  $(stat -f %z "$f" 2>/dev/null || stat -c %s "$f") 字节  sha256 $(shasum -a 256 "$f" | cut -d' ' -f1)"

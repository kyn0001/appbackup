#!/usr/bin/env bash
# 在 WSL(Ubuntu) 里准备 Theos 编译环境（与 Randomblock1/theos-action 相同的做法）
# 用法：bash ios-ui-auto/scripts/wsl-setup-theos.sh
set -euo pipefail

THEOS="${THEOS:-$HOME/theos}"
THEOS_SRC="https://github.com/theos/theos"
SDKS_SRC="https://github.com/theos/sdks"
TOOLCHAIN_URL="https://github.com/kabiroberai/swift-toolchain-linux/releases/download/v2.3.0/swift-5.8-ubuntu22.04.tar.xz"

echo "==> 1/4 安装依赖（需要 sudo 密码）"
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
	build-essential fakeroot rsync curl perl zip wget git \
	libncurses6 libtinfo6 libz3-dev libplist-utils libssl-dev || {
	echo "!! 部分依赖安装失败，尝试继续（若后续编译报错再补装）"
}

# Ubuntu 26.04+ 把 libxml2.so.2 换成了 libxml2.so.16，工具链里的 swift-build 需要前者
sudo apt-get install -y libxml2 2>/dev/null || true
LIBDIR="/usr/lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || echo x86_64-linux-gnu)"
if [ ! -e "$LIBDIR/libxml2.so.2" ] && [ -e "$LIBDIR/libxml2.so.16" ]; then
	echo "==> 兼容处理：libxml2.so.16 -> libxml2.so.2"
	sudo ln -sf libxml2.so.16 "$LIBDIR/libxml2.so.2" || true
fi

echo "==> 2/4 克隆 Theos 到 $THEOS"
if [ ! -d "$THEOS" ]; then
	git clone "$THEOS_SRC" "$THEOS" --recursive
fi
if [ ! -f "$THEOS/makefiles/common.mk" ]; then
	echo "!! Theos 目录不完整，请删除 $THEOS 后重试"
	exit 1
fi

echo "==> 3/4 安装 Linux 工具链（clang / ld64 / ldid）"
if [ ! -x "$THEOS/toolchain/linux/iphone/bin/clang" ]; then
	TMP_DIR="$(mktemp -d)"
	curl -fL --retry 5 --retry-delay 3 -o "$TMP_DIR/toolchain.tar.xz" "$TOOLCHAIN_URL"
	mkdir -p "$THEOS/toolchain"
	tar -xf "$TMP_DIR/toolchain.tar.xz" -C "$THEOS/toolchain"
	rm -rf "$TMP_DIR"
else
	echo "    已存在，跳过"
fi
if [ ! -x "$THEOS/toolchain/linux/iphone/bin/clang" ]; then
	echo "!! 工具链安装后仍找不到 clang，请检查："
	ls "$THEOS/toolchain" || true
	exit 1
fi

echo "==> 4/4 安装 iPhoneOS SDK"
if ! ls "$THEOS"/sdks/*.sdk >/dev/null 2>&1; then
	mkdir -p "$THEOS/sdks"
	cd "$THEOS/sdks"
	curl -fL --retry 5 --retry-delay 3 -o sdks.tar.gz "$SDKS_SRC/archive/master.tar.gz"
	TMP_DIR="$(mktemp -d)"
	tar -xzf sdks.tar.gz -C "$TMP_DIR"
	mv "$TMP_DIR"/*-master/*.sdk "$THEOS/sdks"
	rm -rf "$TMP_DIR" sdks.tar.gz
else
	echo "    已存在，跳过"
fi

echo "==> SDK 列表（末尾几个）："
ls -d "$THEOS"/sdks/*.sdk | tail -n 5

cat <<EOF

==> 环境就绪。把下面两行加入 ~/.bashrc，然后重开终端：

export THEOS="$THEOS"
export PATH="\$THEOS/bin:\$PATH"

编译示例（在 Windows 侧可直接跑 scripts\\build-tweak-wsl.cmd）：
  make -C ios-ui-auto/tweak package FINALPACKAGE=1
EOF

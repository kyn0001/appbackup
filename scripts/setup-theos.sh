#!/usr/bin/env bash
# 在 WSL (Ubuntu) 里一键准备 Theos 编译环境
set -euo pipefail

echo "==> 安装编译依赖（需要 sudo 密码）"
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
	clang build-essential libssl-dev libplist-dev libplist++-dev \
	fakeroot dpkg-dev zip unzip git curl ca-certificates
sudo apt-get install -y ldid || true

export THEOS="${THEOS:-$HOME/theos}"

if [ ! -d "$THEOS" ]; then
	echo "==> 克隆 Theos 到 $THEOS"
	git clone --depth=1 --recursive https://github.com/theos/theos.git "$THEOS"
fi

if [ ! -f "$THEOS/makefiles/common.mk" ]; then
	echo "!! Theos 目录不完整，请删除 $THEOS 后重试"
	exit 1
fi

if ! ls "$THEOS"/sdks/iPhoneOS*.sdk >/dev/null 2>&1; then
	echo "==> 只拉取单个 iPhoneOS SDK（避免下载整仓）"
	rm -rf "$THEOS/sdks"
	git clone --depth=1 --filter=blob:none --sparse https://github.com/theos/sdks.git "$THEOS/sdks"
	cd "$THEOS/sdks"
	SDK=$(git ls-tree --name-only -d HEAD | grep -E '^iPhoneOS1[45]\..*\.sdk$' | sort -V | tail -n1)
	if [ -z "$SDK" ]; then
		SDK=$(git ls-tree --name-only -d HEAD | grep -E '^iPhoneOS.*\.sdk$' | sort -V | tail -n1)
	fi
	echo "==> 使用 SDK: $SDK"
	git sparse-checkout set "$SDK"
	cd - >/dev/null
fi

cat <<EOF

==> 环境就绪。把下面两行加入 ~/.bashrc：

export THEOS="$THEOS"
export PATH="\$THEOS/bin:\$PATH"

然后重开终端，在项目目录执行：

make package FINALPACKAGE=1
bash ./scripts/make-ipa.sh

产物：packages/Toolbox.ipa
EOF

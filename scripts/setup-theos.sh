#!/usr/bin/env bash
# 在 WSL (Ubuntu) 里一键准备 Theos 编译环境
set -euo pipefail

echo "==> 安装编译依赖（需要 sudo 密码）"
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
	clang build-essential libssl-dev libplist-dev libplist++-dev \
	fakeroot dpkg-dev zip unzip git curl ca-certificates

export THEOS="${THEOS:-$HOME/theos}"

if [ ! -d "$THEOS" ]; then
	echo "==> 克隆 Theos 到 $THEOS"
	git clone --depth=1 --recursive https://github.com/theos/theos.git "$THEOS"
fi

if ! ls "$THEOS"/sdks/iPhoneOS*.sdk >/dev/null 2>&1; then
	echo "==> 下载 iPhoneOS SDK"
	mkdir -p "$THEOS/sdks"
	curl -sL https://github.com/theos/sdks/archive/refs/heads/master.tar.gz -o /tmp/theos-sdks.tar.gz
	tar -xzf /tmp/theos-sdks.tar.gz -C "$THEOS/sdks" --strip-components=1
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

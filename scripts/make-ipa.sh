#!/usr/bin/env bash
# 把 Theos 打出的 deb 转成 TrollStore 可直接安装的 ipa
set -euo pipefail

cd "$(dirname "$0")/.."

shopt -s nullglob
DEBS=(packages/*.deb)
if [ ${#DEBS[@]} -eq 0 ]; then
	echo "==> 未找到 deb，先执行 make package FINALPACKAGE=1"
	make package FINALPACKAGE=1
	DEBS=(packages/*.deb)
fi

if [ ${#DEBS[@]} -eq 0 ]; then
	echo "!! 打包失败：没有生成 deb"
	exit 1
fi

DEB=$(ls -t "${DEBS[@]}" | head -n 1)
echo "==> 使用安装包：$DEB"

rm -rf build/ipa
mkdir -p build/ipa
dpkg-deb -x "$DEB" build/ipa

APP=$(find build/ipa -type d -name '*.app' | grep -v '/Payload/' | head -n 1)
if [ -z "$APP" ]; then
	echo "!! deb 中找不到 .app，deb 内容如下："
	dpkg-deb -c "$DEB" | head -n 40
	exit 1
fi

APP_NAME=$(basename "$APP" .app)
echo "==> 找到应用：$APP"

if [ ! -f "$APP/Info.plist" ]; then
	echo "!! $APP 内没有 Info.plist，deb 内容如下："
	dpkg-deb -c "$DEB" | head -n 40
	exit 1
fi

echo "==> Info.plist 存在，开始组装 Payload"

mkdir -p build/ipa/Payload
rm -rf "build/ipa/Payload/$APP_NAME.app"
cp -R "$APP" "build/ipa/Payload/$APP_NAME.app"

rm -f "build/$APP_NAME.ipa"
( cd build/ipa && zip -qry "../$APP_NAME.ipa" Payload )

mkdir -p packages
mv -f "build/$APP_NAME.ipa" "packages/$APP_NAME.ipa"

echo "==> 生成：packages/$APP_NAME.ipa"
echo "    传到手机后用 TrollStore 打开安装即可。"

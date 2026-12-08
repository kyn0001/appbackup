#!/usr/bin/env bash
# 通过 SSH 把 tweak 的 deb 装到越狱设备，并重启你的 App
# 用法：./deploy-deb.sh <device-ip> <App可执行文件名>
# 例如：./deploy-deb.sh 192.168.1.20 MyApp
#
# 前提：设备已装 OpenSSH（越狱常见），Windows 侧用 Git Bash / WSL 运行本脚本
set -euo pipefail

DEVICE_IP="${1:?用法: ./deploy-deb.sh <device-ip> <App可执行文件名>}"
EXECUTABLE="${2:?缺少 App 可执行文件名（Info.plist 的 CFBundleExecutable）}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DEB="$(ls -t "$SCRIPT_DIR"/../tweak/packages/*.deb 2>/dev/null | head -n 1 || true)"

if [ -z "$DEB" ]; then
	echo "!! 找不到 deb，先编译：scripts/build-tweak-wsl.cmd"
	exit 1
fi

echo "==> 上传 $(basename "$DEB")"
scp -q "$DEB" "root@${DEVICE_IP}:/tmp/tweak.deb"

echo "==> 安装"
ssh "root@${DEVICE_IP}" "dpkg -i /tmp/tweak.deb && rm -f /tmp/tweak.deb"

echo "==> 重启目标 App：${EXECUTABLE}"
ssh "root@${DEVICE_IP}" "killall -9 '${EXECUTABLE}' || true"

echo
echo "完成。打开你的 App 后，指令与日志都在它的 Documents 下："
echo "  <App容器>/Documents/uitaptweak.log"
echo
echo "接着可以（需要你自己的 App bundle id）："
echo "  bash scripts/dump.sh ${DEVICE_IP} <bundle-id>"
echo "  bash scripts/tap.sh  ${DEVICE_IP} <bundle-id> login.submit"

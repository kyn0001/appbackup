#!/usr/bin/env bash
# 按 accessibilityIdentifier 点击（下发指令给 UITapTweak）
# 用法：./tap.sh <device-ip> <bundle-id> <accessibility-id>
# 例：  ./tap.sh 192.168.1.20 com.yourcompany.yourapp login.submit
set -euo pipefail

DEVICE_IP="${1:?用法: ./tap.sh <device-ip> <bundle-id> <accessibility-id>}"
BUNDLE_ID="${2:?缺少 bundle-id}"
IDENTIFIER="${3:?缺少 accessibility-id}"

REMOTE_FIND=$(cat <<EOF
for f in /var/mobile/Containers/Data/Application/*/.com.apple.mobile_container_manager.metadata.plist; do
  id=\$(/usr/libexec/PlistBuddy -c 'Print :MCMMetadataIdentifier' "\$f" 2>/dev/null)
  if [ "\$id" = "${BUNDLE_ID}" ]; then dirname "\$f"; break; fi
done
EOF
)

CONTAINER="$(ssh "root@${DEVICE_IP}" "$REMOTE_FIND" | tr -d '\r' | head -n1)"
if [ -z "$CONTAINER" ]; then
	echo "!! 没找到 ${BUNDLE_ID} 的数据容器（该 App 需至少启动过一次）"
	exit 1
fi

DOCS="${CONTAINER}/Documents"
TMP_FILE="$(mktemp)"
trap 'rm -f "$TMP_FILE"' EXIT

cat > "$TMP_FILE" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>action</key>
	<string>tap</string>
	<key>identifier</key>
	<string>${IDENTIFIER}</string>
</dict>
</plist>
EOF

ssh "root@${DEVICE_IP}" "mkdir -p '${DOCS}'"
scp -q "$TMP_FILE" "root@${DEVICE_IP}:${DOCS}/uitaptweak.plist"

echo "已下发：tap ${IDENTIFIER}"
echo "指令文件：${DOCS}/uitaptweak.plist"
echo "结果日志：ssh root@${DEVICE_IP} \"cat '${DOCS}/uitaptweak.log'\""

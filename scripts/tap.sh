#!/usr/bin/env bash
# 按 accessibilityIdentifier 点击（下发指令给 UITapTweak）
# 用法：./tap.sh <device-ip> <accessibility-id>
set -euo pipefail

DEVICE_IP="${1:?用法: ./tap.sh <device-ip> <accessibility-id>}"
IDENTIFIER="${2:?缺少 accessibility-id}"

TMP_FILE="$(mktemp)"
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

scp -q "$TMP_FILE" "root@${DEVICE_IP}:/var/mobile/Library/Preferences/com.zoo.uitaptweak.plist"
rm -f "$TMP_FILE"

echo "已下发：tap ${IDENTIFIER}"
echo "结果查看：ssh root@${DEVICE_IP} \"cat /var/mobile/Library/Preferences/com.zoo.uitaptweak.log\""

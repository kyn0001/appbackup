#!/usr/bin/env bash
# 导出当前界面视图树（下发 dump 指令并取回结果）
# 用法：./dump.sh <device-ip>
set -euo pipefail

DEVICE_IP="${1:?用法: ./dump.sh <device-ip>}"
REMOTE_PREFS="/var/mobile/Library/Preferences"

TMP_FILE="$(mktemp)"
DUMP_FILE="$(mktemp)"
trap 'rm -f "$TMP_FILE" "$DUMP_FILE"' EXIT

cat > "$TMP_FILE" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>action</key>
	<string>dump</string>
</dict>
</plist>
EOF

scp -q "$TMP_FILE" "root@${DEVICE_IP}:${REMOTE_PREFS}/com.zoo.uitaptweak.plist"
sleep 2

scp -q "root@${DEVICE_IP}:${REMOTE_PREFS}/com.zoo.uitaptweak.dump.plist" "$DUMP_FILE"
echo "=== dump 结果 ==="
cat "$DUMP_FILE"

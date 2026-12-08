#!/usr/bin/env bash
# 导出当前界面视图树（下发 dump 指令并取回结果）
# 用法：./dump.sh <device-ip> <bundle-id>
set -euo pipefail

DEVICE_IP="${1:?用法: ./dump.sh <device-ip> <bundle-id>}"
BUNDLE_ID="${2:?缺少 bundle-id}"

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

ssh "root@${DEVICE_IP}" "mkdir -p '${DOCS}'"
scp -q "$TMP_FILE" "root@${DEVICE_IP}:${DOCS}/uitaptweak.plist"
sleep 2

if scp -q "root@${DEVICE_IP}:${DOCS}/uitaptweak.dump.plist" "$DUMP_FILE" 2>/dev/null; then
	echo "=== dump 结果 ==="
	cat "$DUMP_FILE"
else
	echo "!! 没有拿到 dump 文件，先看日志："
	echo "   ssh root@${DEVICE_IP} \"cat '${DOCS}/uitaptweak.log'\""
fi

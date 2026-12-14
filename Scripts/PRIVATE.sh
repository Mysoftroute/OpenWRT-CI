#!/bin/bash
# 私有扩展脚本：AX5 无 WiFi 固件定制
# 由 Scripts/Packages.sh 末尾 source，工作目录为 OpenWrt 源码根目录

# ---- 移除 Vantage 主题源码，确保不参与编译 ----
rm -rf ./package/luci-theme-vantage
find ./feeds/luci/ ./feeds/packages/ -maxdepth 4 -type d -iname '*vantage*' -exec rm -rf {} + 2>/dev/null || true

# ---- 集成 MaoFan 主题（从 packages/ 提取四个包到 ./package/） ----
UPDATE_PACKAGE "maofan" "huladabang/luci-theme-maofan" "main" "pkg" \
  "luci-theme-maofan luci-app-maofan maofan-data maofan-stun"

# ---- 将 MaoFan 设为默认主题（首次启动写入 UCI） ----
mkdir -p ./package/base-files/files/etc/uci-defaults
cat > ./package/base-files/files/etc/uci-defaults/99_maofan-default-theme <<'EOF'
#!/bin/sh
uci set luci.main.mediaurlbase='/luci-static/maofan'
uci commit luci
exit 0
EOF
chmod +x ./package/base-files/files/etc/uci-defaults/99_maofan-default-theme

echo "AX5 private customizations applied: vantage removed, maofan installed as default theme"

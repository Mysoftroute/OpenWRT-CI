#!/bin/bash
# 私有扩展脚本入口
# 由 Scripts/Packages.sh 末尾 source，工作目录为 OpenWrt 源码根目录

if [ "${WRT_NAME:-}" = "AX5" ]; then
	source "$GITHUB_WORKSPACE/Scripts/PRIVATE-AX5.sh"
	return 0
fi

if [ "${WRT_NAME:-}" = "r66s" ]; then
	source "$GITHUB_WORKSPACE/Scripts/PRIVATE-R66S.sh"
	return 0
fi

# 以下为 Link NN6000 v2 固件定制

# ---- 移除 Vantage 主题源码，确保不参与编译 ----
rm -rf ./package/luci-theme-vantage
find ./feeds/luci/ ./feeds/packages/ -maxdepth 4 -type d -iname '*vantage*' -exec rm -rf {} + 2>/dev/null || true

# ---- 集成 MaoFan 主题及三件套 ----
# 注意：克隆到独立的 maofan_src 临时目录，避免与同名包目录冲突
for PKG in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
  rm -rf "./package/$PKG"
  find ./feeds/luci/ ./feeds/packages/ -maxdepth 4 -type d -iname "*$PKG*" -exec rm -rf {} + 2>/dev/null || true
done

rm -rf ./maofan_src
git clone --depth=1 --single-branch --branch main \
  https://github.com/huladabang/luci-theme-maofan.git ./maofan_src

for PKG in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
  cp -rf "./maofan_src/packages/$PKG" "./package/$PKG" || exit 1
done
rm -rf ./maofan_src

# ---- 将 MaoFan 设为默认主题（首次启动写入 UCI） ----
mkdir -p ./package/base-files/files/etc/uci-defaults
cat > ./package/base-files/files/etc/uci-defaults/99_maofan-default-theme <<'EOF'
#!/bin/sh
uci set luci.main.mediaurlbase='/luci-static/maofan'
uci commit luci
exit 0
EOF
chmod +x ./package/base-files/files/etc/uci-defaults/99_maofan-default-theme

echo "NN6000 v2 private customizations applied: vantage removed, maofan (theme+app+data+stun) installed as default theme"

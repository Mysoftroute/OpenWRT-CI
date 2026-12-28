#!/bin/bash
# 电犀牛 r66s 无 WiFi 固件定制脚本
# 由 Scripts/PRIVATE.sh 在 WRT_NAME=r66s 时 source，工作目录为 OpenWrt 源码根目录
set -euo pipefail

echo "===== R66S no-WiFi customization start ====="

# 1) 从目标默认包中移除 wpad-openssl，避免无线主机apd被间接拉入
if [ -f ./target/linux/rockchip/Makefile ]; then
	sed -i 's/\bwpad-openssl\b//g' ./target/linux/rockchip/Makefile
fi

# 2) 内核级禁用 WLAN（cfg80211/mac80211 及所有 WLAN_VENDOR_* 本就未启用）
if [ -f ./target/linux/generic/config-6.18 ]; then
	sed -i 's/^CONFIG_WLAN=y/# CONFIG_WLAN is not set/' ./target/linux/generic/config-6.18
fi

# 3) 从源码树删除全部 WiFi 驱动/固件/配置工具包
rm -rf ./package/kernel/mac80211 ./package/network/services/hostapd
find ./feeds ./package -type d \( \
	-iname 'mac80211' -o \
	-iname 'hostapd*' -o \
	-iname 'wpad*' -o \
	-iname 'wifi-scripts' -o \
	-iname 'wireless-regdb' -o \
	-iname 'luci-proto-wifi' -o \
	-iname 'luci-app-wifihistory' -o \
	-iname 'luci-app-wifischedule' -o \
	-iname '*mt7915*' -o \
	-iname '*mt7916*' -o \
	-iname '*mt7921*' -o \
	-iname '*mt7922*' -o \
	-iname '*mt7925*' -o \
	-iname '*ath10k*' -o \
	-iname '*ath11k*' -o \
	-iname '*ath12k*' \
	\) -prune -exec rm -rf {} + 2>/dev/null || true

# 4) 删除要求移除的插件与主题源码（含 feed 链接目录）
REMOVE_PKGS="luci-app-gecoosac luci-app-homeproxy luci-app-natmapt luci-app-samba4 luci-app-vantage luci-app-vantage-config luci-theme-vantage luci-app-wolultra natmapt"
for PKG in $REMOVE_PKGS; do
	rm -rf "./package/$PKG"
	find ./feeds ./package -maxdepth 5 -type d -iname "*$PKG*" -prune -exec rm -rf {} + 2>/dev/null || true
done

# 清理 feeds install 产生的悬空 symlink
find ./package/feeds -xtype l -delete 2>/dev/null || true

# 5) 安装 MaoFan 主题全家桶（克隆到独立临时目录，避免同名包目录冲突）
rm -rf ./maofan_src
git clone --depth=1 --single-branch --branch main \
	https://github.com/huladabang/luci-theme-maofan.git ./maofan_src
for PKG in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
	rm -rf "./package/$PKG"
	find ./feeds ./package -maxdepth 5 -type d -iname "*$PKG*" -prune -exec rm -rf {} + 2>/dev/null || true
	cp -rf "./maofan_src/packages/$PKG" "./package/$PKG" || exit 1
done
rm -rf ./maofan_src
find ./package/feeds -xtype l -delete 2>/dev/null || true

# 6) 将 LuCI 出厂默认主题直接改为 MaoFan
LUCI_CFG="./feeds/luci/modules/luci-base/root/etc/config/luci"
if [ -f "$LUCI_CFG" ]; then
	sed -i "s|/luci-static/bootstrap|/luci-static/maofan|g" "$LUCI_CFG"
fi

# 7) 预设 root 密码 password007（MD5 crypt，覆盖源码默认空密码）
ROOT_HASH='$1$r66sowrt$MZoppFsQEdIc2HHa0GP8Z0'
SHADOW_FILE="./package/base-files/files/etc/shadow"
if [ -f "$SHADOW_FILE" ]; then
	sed -i "s|^root:.*|root:${ROOT_HASH}:0:99999:7:::|" "$SHADOW_FILE"
else
	printf 'root:%s:0:99999:7:::\n' "$ROOT_HASH" > "$SHADOW_FILE"
fi

# 8) 首次启动配置：默认主题、主机名 r66s、密码、删除任何无线配置
mkdir -p ./package/base-files/files/etc/uci-defaults
cat > ./package/base-files/files/etc/uci-defaults/99_r66s-defaults <<'EOF'
#!/bin/sh

# MaoFan 默认主题
uci -q set luci.themes.Maofan=/luci-static/maofan
uci -q set luci.main.mediaurlbase='/luci-static/maofan'
uci -q set luci.main.lang='auto'
uci commit luci

# 主机名 r66s
uci -q set system.@system[0].hostname='r66s'
uci commit system

# 系统密码 password007
sed -i 's|^root:.*|root:$1$r66sowrt$MZoppFsQEdIc2HHa0GP8Z0:0:99999:7:::|' /etc/shadow

# 无 WiFi：删除无线配置文件
rm -f /etc/config/wireless /etc/config/wireless.bak
exit 0
EOF
chmod 0755 ./package/base-files/files/etc/uci-defaults/99_r66s-defaults

echo "===== R66S no-WiFi customization done: MaoFan default, cpufreq, hostname r66s, password007 ====="

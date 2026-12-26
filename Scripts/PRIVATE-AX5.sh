#!/bin/bash
# 红米 AX5 无 WiFi 固件定制脚本
# 由 Scripts/PRIVATE.sh 在 WRT_NAME=AX5 时 source，工作目录为 OpenWrt 源码根目录
set -euo pipefail

echo "===== AX5 no-WiFi customization start ====="

# 1) 从目标默认包中移除 WiFi 驱动、固件与 wpad
if [ -f ./target/linux/qualcommax/Makefile ]; then
	sed -i \
		-e 's/\bwpad-openssl\b//g' \
		-e 's/\bkmod-ath11k\b//g' \
		-e 's/\bkmod-ath11k-ahb\b//g' \
		-e 's/\bkmod-ath11k-pci\b//g' \
		-e 's/\bkmod-ath10k\b//g' \
		./target/linux/qualcommax/Makefile
fi
if [ -f ./target/linux/qualcommax/ipq60xx/target.mk ]; then
	sed -i \
		-e 's/\bath11k-firmware-ipq6018-ddwrt\b//g' \
		-e 's/\bath11k-firmware-ipq6018\b//g' \
		-e 's/\bkmod-nss-wifi-drv\b//g' \
		./target/linux/qualcommax/ipq60xx/target.mk
fi
if [ -f ./target/linux/qualcommax/image/ipq60xx.mk ]; then
	sed -i '/^define Device\/redmi_ax5$/,/^endef$/ s/DEVICE_PACKAGES := ipq-wifi-redmi_ax5/DEVICE_PACKAGES :=/' \
		./target/linux/qualcommax/image/ipq60xx.mk
fi
if [ -f ./target/linux/qualcommax/ipq60xx/base-files/etc/board.d/02_network ]; then
	# 禁止 board.d 生成 /etc/config/wireless
	sed -i 's/^ipq60xx_setup_wlan \$board$/# ipq60xx_setup_wlan $board  # disabled for no-WiFi build/' \
		./target/linux/qualcommax/ipq60xx/base-files/etc/board.d/02_network
fi

# 2) 删除源码树中的 WiFi 驱动/固件/工具包，确保不会被编译进固件
rm -rf ./package/kernel/mac80211 ./package/network/services/hostapd
find ./feeds ./package -type d \( \
	-iname 'ipq-wifi*' -o \
	-iname 'ath11k-firmware*' -o \
	-iname 'ath10k-firmware*' -o \
	-iname 'wireless-regdb' -o \
	-iname 'wifi-scripts' -o \
	-iname 'kmod-nss-wifi-drv' -o \
	-iname 'luci-proto-wifi' \
	\) -prune -exec rm -rf {} + 2>/dev/null || true
# 清理 feeds install 产生的悬空 symlink
find ./package/feeds -xtype l -delete 2>/dev/null || true

# 3) 删除本次要求移除的插件与主题源码
REMOVE_PKGS="luci-app-gecoosac luci-app-homeproxy luci-app-natmapt luci-app-samba4 luci-app-vantage luci-app-vantage-config luci-app-wolultra luci-theme-vantage"
for PKG in $REMOVE_PKGS; do
	rm -rf "./package/$PKG"
	find ./feeds ./package -maxdepth 5 -type d -iname "*$PKG*" -prune -exec rm -rf {} + 2>/dev/null || true
done
find ./package/feeds -xtype l -delete 2>/dev/null || true

# 4) 安装 MaoFan 主题及配套组件（克隆到独立临时目录，避免同名包目录冲突）
rm -rf ./maofan_src
git clone --depth=1 --single-branch --branch main \
	https://github.com/huladabang/luci-theme-maofan.git ./maofan_src
for PKG in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
	rm -rf "./package/$PKG"
	find ./feeds -maxdepth 5 -type d -iname "*$PKG*" -prune -exec rm -rf {} + 2>/dev/null || true
	cp -rf "./maofan_src/packages/$PKG" "./package/$PKG" || exit 1
done
rm -rf ./maofan_src
find ./package/feeds -xtype l -delete 2>/dev/null || true

# 5) 预设 root 密码 password007（MD5 crypt），覆盖设备默认 credentials
SHADOW_FILE="./package/base-files/files/etc/shadow"
if [ -f "$SHADOW_FILE" ]; then
	sed -i 's|^root:[^:]*:|root:$1$ax5owrt$LHCF0cI8oz5zF9LWknuD91:|' "$SHADOW_FILE"
fi

# 6) 首次启动配置：默认主题、主机名、密码、PPPoE WAN、无 WiFi
mkdir -p ./package/base-files/files/etc/uci-defaults
cat > ./package/base-files/files/etc/uci-defaults/99_ax5-defaults <<'EOF'
#!/bin/sh

# MaoFan 默认主题
uci -q set luci.themes.Maofan=/luci-static/maofan
uci -q set luci.main.mediaurlbase='/luci-static/maofan'
uci -q set luci.main.lang='auto'
uci commit luci

# 主机名 AX5
uci -q set system.@system[0].hostname='AX5'
uci commit system

# 系统密码 password007
sed -i 's|^root:[^:]*:|root:$1$ax5owrt$LHCF0cI8oz5zF9LWknuD91:|' /etc/shadow

# WAN 口 PPPoE
uci -q delete network.wan.ipaddr
uci -q delete network.wan.netmask
uci -q delete network.wan.gateway
uci -q delete network.wan.dns
uci -q set network.wan.device='wan'
uci -q set network.wan.proto='pppoe'
uci -q set network.wan.username='19925542100@163.gd'
uci -q set network.wan.password='191712Ab'
uci -q set network.wan.ipv6='auto'
uci commit network

# 无 WiFi：删除任何无线配置
rm -f /etc/config/wireless /etc/config/wireless.bak
exit 0
EOF
chmod 0755 ./package/base-files/files/etc/uci-defaults/99_ax5-defaults

echo "===== AX5 no-WiFi customization done: MaoFan default, password, PPPoE, cpufreq ====="

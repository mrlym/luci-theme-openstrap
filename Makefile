#
# Copyright (C) 2026 Liquidstrap Contributors
#
# This is free software, licensed under the Apache License, Version 2.0.
# Based on luci-theme-footstrap (https://github.com/VizzleTF/luci-theme-footstrap).
#

include $(TOPDIR)/rules.mk

PKG_NAME:=luci-theme-liquidstrap
LUCI_NAME:=luci-theme-liquidstrap
PKG_VERSION:=1.0.7
PKG_RELEASE:=1
PKG_SRC_VERSION:=$(PKG_VERSION)
PKG_PO_VERSION:=$(PKG_VERSION)-r$(PKG_RELEASE)

LUCI_TITLE:=Liquidstrap Theme
LUCI_DEPENDS:=+luci-base
LUCI_PKGARCH:=all
LUCI_MAINTAINER:=Liquidstrap Contributors
LUCI_URL:=https://github.com/mrlym/luci-theme-liquidstrap

LUCI_MINIFY_CSS:=0

PKG_LICENSE:=Apache-2.0
PKG_LICENSE_FILES:=LICENSE

define Package/luci-theme-liquidstrap/conffiles
/etc/config/liquidstrap
endef

define Package/luci-theme-liquidstrap/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] || {
	rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* >/dev/null 2>&1 || true
	set -f
	ubus list 2>/dev/null | grep -qx session && {
		for s in $$(ubus call session list 2>/dev/null | grep -o '"ubus_rpc_session": "[a-f0-9]*"' | cut -d'"' -f4); do
			case "$$s" in *[!0]*) ;; *) continue ;; esac
			ubus call session access "{\"ubus_rpc_session\":\"$$s\",\"scope\":\"uci\",\"object\":\"liquidstrap\",\"function\":\"write\"}" 2>/dev/null | grep -q true && continue
			u=$$(ubus call session get "{\"ubus_rpc_session\":\"$$s\"}" 2>/dev/null | grep -o '"username": *"[^"]*"' | cut -d'"' -f4)
			[ -n "$$u" ] || continue
			perm=$$(uci show rpcd 2>/dev/null | grep -F .username= | while read -r kv; do
				sect=$${kv%%.username=*}
				un=$${kv#*.username=}
				un=$${un#\'}
				un=$${un%\'}
				[ "$$un" = "$$u" ] || continue
				for grp in $$(uci -q get "$$sect.write"); do
					[ "$$grp" = luci-theme-liquidstrap ] && { echo write; break 2; }
				done
				for grp in $$(uci -q get "$$sect.read"); do
					[ "$$grp" = luci-theme-liquidstrap ] && { echo read; break 2; }
				done
			done)
			[ -n "$$perm" ] || continue
			[ "$$perm" = read ] && ubus call session access "{\"ubus_rpc_session\":\"$$s\",\"scope\":\"uci\",\"object\":\"liquidstrap\",\"function\":\"read\"}" 2>/dev/null | grep -q true && continue
			ubus call session destroy "{\"ubus_rpc_session\":\"$$s\"}" >/dev/null 2>&1 || true
		done
	}
}
exit 0
endef

define Package/luci-theme-liquidstrap/postrm
#!/bin/sh
case "$$1" in *upgrade*) exit 0 ;; esac
[ -n "$${IPKG_INSTROOT}" ] || {
	uci -q delete luci.themes.Liquidstrap
	case "$$(uci -q get luci.main.mediaurlbase)" in
		/luci-static/liquidstrap*)
			[ -d /www/luci-static/bootstrap ] && \
			[ -f /usr/share/ucode/luci/template/themes/bootstrap/header.ut ] && \
				uci set luci.main.mediaurlbase=/luci-static/bootstrap ;;
	esac
	uci commit luci
	rm -rf /etc/liquidstrap >/dev/null 2>&1 || true
	rm -f /www/luci-static/liquidstrap/bg /www/luci-static/liquidstrap/fonts
	rmdir /www/luci-static/liquidstrap >/dev/null 2>&1 || true
	rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* >/dev/null 2>&1 || true
}
endef

define Build/Prepare/luci-theme-liquidstrap
	$(CP) $(CURDIR)/LICENSE $(PKG_BUILD_DIR)/
	$(SHELL) $(CURDIR)/build-css.sh $(PKG_BUILD_DIR)/htdocs/luci-static/liquidstrap/cascade.css
	$(SHELL) $(CURDIR)/mangle-tokens.sh \
		$(PKG_BUILD_DIR)/htdocs/luci-static/liquidstrap/cascade.css \
		$(PKG_BUILD_DIR)/htdocs/luci-static/resources $(PKG_BUILD_DIR)/ucode
	# Keep class names unmangled to avoid CSS/JS cache-skew across theme upgrades (costs <0.5 KB gzip).
	$(SHELL) $(CURDIR)/strip-build.sh templates $(PKG_BUILD_DIR)/ucode
	$(SHELL) $(CURDIR)/strip-build.sh shell $(PKG_BUILD_DIR)/root
	$(SHELL) $(CURDIR)/strip-build.sh assets $(PKG_BUILD_DIR)/htdocs/luci-static/liquidstrap
	$(SED) "s#const OS_VERSION *= *'[^']*'#const OS_VERSION = '$(if $(PKG_VERSION),$(PKG_VERSION),$(PKG_SRC_VERSION))'#" \
		$(PKG_BUILD_DIR)/htdocs/luci-static/resources/os-version.js
endef

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature

include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI support for UnlimitedSpace
LUCI_DEPENDS:=+unlimitedspace
LUCI_PKGARCH:=all

PKG_NAME:=luci-app-unlimitedspace
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_MAINTAINER:=UnlimitedSpace Project
PKG_LICENSE:=MIT

LUCI_APPLICATION:=unlimitedspace

include $(TOPDIR)/feeds/luci/luci.mk

define Package/luci-app-unlimitedspace
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=$(LUCI_TITLE)
  DEPENDS:=$(LUCI_DEPENDS)
  PKGARCH:=$(LUCI_PKGARCH)
endef

define Package/luci-app-unlimitedspace/description
  UnlimitedSpace LuCI 界面，支持多网盘管理、WebDAV 服务配置和在线文件浏览。
endef

define Package/luci-app-unlimitedspace/install
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller
	$(INSTALL_DATA) ./luasrc/controller/unlimitedspace.lua \
		$(1)/usr/lib/lua/luci/controller/unlimitedspace.lua

	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/model/cbi/unlimitedspace
	$(INSTALL_DATA) ./luasrc/model/cbi/unlimitedspace/settings.lua \
		$(1)/usr/lib/lua/luci/model/cbi/unlimitedspace/settings.lua
	$(INSTALL_DATA) ./luasrc/model/cbi/unlimitedspace/accounts.lua \
		$(1)/usr/lib/lua/luci/model/cbi/unlimitedspace/accounts.lua

	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/view/unlimitedspace
	$(INSTALL_DATA) ./luasrc/view/unlimitedspace/index.htm \
		$(1)/usr/lib/lua/luci/view/unlimitedspace/index.htm
	$(INSTALL_DATA) ./luasrc/view/unlimitedspace/accounts.htm \
		$(1)/usr/lib/lua/luci/view/unlimitedspace/accounts.htm
	$(INSTALL_DATA) ./luasrc/view/unlimitedspace/settings.htm \
		$(1)/usr/lib/lua/luci/view/unlimitedspace/settings.htm
	$(INSTALL_DATA) ./luasrc/view/unlimitedspace/filebrowser.htm \
		$(1)/usr/lib/lua/luci/view/unlimitedspace/filebrowser.htm
	$(INSTALL_DATA) ./luasrc/view/unlimitedspace/oauth.htm \
		$(1)/usr/lib/lua/luci/view/unlimitedspace/oauth.htm

	$(INSTALL_DIR) $(1)/usr/share/rpcd/acl.d
	$(INSTALL_DATA) ./root/usr/share/rpcd/acl.d/luci-app-unlimitedspace.json \
		$(1)/usr/share/rpcd/acl.d/luci-app-unlimitedspace.json

	$(INSTALL_DIR) $(1)/www/luci-static/unlimitedspace/css
	$(INSTALL_DIR) $(1)/www/luci-static/unlimitedspace/js
	$(INSTALL_DIR) $(1)/www/luci-static/unlimitedspace/img
	$(INSTALL_DATA) ./htdocs/luci-static/unlimitedspace/css/style.css \
		$(1)/www/luci-static/unlimitedspace/css/style.css
	$(INSTALL_DATA) ./htdocs/luci-static/unlimitedspace/js/filebrowser.js \
		$(1)/www/luci-static/unlimitedspace/js/filebrowser.js
	$(INSTALL_DATA) ./htdocs/luci-static/unlimitedspace/js/accounts.js \
		$(1)/www/luci-static/unlimitedspace/js/accounts.js
endef

$(eval $(call BuildPackage,luci-app-unlimitedspace))

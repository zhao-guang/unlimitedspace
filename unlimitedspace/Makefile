include $(TOPDIR)/rules.mk

PKG_NAME:=unlimitedspace
PKG_VERSION:=1.0.0
PKG_RELEASE:=1

PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)
PKG_MAINTAINER:=UnlimitedSpace Project
PKG_LICENSE:=MIT

include $(INCLUDE_DIR)/package.mk

define Package/unlimitedspace
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=File Sharing
  TITLE:=UnlimitedSpace - 网盘聚合 WebDAV 服务
  DEPENDS:=+rclone +bash +curl +ca-bundle
  URL:=https://github.com/your-repo/unlimitedspace
endef

define Package/unlimitedspace/description
  UnlimitedSpace 是一个网盘聚合服务，支持阿里云盘、谷歌网盘、
  微软 OneDrive 等主流网盘，并以 WebDAV 方式统一对外共享。
endef

define Package/unlimitedspace/conffiles
/etc/config/unlimitedspace
/etc/unlimitedspace/rclone.conf
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
endef

define Build/Compile
endef

define Package/unlimitedspace/install
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./files/etc/config/unlimitedspace $(1)/etc/config/unlimitedspace

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/unlimitedspace $(1)/etc/init.d/unlimitedspace

	$(INSTALL_DIR) $(1)/etc/unlimitedspace
	$(INSTALL_DATA) ./files/etc/unlimitedspace/rclone.conf.template \
		$(1)/etc/unlimitedspace/rclone.conf.template

	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) ./files/usr/bin/unlimitedspace $(1)/usr/bin/unlimitedspace

	$(INSTALL_DIR) $(1)/usr/lib/unlimitedspace
	$(INSTALL_BIN) ./files/usr/lib/unlimitedspace/common.sh \
		$(1)/usr/lib/unlimitedspace/common.sh
	$(INSTALL_BIN) ./files/usr/lib/unlimitedspace/alidrive.sh \
		$(1)/usr/lib/unlimitedspace/alidrive.sh
	$(INSTALL_BIN) ./files/usr/lib/unlimitedspace/gdrive.sh \
		$(1)/usr/lib/unlimitedspace/gdrive.sh
	$(INSTALL_BIN) ./files/usr/lib/unlimitedspace/onedrive.sh \
		$(1)/usr/lib/unlimitedspace/onedrive.sh
	$(INSTALL_BIN) ./files/usr/lib/unlimitedspace/webdav.sh \
		$(1)/usr/lib/unlimitedspace/webdav.sh

	$(INSTALL_DIR) $(1)/usr/share/unlimitedspace
	$(INSTALL_DATA) ./files/usr/share/unlimitedspace/oauth_callback.html \
		$(1)/usr/share/unlimitedspace/oauth_callback.html
endef

define Package/unlimitedspace/postinst
#!/bin/sh
# 创建必要目录
mkdir -p /etc/unlimitedspace
mkdir -p /var/log/unlimitedspace
mkdir -p /tmp/unlimitedspace

# 如果 rclone.conf 不存在，从模板创建
if [ ! -f /etc/unlimitedspace/rclone.conf ]; then
    cp /etc/unlimitedspace/rclone.conf.template /etc/unlimitedspace/rclone.conf
    chmod 600 /etc/unlimitedspace/rclone.conf
fi

# 设置合适的权限
chmod 700 /etc/unlimitedspace

exit 0
endef

define Package/unlimitedspace/prerm
#!/bin/sh
/etc/init.d/unlimitedspace stop 2>/dev/null
/etc/init.d/unlimitedspace disable 2>/dev/null
exit 0
endef

$(eval $(call BuildPackage,unlimitedspace))

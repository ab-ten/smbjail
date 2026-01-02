#!/bin/sh
# build.sh - Samba jail を構築するためのラッパスクリプト
# 使い方:
#   sudo sh build.sh

set -eu

# root でなければエラー
if [ "$(id -u)" -ne 0 ]; then
  echo "This script must be run as root." >&2
  exit 1
fi

# 環境設定
JAIL_NAME=smbjail
MAKEJAIL=./Makejail
USERNAME=smbuser
PASSWORD_FILE=/root/smbjail-passwd
SHARE_SRC=/ztank/smbshare
SHARE_NAME=share
PKGCACHE=/home/appjail-pkgcache
JAIL_IPADDR=192.168.1.16
SMB_HOSTS_ALLOW=192.168.1.99

# 環境変数のローカルカスタマイズファイルを読み込む
if [ -f .build.env ]; then
  . .build.env
fi

# PASSWORD_FILE 存在チェック
if [ ! -r "${PASSWORD_FILE}" ]; then
  echo "Password file '${PASSWORD_FILE}' not found or not readable." >&2
  exit 1
fi

# PKGCACHE ディレクトリ作成
install -d -o root -g wheel -m 0755 "${PKGCACHE}"

# smb-template.conf を生成
echo "Generating smb-template.conf..."
cat > .smb-template.conf <<EOF
# pgsql-template.conf
#
# AppJail が生成する jail の共通テンプレート。

exec.start: "/bin/sh /etc/rc"
exec.stop: "/bin/sh /etc/rc.shutdown jail"

mount.devfs

ip4.addr: ${JAIL_IPADDR}

EOF

# smb4.conf を生成
echo "Generating smb4.conf..."
cat > .smb4.conf <<EOF
[global]
	# 基本設定
	workgroup = WORKGROUP
	netbios name = smbjail
	server string = Samba in AppJail (FreeBSD)

	# ネットワーク設定
	interfaces = ${JAIL_IPADDR}
	bind interfaces only = Yes
	hostname lookups = no

	# セキュリティ設定
	security = USER
	map to guest = never
	server signing = mandatory
	hosts allow = ${SMB_HOSTS_ALLOW}
	hosts deny = ALL

	# プロトコル設定
	smb ports = 445
	min protocol = SMB3_11
	disable netbios = yes

	# ログ設定
	log file = /var/log/samba4/log.%m
	max log size = 200

	# プリンタ設定
	load printers = No
	disable spoolss = yes

	# その他
	dns proxy = No

[${SHARE_NAME}]
	path = /srv/samba
	read only = no
	browseable = no
	guest ok = no
	valid users = ${USERNAME}
	create mask = 0600
	directory mask = 0700

EOF

UID=$(id -u "${USERNAME}")
GID=$(id -g "${USERNAME}")

echo "Building jail: ${JAIL_NAME}"
appjail makejail -v \
  -j "${JAIL_NAME}" \
  -f "${MAKEJAIL}" \
  -- \
  --username "${USERNAME}" \
  --uid "${UID}" \
  --gid "${GID}" \
  --share_src "${SHARE_SRC}" \
  --pkgcache "${PKGCACHE}" \
  --password_file "${PASSWORD_FILE}"

echo "Done. You can check status with:"
echo "  appjail status ${JAIL_NAME}"

#!/bin/sh
# Adds the glinet-asn package to Applications > Plug-ins of a GL.iNet router.
#   sh glinet-asn-setup.sh          add (or update) the package source
#   sh glinet-asn-setup.sh remove   remove the package and its source
set -e
FEED=/etc/glinet-asn-feed
FEEDS=/etc/opkg/customfeeds.conf
KEYS=/etc/opkg/keys
KEEP=/etc/sysupgrade.conf

drop() {	# delete lines containing $1 from file $2
	[ -f "$2" ] || return 0
	grep -vF "$1" "$2" > /tmp/glinet-asn.tmp || true
	cat /tmp/glinet-asn.tmp > "$2"
	rm -f /tmp/glinet-asn.tmp
}

[ "$(id -u)" = 0 ] || { echo "Run this as root on the router." >&2; exit 1; }
command -v opkg >/dev/null || { echo "This firmware has no opkg." >&2; exit 1; }

# The key of the previous build is no longer needed.
if [ -s "$FEED/keyid" ]; then rm -f "$KEYS/$(cat "$FEED/keyid")"; fi
drop "$FEED" "$FEEDS"
drop "$FEED" "$KEEP"

if [ "$1" = remove ]; then
	if opkg list-installed glinet-asn | grep -q .; then opkg remove glinet-asn; fi
	rm -rf "$FEED" /var/opkg-lists/glinet_asn /var/opkg-lists/glinet_asn.sig
	echo "glinet-asn and its source are removed."
	exit 0
fi

rm -rf "$FEED"
mkdir -p "$FEED" "$KEYS"
sed '1,/^__ARCHIVE__$/d' "$0" | tar xz -C "$FEED"
cp "$FEED/key.pub" "$KEYS/$(cat "$FEED/keyid")"
echo "src/gz glinet_asn file://$FEED" >> "$FEEDS"
echo "$FEED/" >> "$KEEP"	# keep the source when the firmware is upgraded with settings
echo "Done. In the admin panel open Applications > Plug-ins, press Refresh, find glinet-asn and press Install."
exit 0
__ARCHIVE__

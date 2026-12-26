#!/bin/sh
# Runs inside a container built from a GL.iNet root filesystem.
B=http://127.0.0.1:8095/asn; W=/usr/share/glinet-asn/www/asn; bad=0
ok() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2', want '$3'"; bad=1; fi; }
code() { curl -s -m 40 -o /tmp/body -w '%{http_code}' "$1"; }
mkdir -p /tmp/lock /tmp/run /etc/rc.d /etc/domain_mac_list /tmp/w
cp /t/tests/rc.common.stub /etc/rc.common; chmod 755 /etc/rc.common
# The backend of Applications > Plug-ins, called the way the admin panel calls it.
rpc() {
	j="{\"object\":\"plugins\",\"method\":\"$1\",\"args\":$2}"
	printf "%s" "$j" > /tmp/request
	REQUEST_METHOD=POST REQUEST_URI=/rpc CONTENT_LENGTH=${#j} LD_PRELOAD=/n/online.so /www/cgi-bin/glc < /tmp/request | tail -n 1; echo
}
has() { case $2 in *"$3"*) echo "ok   $1" ;; *) echo "FAIL $1: $2"; bad=1 ;; esac; }
state() { rpc get_list '{"status":4,"search_condition":"glinet-asn","limit":8,"page":1}'; }
refresh() {
	rpc update_repository '{}'; n=0
	while sleep 1; n=$((n+1)); [ $n -lt 90 ]; do rpc get_repository_status '{}' | grep -q '"status": 1' || [ $n -lt 3 ] || break; done
}
# The list is empty for a moment while its database is rebuilt.
listed() { n=0; while l=$(state); n=$((n+1)); [ $n -lt 30 ]; do case $l in *"$1"*) break ;; esac; sleep 1; done; echo "$l"; }
sed -i 's/^src/#src/' /etc/opkg/distfeeds.conf   # no vendor feeds in the test
# The backend looks for the router's overlayfs line in df; pretend that 1 MB of flash is free.
rm -f /bin/df; printf '#!/bin/sh\necho "overlayfs:/overlay 8192 7168 1024 88%% /"\n' > /bin/df; chmod 755 /bin/df
echo "--- Plug-ins page"
echo '/etc/keepme' >> /etc/sysupgrade.conf
sh /t/dist/glinet-asn-setup.sh; ok "setup" $? 0
sh /t/dist/glinet-asn-setup.sh >/dev/null; ok "setup again" $? 0
ok "one source line" "$(grep -c glinet_asn /etc/opkg/customfeeds.conf)" 1
ok "one keep line" "$(grep -c glinet-asn /etc/sysupgrade.conf)" 1
rpc get_config "{}"
mv /etc/opkg/keys/$(cat /etc/glinet-asn-feed/keyid) /tmp/key
refresh; has "without the key the package is not offered" "$(state)" '"packages": []'
mv /tmp/key /etc/opkg/keys/$(cat /etc/glinet-asn-feed/keyid)
refresh; l=$(listed glinet-asn); echo "$l"; has "package offered" "$l" '"name": "glinet-asn"'
opkg uninstall_pkg_total_size glinet-asn
r=$(rpc install_package '{"name":["glinet-asn"]}'); echo "$r"; has "install" "$r" "Subscription URL"
l=$(listed '"status": 1'); echo "$l"; has "shown as installed" "$l" '"status": 1'; has "can be uninstalled" "$l" '"uninstallable": true'
ok "rc.d link" "$(readlink /etc/rc.d/S49glinet-asn)" ../init.d/glinet-asn
sleep 1
ok "one ASN" "$(code $B/62041)" 200; cat /tmp/body
a=$(wc -l < /tmp/body)
ok "mixed list" "$(code $B/AS62041+32934+example.com+10.1.0.0/16+1.2.3.4.txt)" 200
ok "domain present" "$(grep -c '^example.com$' /tmp/body)" 1
ok "network present" "$(grep -c '^10.1.0.0/16$' /tmp/body)" 1
ok "address present" "$(grep -c '^1.2.3.4$' /tmp/body)" 1
[ "$(wc -l < /tmp/body)" -gt $((a+10)) ]; ok "both ASNs merged" $? 0
cp /tmp/body /tmp/plus
for u in AS62041,32934,example.com,10.1.0.0/16,1.2.3.4 AS62041%2C32934%2Cexample.com%2C10.1.0.0/16%2C1.2.3.4; do ok "separator in $u" "$(code $B/$u)" 200; cmp /tmp/plus /tmp/body; ok "same list" $? 0; done
ok "no v6 by default" "$(grep -c : /tmp/body)" 0
ok "v6" "$(code $B/62041,v6)" 200; [ "$(grep -c : /tmp/body)" -gt 0 ]; ok "v6 present" $? 0
for u in "" /abc /0 /4294967296 /62041,bad_domain /62041,1.2.3.0/0 '/62041,$(id)' '/%60id%60' '/62041,..%2f..%2fetc'; do ok "reject $u" "$(code "$B$u")" 400; done
ok "outside path" "$(code http://127.0.0.1:8095/)" 403
e1=$(curl -sD - -o /dev/null $B/62041 | grep -i etag); e2=$(curl -sD - -o /dev/null $B/62041 | grep -i etag); [ -n "$e1" ]; ok "etag present" $? 0; ok "etag stable" "$e1" "$e2"
echo "--- large: AS16509"; t=$(date +%s); ok "AS16509" "$(code $B/16509)" 200; echo "$(($(date +%s)-t)) s, $(wc -l < /tmp/body) networks"
netstat -ltn | grep 8095
echo "--- failures (sources replaced)"
cp $W /tmp/asn.orig
sed -i 's#^IPVERSE=.*#IPVERSE=http://127.0.0.1:9/x#; s#^RIPE=.*#RIPE=http://127.0.0.1:9/x#' $W
ok "down, no cache" "$(code $B/2906)" 502; cat /tmp/body
touch -t 202601010000 /tmp/glinet-asn/62041.v4
ok "down, old copy" "$(code $B/62041)" 200; ok "old copy size" "$(wc -l < /tmp/body)" "$a"
ok "one of two ASNs down" "$(code $B/62041,2906)" 502
echo "--- fallback to RIPE format (mock)"
mkdir -p /tmp/mock; cp /t/tests/ripe-as62041.json /tmp/mock/ok; echo '{"status":"ok","data":{"prefixes":[]}}' > /tmp/mock/empty
uhttpd -f -h /tmp/mock -p 127.0.0.1:8099 & 
sleep 1
sed -i 's#^RIPE=.*#RIPE=http://127.0.0.1:8099/ok#' $W; rm -f /tmp/glinet-asn/62041.*
ok "ripe fallback" "$(code $B/62041)" 200; cat /tmp/body
sed -i 's#^RIPE=.*#RIPE=http://127.0.0.1:8099/empty#' $W; rm -f /tmp/glinet-asn/62041.*
ok "empty ASN alone" "$(code $B/64512)" 200; ok "only a note" "$(cat /tmp/body)" "# AS64512 has no networks"
ok "empty ASN and a domain" "$(code $B/64512,example.com)" 200; ok "domain stays" "$(grep -vc '^#' /tmp/body)" 1
echo "--- empty ASN, real ipverse"
cp /tmp/asn.orig $W; rm -rf /tmp/glinet-asn
ok "empty ASN in a list" "$(code $B/62041,4294967295,example.com)" 200; n=$(grep -vc '^#' /tmp/body)
# ipverse and RIPE list the same ASN differently: compare with the copy used in this answer.
a=$(wc -l < /tmp/glinet-asn/62041.v4); [ "$a" -gt 0 ]; ok "networks downloaded" $? 0; ok "the rest stays" "$n" $((a+1))
ok "empty ASN with v6" "$(code $B/4294967295,62041,v6)" 200; [ "$(grep -c : /tmp/body)" -gt 0 ]; ok "v6 stays" $? 0
sed -i 's#^RIPE=.*#RIPE=http://127.0.0.1:9/x#' $W; rm -rf /tmp/glinet-asn
ok "empty ASN, RIPE down" "$(code $B/62041,4294967295)" 200; a=$(wc -l < /tmp/glinet-asn/62041.v4); [ "$a" -gt 0 ]; ok "networks downloaded again" $? 0; ok "networks stay" "$(grep -vc '^#' /tmp/body)" "$a"
echo 1.1.1.0/24 > /tmp/glinet-asn/4294967295.v4; touch -t 202601010000 /tmp/glinet-asn/4294967295.v4
ok "older copy wins over 404" "$(code $B/62041,4294967295)" 200; ok "copy used" "$(grep -c '^1.1.1.0/24$' /tmp/body)" 1
cp /tmp/asn.orig $W; rm -rf /tmp/glinet-asn
echo "--- the admin panel accepts the URL"
for u in 62041+32934+example.com+10.1.0.0/16+v6 AS62041.txt 62041%2C32934 $(sed -n 's#.*/asn/\([^"]*\)"$#\1#p' /t/package/control/postinst); do lua /t/tests/validator.lua "$B/$u"; ok "accepted: $u" $? 0; done
lua /t/tests/validator.lua "$B/62041,32934"; ok "a comma is rejected (the test really checks)" $? 1
echo "--- GL.iNet importer"
lua /t/tests/importer.lua "$B/62041+32934+example.com"; ok "importer" $? 0
lua /t/tests/importer.lua "$B/62041+32934+example.com+4294967295"; ok "importer, list with an empty ASN" $? 0
lua /t/tests/importer.lua "$B/4294967295"
r=$(rpc remove_package '{"name":"glinet-asn","force":false}'); echo "$r"
ok "nothing left" "$(ls -d /usr/share/glinet-asn /etc/init.d/glinet-asn /etc/rc.d/S49glinet-asn /tmp/glinet-asn 2>/dev/null)" ""
ok "port closed" "$(code $B/62041)" 000
l=$(listed '"status": 0'); echo "$l"; has "offered again after removal" "$l" '"status": 0'
for p in curl jsonfilter uhttpd flock; do has "$p still installed" "$(opkg list-installed $p)" "$p"; done
r=$(rpc install_package '{"name":["glinet-asn"]}'); has "install again" "$r" "Subscription URL"
sleep 2; ok "works again" "$(code $B/62041)" 200
echo "--- remove the source"
sh /t/dist/glinet-asn-setup.sh remove; ok "setup remove" $? 0
ok "no traces" "$(ls -d /etc/glinet-asn-feed /usr/share/glinet-asn /etc/init.d/glinet-asn /var/opkg-lists/glinet_asn* 2>/dev/null; grep -l glinet.asn /etc/opkg/customfeeds.conf /etc/sysupgrade.conf /etc/opkg/keys/*)" ""
ok "foreign keep line kept" "$(grep -c /etc/keepme /etc/sysupgrade.conf)" 1
echo "--- the .ipk alone, as LuCI installs an uploaded package"
cp /t/dist/*.ipk /tmp/upload.ipk; opkg install /tmp/upload.ipk; ok "install from file" $? 0
sleep 2; ok "answers" "$(code $B/62041)" 200
opkg install --force-reinstall /tmp/upload.ipk >/dev/null; ok "install over it" $? 0
sleep 2; ok "answers after that" "$(code $B/62041)" 200
# The firmware's own database sometimes misses the package on the first Refresh.
refresh; l=$(listed '"status": 1'); case $l in *'"status": 1'*) ;; *) echo "NOTE second Refresh needed: $l"; refresh; l=$(listed '"status": 1') ;; esac
has "Plug-ins shows it as installed" "$l" '"status": 1'
rpc remove_package '{"name":"glinet-asn","force":false}'
ok "nothing left after Plug-ins removal" "$(ls -d /usr/share/glinet-asn /etc/init.d/glinet-asn /tmp/glinet-asn 2>/dev/null)" ""
exit $bad

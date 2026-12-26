#!/bin/bash
# Runs tests/run.sh inside the official firmware: firmware.sh mg1300|be3600 (needs root, docker, qemu, clang and lld)
set -euo pipefail
base=https://fw.gl-inet.com/firmware
case $1 in
	mg1300) platform=linux/mipsle target=mipsel-linux-gnu file=mg1300/release/mg1300-4.11.2_release1-1087-1124-1795508495.bin
		sum=f213f9f78e5ccc97ad891fa45e9b6a5d08544ce6361b6f10babc254be7a9e8bf ;;
	be3600) platform=linux/arm64 target=aarch64-linux-gnu file=be3600/release/be3600-4.10.3_release1-1132-1124-1795515056.bin
		sum=99749bd7a7fff779c88c09f011e73eb73ad8738bad6643eebe0e7ad695950252 ;;
	*) echo "usage: $0 mg1300|be3600" >&2; exit 2 ;;
esac
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'umount "$work/mnt" 2>/dev/null || true; rm -rf "$work"' EXIT
curl -fsSL --retry 3 -o "$work/fw.bin" "$base/$file"
echo "$sum  $work/fw.bin" | sha256sum -c -
python3 "$here/tests/carve.py" "$work/fw.bin" "$work/root.sqfs"
mkdir "$work/mnt" "$work/n"
mount -t squashfs -o loop,ro,nodev,nosuid "$work/root.sqfs" "$work/mnt"
tar -C "$work/mnt" --exclude=./dev --exclude=./proc --exclude=./sys -c . | docker import --platform "$platform" - "glinet-$1" >/dev/null
clang --target=$target -fuse-ld=lld -fno-builtin -shared -fPIC -nostdlib -Wl,--hash-style=sysv -o "$work/n/online.so" "$here/tests/online.c"
# /tmp is RAM on the router too
docker run --rm --platform "$platform" --tmpfs /tmp:exec -v "$here:/t:ro" -v "$work/n:/n:ro" "glinet-$1" /bin/sh /t/tests/run.sh

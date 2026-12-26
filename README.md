# glinet-asn

ASN lists for VPN Policy in the stock GL.iNet admin panel. Tested on Mango 2 (GL-MG1300) firmware 4.11.2 and Slate 7 (GL-BE3600) firmware 4.10.3.

The package serves the networks of the ASNs you choose at a local address on the router. The admin panel loads it as a regular Subscription URL and refreshes it automatically once a day, at 03:00.

## Installation

1. Download `glinet-asn-setup.sh` from Releases and run this once on your computer (the password is the same as for the admin panel):

   ```
   ssh root@192.168.8.1 'cat > /tmp/s.sh && sh /tmp/s.sh' < glinet-asn-setup.sh
   ```

   The script puts the package source and its key on the router. Without the key, the firmware silently skips the source, and the admin panel has no way to add a key.
2. Applications → Plug-ins → Refresh → find `glinet-asn` → Install.

To remove it, click Uninstall in the same place. The source stays, so the package can be installed again even without internet access.

To remove the source as well: `ssh root@192.168.8.1 'cat > /tmp/s.sh && sh /tmp/s.sh remove' < glinet-asn-setup.sh`

To update, run the new `glinet-asn-setup.sh`, then uninstall and reinstall the package in Plug-ins.

## Usage

In the tunnel's list, choose Subscription URL and enter:

```
http://127.0.0.1:8095/asn/62041,32934,example.com
```

Up to 64 items, separated by commas: ASNs (`62041` or `AS62041`), domains, IPv4 addresses and networks. Add the item `v6` to include the IPv6 networks of those ASNs as well.

The address is reachable only from the router itself; it does not open in a browser on your computer.

- Networks come from [ipverse](https://github.com/ipverse/as-ip-blocks), with [RIPEstat](https://stat.ripe.net/docs/02.data-api/announced-prefixes.html) as a fallback. They are cached in memory for 6 hours.
- If the sources are unavailable, the previous copy is served. If there is none, the address returns an error and the admin panel keeps the old list: an incomplete list is never served.
- Large ASNs (AS16509 Amazon: more than 5000 networks) use up router memory.

## Building

Run `python3 build.py` (requires the `cryptography` package); the output goes to `dist/`. On GitHub, the build is started by a `v*` tag or manually in Actions: the package is built and tested inside the official firmware of both models, and a tag also creates a Release.

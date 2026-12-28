# glinet-asn

ASN lists for VPN Policy in the stock GL.iNet admin panel. Tested on Mango 2 (GL-MG1300) firmware 4.11.2 and Slate 7 (GL-BE3600) firmware 4.10.3.

The package serves the networks of the ASNs you choose at a local address on the router. The admin panel loads it as a regular Subscription URL and refreshes it automatically once a day, at 03:00.

## Installation

The files are in Releases. There are two ways to install, with the same result.

### With LuCI, no terminal

1. System → Advanced Settings: install LuCI if it is not there yet, and open it.
2. In LuCI: System → Software → Upload Package… → `glinet-asn_…_all.ipk` → Install.

After Refresh, the package appears in the GL.iNet admin panel under Applications → Plug-ins, where you can also uninstall it. To install it again, upload the file again.

### With Plug-ins in the GL.iNet admin panel

Plug-ins is a page in the router's standard admin panel, so LuCI is not needed. It installs packages only from connected sources and cannot upload an `.ipk`, so the source has to be added once over SSH.

1. Run this once on your computer (the password is the same as for the admin panel):

   ```
   ssh root@192.168.8.1 'cat > /tmp/s.sh && sh /tmp/s.sh' < glinet-asn-setup.sh
   ```

   The script puts the package source and its key on the router. Without the key, the firmware silently skips the source. Neither Plug-ins nor the Software page in LuCI can add keys: they only edit `.conf` files.
2. In the GL.iNet admin panel: Applications → Plug-ins → Refresh → find `glinet-asn` → Install.

To remove it, click Uninstall in the same place. The source stays, so the package can be installed again even without internet access.

To remove both the package and the source: `ssh root@192.168.8.1 'cat > /tmp/s.sh && sh /tmp/s.sh remove' < glinet-asn-setup.sh`

### Updating

LuCI: upload the new `.ipk`. Plug-ins: run the new `glinet-asn-setup.sh`, then uninstall and reinstall the package.

## Usage

In the tunnel's list, choose Subscription URL and enter:

```
http://127.0.0.1:8095/asn/62041+32934+example.com
```

Up to 64 items, separated by `+`: ASNs (`62041` or `AS62041`), domains, IPv4 addresses and networks. Add the item `v6` to include the IPv6 networks of those ASNs as well.

Example with an IPv4 address, an IPv4 network and the IPv6 networks of AS62041:

```
http://127.0.0.1:8095/asn/62041+203.0.113.7+198.51.100.0/24+v6
```

Individual IPv6 addresses or networks (for example, `2001:db8::/32`) are not accepted: the plugin returns an error.

All items go into one list and work the same way. If the tunnel is set to use the specified list, both the networks of these ASNs and `example.com` with its subdomains go through the VPN. In Exclude mode it is the other way round: everything on the list bypasses the VPN.

The router handles domains [through its own DNS](https://github.com/kolaqsq/glinet-geo-lists/blob/main/docs/router.md): when a device looks up a domain, the resulting IPs are added to the tunnel's list. As a result:

- If a device bypasses the router's DNS (DoH in the browser, Private DNS on Android), the domain rule does not work. ASN networks are not affected.
- After changing the list, you may need to clear the DNS cache on the device or reconnect it to Wi-Fi.
- Other sites on the same IPs (for example, behind a shared CDN) take the same route.

Commas do not work in place of `+`: the admin panel rejects such a URL with the error `Illegal parameter [-32602]`, and the request never reaches the plugin.

The address is reachable only from the router itself; it does not open in a browser on your computer.

- Networks come from [ipverse](https://github.com/ipverse/as-ip-blocks), with [RIPEstat](https://stat.ripe.net/docs/02.data-api/announced-prefixes.html) as a fallback. They are cached in memory for 6 hours.
- If the sources are unavailable, the previous copy is served. If there is none, the address returns an error and the admin panel keeps the old list: a list with ASNs that failed to download is never served.
- An ASN without networks is skipped and the rest of the list works. The skip is shown in the router log and in a `# AS… has no networks` line at the top of the list.
- Large ASNs (AS16509 Amazon: more than 5000 networks) use up router memory.

## Building

Run `python3 build.py` (requires the `cryptography` package); the output goes to `dist/`. On GitHub, the build is started by a `v*` tag or manually in Actions: the package is built and tested inside the official firmware of both models, and a tag also creates a Release.

## License

[MIT](LICENSE)

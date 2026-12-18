# VenusOS-TailscaleUI

A gui-v2 page for the Tailscale VPN on Venus OS: **Settings > Integrations > UI Plugins > Tailscale**.

Tailscale itself runs in [TailscaleGX](https://github.com/kwindrem/TailscaleGX) by kwindrem, whose
own settings page exists only in the old GUI (GUI v1). This package adds the same page to gui-v2,
on the GX display and in the remote console. It does not change TailscaleGX: the page only shows
and edits the D-Bus values TailscaleGX publishes.

## What the page shows

- **Remote access via Tailscale**: on/off (asks before turning off)
- **Status**: the TailscaleGX state in plain words, with a hint when something is wrong
- **Log in to Tailscale**: while the GX device waits for a login, a QR code to scan with a phone
  (a link in the remote console)
- **This GX device**, once connected: host name, IPv4 and IPv6 addresses, tailnet, login server
  (when not Tailscale's), key expiry, active connections, and **Log out of the tailnet**
  (asks first)
- **Tailscale client**: installed version, available update, **Update the client** (asks first:
  remote access stops for about a minute), **Automatic updates**
- **Settings**: exit node, custom arguments for `tailscale up`, login server (Headscale...),
  auth key

English and French.

| D-Bus | Paths |
|---|---|
| `com.victronenergy.tailscaleGX` | `/State`, `/Ip1`, `/Ip2`, `/HostName`, `/TailnetName`, `/KeyExpiry`, `/LoginLink`, `/LoginServerUrl`, `/ActiveConnections`, `/TailscaleClientVersion`, `/TailscaleAvailableVersion`, `/GuiCommand` (`logout`, `clientUpdate`) |
| `com.victronenergy.settings` | `/Settings/Services/Tailscale/{Enabled,AutoUpdateClient,CustomArguments,LoginServer,AuthKey}` |

Writing a setting or pressing a button needs the **User & Installer** access level, as in
TailscaleGX's own page. Showing the QR code needs none.

## Requirements

- Venus OS v3.85 or v3.86 (gui-v2 1.3.22 to 1.4.2). gui-v2 1.4.3 has a new plugin API: it skips this
  plugin until the page is ported.
- SetupHelper, and TailscaleGX **installed** (`packageDependencies`).

## Install

With SetupHelper's package manager: add the package `VenusOS-TailscaleUI`, GitHub user
`florent1080`, branch or tag `latest`. Or by hand:

```
cd /data && wget -qO - https://github.com/florent1080/VenusOS-TailscaleUI/archive/latest.tar.gz | tar -xzf -
mv VenusOS-TailscaleUI-latest VenusOS-TailscaleUI
/data/VenusOS-TailscaleUI/setup install auto
```

The page appears at once under Settings > Integrations > UI Plugins (gui-v2 goes back to its main
page while loading it). Uninstalling removes the page only.

## Remote console

The remote console (VRM or browser) gets the plugin over MQTT, when its connection becomes ready.
On a slow link (4G) gui-v2 may give up waiting for the plugin list and not show the page: reload
the remote console. The GX display reads the plugin from disk and always shows it.

## Building the plugin

`gui-v2/Tailscale.json` is built from `gui-v2/Tailscale/` (QML page and translations) by
`gui-v2/build.py`, with gui-v2's plugin compiler and Qt's lupdate, lrelease and rcc (for example
from `pip install PySide6-Essentials`):

```
python gui-v2/build.py --compiler <path>/gui-v2-plugin-compiler.py --qt-bin <PySide6 directory>
```

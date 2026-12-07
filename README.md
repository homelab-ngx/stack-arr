# stack-arr

[Sonarr](https://sonarr.tv), [Radarr](https://radarr.video),
[Prowlarr](https://prowlarr.com), [Seerr](https://seerr.dev) and
[Maintainerr](https://github.com/Maintainerr/Maintainerr) with
[qBittorrent](https://www.qbittorrent.org) behind a WireGuard VPN, as a
stack for [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx). [qui](https://github.com/autobrr/qui) is the web UI for
qBittorrent.

Everything is built from nixpkgs. Sonarr, Radarr, Prowlarr and Seerr keep
their data in the stack's own PostgreSQL. Maintainerr supports only SQLite,
so it keeps its database in `/var/lib/maintainerr`.

## The VPN

qBittorrent runs in a network namespace whose only way out is the WireGuard
tunnel. When the tunnel is down, qBittorrent has no network. The other apps
use the stack's normal network.

The tunnel's settings are the `VPN_*` variables. Copy them from the
WireGuard config your VPN provider gives you.

With `VPN_NATPMP_GATEWAY` set, the stack asks the provider for a forwarded
port every 45 seconds and sets it as qBittorrent's listening port. Four
failed requests in a row rebuild the tunnel and restart qBittorrent. Without
the variable there is no port forwarding.

## Seerr

Seerr takes media requests from the users of your Plex, Jellyfin or Emby
server and sends them to Sonarr and Radarr. It runs in the same stack, so it
reaches them at `localhost`: Sonarr on port 8989, Radarr on port 7878. Each
app's API key is under Settings > General.

The player runs in a stack of its own, which Seerr reaches only through a
link. Link the two stacks with `homelab stacks link add <this stack> <player
stack>`, or on the stack's page. The player's stack name is then its
hostname. With [stack-plex-jellyfin](https://github.com/homelab-ngx/stack-plex-jellyfin)
installed as `players`, Plex is `players` port 32400 and Jellyfin is
`players` port 8096.

People sign in to Seerr with their Plex, Jellyfin or Emby account, and the
first one to sign in becomes its admin. Seerr 3.5 has no OIDC sign-in, so the
stack has no variables for one.

## Maintainerr

Maintainerr removes media by rules you write, such as movies nobody has
watched in a year. A rule fills a collection, which shows in Plex or
Jellyfin. After the number of days you set on the collection, Maintainerr
runs its action on each item: delete or unmonitor it in Sonarr or Radarr,
or delete it from the player. It can also clear the item's request in Seerr,
so it can be requested again. The stack comes with no rules, so nothing is
removed until you write one.

It reaches the player the way Seerr does, through the link to the player's
stack: `players` port 32400 for Plex, `players` port 8096 for Jellyfin. It
reaches Sonarr, Radarr and Seerr at `localhost`, on ports 8989, 7878 and
5055. Each API key is under Settings > General in that app.

The stack does not mount the media folder in Maintainerr, so its cleanup of
leftover folders on disk finds nothing. Files are removed by Sonarr, Radarr
or the player.

Maintainerr has no login and no OIDC sign-in. Anyone who can open
`https://maintainerr.<your domain>` can change its rules and delete media.

## Getting started

1. Add the stack: `homelab stacks add github:homelab-ngx/stack-arr`, or Add
   stack on the dashboard's Stacks page.
2. On the stack's page, set `MEDIA_DIR` to your media folder. Every app
   writes to it through the folder's group, so the group needs write access.
3. Fill in the `VPN_*` variables and `QUI_SESSION_SECRET`.
4. Approve the grants and start the stack.
5. Open `https://qui.<your domain>` and create the account. The qBittorrent
   instance is already added.
6. Open Prowlarr, Sonarr and Radarr at their routes and connect them to each
   other and to qBittorrent at `10.200.0.2`, port 8080.
7. Link the stack to your player's stack, open `https://seerr.<your domain>`
   and follow its setup.
8. Open `https://maintainerr.<your domain>` and add the player, Sonarr,
   Radarr and Seerr under Settings.

qBittorrent saves to `qbittorrent/` in the media folder. Its web UI answers
only inside the stack, without a login. Sonarr, Radarr and Prowlarr ask for
no login from your private network.

<!-- manifest:start -->
<!-- Made from homelab-stack.json. Change the manifest, not these lines. -->

## Grants

You approve each of these before the stack starts.

- Route: `sonarr.<your domain>` to port 8989 in the stack.
- Route: `radarr.<your domain>` to port 7878 in the stack.
- Route: `prowlarr.<your domain>` to port 9696 in the stack.
- Route: `qui.<your domain>` to port 7476 in the stack.
- Route: `seerr.<your domain>` to port 5055 in the stack.
- Route: `maintainerr.<your domain>` to port 6246 in the stack.
- Storage: the folder in `MEDIA_DIR`, at `/pool/media` in the stack, read-write.

## Variables

| Name | Kind | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `MEDIA_DIR` | path | yes |  | The media tree: the TV and movie libraries and qBittorrent's downloads (qbittorrent/ in it). Its group becomes the stack's media group, which every app uses. |
| `VPN_PRIVATE_KEY` | secret | yes |  | The WireGuard private key from your VPN provider's config (its PrivateKey line). |
| `VPN_ADDRESS` | env | yes |  | The tunnel address from the provider's config (Address), such as 10.2.0.2/32. |
| `VPN_DNS` | env | yes |  | The DNS server inside the tunnel (DNS in the provider's config), such as 10.2.0.1. |
| `VPN_PEER_PUBLIC_KEY` | env | yes |  | The server's public key (PublicKey under [Peer]). |
| `VPN_ENDPOINT` | env | yes |  | The server's address and port (Endpoint under [Peer]), such as 203.0.113.7:51820. |
| `VPN_NATPMP_GATEWAY` | env | no |  | For a provider with NAT-PMP port forwarding (ProtonVPN: 10.2.0.1): the gateway to ask. The forwarded port is given to qBittorrent. Unset: no port forwarding. |
| `QUI_SESSION_SECRET` | secret | yes |  | Signs qui's sessions. Any random string, such as one from openssl rand -hex 32. |

## Backup

The stack recommends these folders. None is backed up until you add it to a backup.

- Database dumps: `/var/backup/postgresql` in the stack.
- Sonarr settings: `/var/lib/sonarr` in the stack.
  - Without `/MediaCover/**`. Cover images. They download again.
  - Without `/Backups/**`. The app's own backups. The database dumps cover them.
  - Without `/logs/**`. Log files.
  - Without `/logs.db*`. The log database.
  - Without `/.cache/**`. Temporary files.
  - Without `/Sentry/**`. Crash reports.
  - Without `/*.db`. A SQLite database from before Postgres. The database dumps hold the current data.
- Radarr settings: `/var/lib/radarr` in the stack.
  - Without `/MediaCover/**`. Cover images. They download again.
  - Without `/Backups/**`. The app's own backups. The database dumps cover them.
  - Without `/logs/**`. Log files.
  - Without `/logs.db*`. The log database.
  - Without `/.cache/**`. Temporary files.
  - Without `/Sentry/**`. Crash reports.
  - Without `/*.db`. A SQLite database from before Postgres. The database dumps hold the current data.
- Prowlarr settings: `/var/lib/prowlarr` in the stack.
  - Without `/MediaCover/**`. Cover images. They download again.
  - Without `/Backups/**`. The app's own backups. The database dumps cover them.
  - Without `/logs/**`. Log files.
  - Without `/logs.db*`. The log database.
  - Without `/.cache/**`. Temporary files.
  - Without `/Sentry/**`. Crash reports.
  - Without `/*.db`. A SQLite database from before Postgres. The database dumps hold the current data.
  - Without `/Definitions/**`. Indexer definitions. They download again.
- qBittorrent settings: `/var/lib/qbittorrent` in the stack.
  - Without `/qBittorrent/cache/**`. Temporary files.
- qui settings: `/var/lib/qui` in the stack.
  - Without `/tracker-icons/**`. Tracker icons. They download again.
- Seerr settings: `/var/lib/seerr` in the stack.
  - Without `/logs/**`. Log files.
  - Without `/cache/**`. Cached images and lists. They download again.
- Maintainerr database copy: `/var/backup/maintainerr` in the stack.
- Maintainerr settings: `/var/lib/maintainerr` in the stack.
  - Without `/maintainerr.sqlite*`. The live database. The database copy covers it.
  - Without `/logs/**`. Log files.
  - Without `/ui/**`. The web app, copied from the package at every start.

A backup run starts `postgresqlBackup.service` in the stack and waits for it before it copies.

## Health

An update is kept when all of this holds, and rolled back when it does not.

- `sonarr.service` is active.
- `radarr.service` is active.
- `prowlarr.service` is active.
- `postgresql.service` is active.
- `vpn.service` is active.
- `qbittorrent.service` is active.
- `qui.service` is active.
- `seerr.service` is active.
- `maintainerr.service` is active.

Manifest version 13, built with nixpkgs `nixos-unstable`. Runs on [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

<!-- manifest:end -->

## License

MIT, see [LICENSE](LICENSE).

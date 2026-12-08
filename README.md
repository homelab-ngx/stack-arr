# stack-arr

[Sonarr](https://sonarr.tv), [Radarr](https://radarr.video),
[Lidarr](https://lidarr.audio), [Prowlarr](https://prowlarr.com),
[Bazarr](https://www.bazarr.media), [SABnzbd](https://sabnzbd.org),
[Seerr](https://seerr.dev) and
[Maintainerr](https://github.com/Maintainerr/Maintainerr), as a stack for
[homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

Everything is built from nixpkgs. Sonarr, Radarr, Lidarr, Prowlarr, Bazarr
and Seerr keep their data in the stack's own PostgreSQL. Maintainerr supports only SQLite,
so it keeps its database in `/var/lib/maintainerr`.

## The download clients

The BitTorrent clients run in
[stack-torrent](https://github.com/homelab-ngx/stack-torrent), behind its
WireGuard VPN. This stack reaches them through a link: link the two stacks
with `homelab stacks link add <this stack> <torrent stack>`, or on the
stack's page. The torrent stack's name is then its hostname. Installed as
`torrent`, qBittorrent is `torrent` port 8080.

Set `MEDIA_DIR` in both stacks to the same folder. Both mount it at
`/pool/media`, so a client's download path is the same here and imports
hardlink instead of copying.

Versions of this stack before stack-torrent ran qBittorrent, qui and the
VPN themselves. stack-torrent's README has the steps to move them.

## SABnzbd

SABnzbd downloads from Usenet. It needs an account with a Usenet provider:
add the provider's server in the wizard it opens the first time, or later
under Config > Servers. The stack adds no server.

On a new install it downloads to `sabnzbd/incomplete` in the media folder
and moves finished jobs to `sabnzbd/complete`, with group write, so Sonarr,
Radarr and Lidarr import them with a hardlink. Add it in each of them under
Settings > Download Clients as SABnzbd at `localhost` port 8080, with the API
key from SABnzbd's Config > General.

Before each start the stack sets SABnzbd's address and port to `0.0.0.0` and
8080, and adds `sabnzbd.<your domain>` and the stack's name to its host
whitelist. A change to the address or port in Config > General is undone at
the next start. Every other setting stays as you set it.

SABnzbd has no login at the start and no OIDC sign-in. Anyone who can open
`https://sabnzbd.<your domain>` can change it. A user name and password can
be set under Config > General.

### A VPN for SABnzbd

SABnzbd runs with no VPN. With SSL on for the server, which most providers
take on port 563, your internet provider sees that you connect to the Usenet
provider but not what you download. stack-torrent's WireGuard tunnel carries
only that stack's own clients, since a stack can't send its traffic through
another stack.

If your VPN provider offers a SOCKS5 proxy, SABnzbd can use it: set it under
Config > General > SOCKS5 Proxy, such as
`socks5://user:password@proxy.example.com:1080`. SABnzbd then makes all its
outgoing connections through the proxy.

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

## Lidarr

Lidarr is Sonarr for music. It follows the artists you add, finds their
albums through Prowlarr, sends them to the download client and imports the
files into your music folder.

The music folder must be inside `MEDIA_DIR`, since that is the only folder
the stack mounts. A folder `music` in it is `/pool/media/music` in Lidarr. Add
it under Settings > Media Management > Root Folders. Lidarr renames the files
it imports only when Rename Tracks is on, on the same page; it is off at the
start.

To give Lidarr the indexers, add it in Prowlarr under Settings > Apps, with
`http://localhost:8686` as the Lidarr server, `http://localhost:9696` as the
Prowlarr server and Lidarr's API key from its Settings > General. Prowlarr
then adds its music indexers to Lidarr. Add the download client in Lidarr
under Settings > Download Clients, such as qBittorrent at `torrent` port
8080.

## Bazarr

Bazarr finds subtitles for the shows in Sonarr and the movies in Radarr and
saves each one next to its video. Under Settings, turn on Sonarr and Radarr
and give each one `localhost`, its port (8989 for Sonarr, 7878 for Radarr)
and its API key from Settings > General in that app. Both see the media
folder at the same path as Bazarr, so no path mappings are needed. Then add
the languages you want under Settings > Languages, and the subtitle sites
under Settings > Providers. Bazarr searches nothing until both are set.

Bazarr has no login at the start and no OIDC sign-in. Anyone who can open
`https://bazarr.<your domain>` can change it. A user name and password can be
set under Settings > General > Security.

## Getting started

1. Add the stack: `homelab stacks add github:homelab-ngx/stack-arr`, or Add
   stack on the dashboard's Stacks page.
2. On the stack's page, set `MEDIA_DIR` to your media folder. Every app
   writes to it through the folder's group, so the group needs write access.
3. Approve the grants and start the stack.
4. Install stack-torrent with the same media folder, and link this stack to
   it.
5. Open Prowlarr, Sonarr, Radarr and Lidarr at their routes and connect them
   to each other and to the download client, such as qBittorrent at
   `torrent` port 8080. Give Lidarr its music folder.
6. For Usenet, open `https://sabnzbd.<your domain>`, add your provider's
   server, and add SABnzbd as a download client in Sonarr, Radarr and
   Lidarr.
7. Open `https://bazarr.<your domain>`, connect it to Sonarr and Radarr, and
   choose its languages and providers.
8. Link the stack to your player's stack, open `https://seerr.<your domain>`
   and follow its setup.
9. Open `https://maintainerr.<your domain>` and add the player, Sonarr,
   Radarr and Seerr under Settings.

Sonarr, Radarr, Lidarr and Prowlarr ask for no login from your private
network.

<!-- manifest:start -->
<!-- Made from homelab-stack.json. Change the manifest, not these lines. -->

The arr apps for TV, movies and music, with indexers, subtitles, requests and Usenet.

## Services

- [Sonarr](https://sonarr.tv) (`sonarr.service`): Smart PVR for newsgroup and bittorrent users.
- [Radarr](https://radarr.video) (`radarr.service`): Movie organizer and manager for Usenet and torrent users.
- [Lidarr](https://lidarr.audio) (`lidarr.service`): Music collection manager for Usenet and BitTorrent users.
- [Prowlarr](https://prowlarr.com) (`prowlarr.service`): Indexer manager and proxy for torrent trackers and Usenet indexers.
- [PostgreSQL](https://www.postgresql.org) (`postgresql.service`)
- [Seerr](https://seerr.dev) (`seerr.service`): Media request and discovery manager for Jellyfin, Plex and Emby.
- [Maintainerr](https://maintainerr.info) (`maintainerr.service`): Media library maintenance tool for Plex, Jellyfin and Emby.
- [Bazarr](https://www.bazarr.media) (`bazarr.service`): Companion to Sonarr and Radarr that manages and downloads subtitles.
- [SABnzbd](https://sabnzbd.org) (`sabnzbd.service`): Automated Usenet download tool.

## Grants

You approve each of these before the stack starts.

- Route: `sonarr.<your domain>` to port 8989 in the stack.
- Route: `radarr.<your domain>` to port 7878 in the stack.
- Route: `lidarr.<your domain>` to port 8686 in the stack.
- Route: `prowlarr.<your domain>` to port 9696 in the stack.
- Route: `seerr.<your domain>` to port 5055 in the stack.
- Route: `maintainerr.<your domain>` to port 6246 in the stack.
- Route: `bazarr.<your domain>` to port 6767 in the stack.
- Route: `sabnzbd.<your domain>` to port 8080 in the stack.
- Storage: the folder in `MEDIA_DIR`, at `/pool/media` in the stack, read-write.

## Variables

| Name | Kind | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `MEDIA_DIR` | path | yes |  | The media tree: the TV and movie libraries and the BitTorrent clients' downloads. Mount the same folder in the clients' stack, so imports hardlink. Its group becomes the stack's media group, which every app uses. |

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
- Lidarr settings: `/var/lib/lidarr` in the stack.
  - Without `/MediaCover/**`. Cover images. They download again.
  - Without `/Backups/**`. The app's own backups. The database dumps cover them.
  - Without `/logs/**`. Log files.
  - Without `/logs.db*`. The log database.
  - Without `/.cache/**`. Temporary files.
  - Without `/Sentry/**`. Crash reports.
- Prowlarr settings: `/var/lib/prowlarr` in the stack.
  - Without `/MediaCover/**`. Cover images. They download again.
  - Without `/Backups/**`. The app's own backups. The database dumps cover them.
  - Without `/logs/**`. Log files.
  - Without `/logs.db*`. The log database.
  - Without `/.cache/**`. Temporary files.
  - Without `/Sentry/**`. Crash reports.
  - Without `/*.db`. A SQLite database from before Postgres. The database dumps hold the current data.
  - Without `/Definitions/**`. Indexer definitions. They download again.
- Seerr settings: `/var/lib/seerr` in the stack.
  - Without `/logs/**`. Log files.
  - Without `/cache/**`. Cached images and lists. They download again.
- Maintainerr database copy: `/var/backup/maintainerr` in the stack.
- Maintainerr settings: `/var/lib/maintainerr` in the stack.
  - Without `/maintainerr.sqlite*`. The live database. The database copy covers it.
  - Without `/logs/**`. Log files.
  - Without `/ui/**`. The web app, copied from the package at every start.
- Bazarr settings: `/var/lib/bazarr` in the stack.
  - Without `/log/**`. Log files.
  - Without `/backup/**`. The app's own backups. The database dumps cover them.
  - Without `/cache/**`. Cached provider answers. They download again.
- SABnzbd settings: `/var/lib/sabnzbd` in the stack.
  - Without `/logs/**`. Log files.
  - Without `/admin/**`. The queue and the download history.

A backup run starts `postgresqlBackup.service` in the stack and waits for it before it copies.

## Health

An update is kept when all of this holds, and rolled back when it does not.

- `sonarr.service` is active.
- `radarr.service` is active.
- `lidarr.service` is active.
- `prowlarr.service` is active.
- `postgresql.service` is active.
- `seerr.service` is active.
- `maintainerr.service` is active.
- `bazarr.service` is active.
- `sabnzbd.service` is active.

Manifest version 1.1, built with nixpkgs `nixos-unstable`. Runs on [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

<!-- manifest:end -->

## License

MIT, see [LICENSE](LICENSE).

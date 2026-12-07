{ lib, pkgs, ... }:

# Sonarr, Radarr, Lidarr and Prowlarr on the stack's own Postgres. Everything under
# the media folder is the media group's: the homelab daemon's host module
# gives that group the folder's gid and opens the routes' ports. The
# BitTorrent clients are in a stack of their own (stack-torrent), reached
# through a link.

let
  arrs = [
    "sonarr"
    "radarr"
    "lidarr"
    "prowlarr"
  ];
  # Each app on Postgres through the local socket as its own user (peer
  # authentication, no password). The apps take the client's address from
  # X-Forwarded-For only from a trusted proxy and otherwise ask for a login:
  # Caddy reaches this stack from its gateway (HOMELAB_GATEWAY). A request
  # from the LAN counts as local and needs no login.
  settings = name: {
    auth.required = "DisabledForLocalAddresses";
    postgres = {
      host = "/run/postgresql";
      port = 5432;
      user = name;
      maindb = "${name}-main";
      logdb = "${name}-log";
    };
  };

  # Trust only this stack's gateway (/32), read at start from HOMELAB_GATEWAY.
  # If HOMELAB_GATEWAY is missing or empty (a core older than it), fall back
  # to 10.99.0.0/16 so updating the stack on an older core does not lock Caddy
  # out. Links only ship in a core that already sends HOMELAB_GATEWAY.
  gatewayCidr = ''
    cidr="''${HOMELAB_GATEWAY:+''${HOMELAB_GATEWAY}/32}"
    : "''${cidr:=10.99.0.0/16}"
  '';
  trustedNetworksEnv = "/run/arr-trusted-networks/env";
in
{
  users.groups.media = { };

  # The nixpkgs servarr modules pass settings as build-time env vars, so
  # trustedNetworks is written to an env file at start instead.
  systemd.services.arr-trusted-networks = {
    description = "Write trusted proxy network for the arrs";
    before = map (n: "${n}.service") arrs;
    requiredBy = map (n: "${n}.service") arrs;
    serviceConfig = {
      Type = "oneshot";
      RuntimeDirectory = "arr-trusted-networks";
      RuntimeDirectoryPreserve = true;
    };
    script = ''
      set -eu
      ${gatewayCidr}
      {
        ${lib.concatMapStrings (name: ''
          printf '%s__SERVER__TRUSTEDNETWORKS=%s\n' ${lib.toUpper name} "$cidr"
        '') arrs}
      } > ${trustedNetworksEnv}.tmp
      mv ${trustedNetworksEnv}.tmp ${trustedNetworksEnv}
    '';
  };

  services.sonarr = {
    enable = true;
    dataDir = "/var/lib/sonarr";
    environmentFiles = [ trustedNetworksEnv ];
    # nixpkgs ships Sonarr v5, which upstream releases on its develop branch.
    # Left on main, Sonarr's servers tell v5 to switch. nixpkgs still does the
    # updating: the module turns Sonarr's own updater off.
    settings = lib.recursiveUpdate (settings "sonarr") { update.branch = "develop"; };
  };
  services.radarr = {
    enable = true;
    dataDir = "/var/lib/radarr";
    environmentFiles = [ trustedNetworksEnv ];
    settings = settings "radarr";
  };
  services.lidarr = {
    enable = true;
    dataDir = "/var/lib/lidarr";
    environmentFiles = [ trustedNetworksEnv ];
    settings = settings "lidarr";
  };
  services.prowlarr = {
    enable = true;
    environmentFiles = [ trustedNetworksEnv ];
    settings = settings "prowlarr";
  };
  users.users.sonarr.extraGroups = [ "media" ];
  users.users.radarr.extraGroups = [ "media" ];
  users.users.lidarr.extraGroups = [ "media" ];

  # Upstream runs Prowlarr as a DynamicUser; Postgres peer authentication
  # wants a user that exists.
  users.users.prowlarr = {
    isSystemUser = true;
    group = "prowlarr";
    home = "/var/lib/prowlarr";
    extraGroups = [ "media" ];
  };
  users.groups.prowlarr = { };
  systemd.services.prowlarr.serviceConfig = {
    DynamicUser = lib.mkForce false;
    User = "prowlarr";
    Group = "prowlarr";
  };

  # ── Postgres ────────────────────────────────────────────────────────────
  # Pinned: a new major version needs a dump and restore.
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_17;
    ensureUsers = map (name: { inherit name; }) arrs;
  };
  # Each app's two databases, owned by the app; made once, kept after. The
  # roles come from ensureUsers, which postgresql-setup creates.
  systemd.services.arr-databases = {
    description = "Create the arrs' databases";
    after = [ "postgresql-setup.service" ];
    requires = [ "postgresql-setup.service" ];
    before = map (n: "${n}.service") arrs;
    requiredBy = map (n: "${n}.service") arrs;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "postgres";
    };
    script = lib.concatMapStrings (
      name:
      lib.concatMapStrings (db: ''
        ${pkgs.postgresql_17}/bin/psql -tAc "SELECT 1 FROM pg_database WHERE datname = '${db}'" | grep -q 1 ||
          ${pkgs.postgresql_17}/bin/psql -c 'CREATE DATABASE "${db}" OWNER "${name}"'
      '') [ "${name}-main" "${name}-log" ]
    ) arrs;
  };
  # A dump next to the database: it restores where a copy of a running
  # Postgres data directory may not. The manifest names the dump unit as the
  # backup's prepare step, so a backup run takes a fresh dump first.
  services.postgresqlBackup = {
    enable = true;
    backupAll = true;
    location = "/var/backup/postgresql";
    compression = "zstd";
    startAt = "*-*-* 03:30:00";
  };
}

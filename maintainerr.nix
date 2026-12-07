{ pkgs, ... }:

# Maintainerr, rules that clean up media in Plex or Jellyfin, from nixpkgs.
# nixpkgs has the package but no module. It keeps its settings, rules and
# collections in SQLite in its data folder; Postgres is not an option.
# It reaches Sonarr, Radarr and Seerr in this stack at localhost, and a player
# in another stack through a link to that stack.

let
  port = 6246;
  dataDir = "/var/lib/maintainerr";
  copyDir = "/var/backup/maintainerr";

  # A copy of the database, made with SQLite's backup API, so a backup never
  # holds it caught halfway through a write.
  copyDb = pkgs.writeShellScript "maintainerr-copy-db" ''
    set -eu
    install -d -m 0700 ${copyDir}
    db=${dataDir}/maintainerr.sqlite
    if [ ! -f "$db" ]; then
      echo "no database yet"
      exit 0
    fi
    rm -f ${copyDir}/maintainerr.sqlite.new
    ${pkgs.sqlite}/bin/sqlite3 "$db" ".backup '${copyDir}/maintainerr.sqlite.new'"
    mv ${copyDir}/maintainerr.sqlite.new ${copyDir}/maintainerr.sqlite
  '';
in
{
  users.users.maintainerr = {
    isSystemUser = true;
    group = "maintainerr";
    home = dataDir;
  };
  users.groups.maintainerr = { };

  systemd.services.maintainerr = {
    description = "Maintainerr";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    environment = {
      DATA_DIR = dataDir;
      UI_HOSTNAME = "0.0.0.0";
      UI_PORT = toString port;
    };
    serviceConfig = {
      User = "maintainerr";
      Group = "maintainerr";
      StateDirectory = "maintainerr";
      StateDirectoryMode = "0750";
      ExecStart = "${pkgs.maintainerr}/bin/maintainerr";
      Restart = "on-failure";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    };
  };

  # The stack's backup prepare unit is postgresqlBackup.service, and a
  # manifest names one. It copies Maintainerr's database after the dumps.
  systemd.services.postgresqlBackup.serviceConfig.ExecStartPost = [ "+${copyDb}" ];
}

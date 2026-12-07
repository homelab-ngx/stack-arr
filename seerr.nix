{ lib, ... }:

# Seerr, media requests for Plex, Jellyfin and Emby, on the stack's Postgres.
# It reaches Sonarr and Radarr in this stack at localhost, and a player in
# another stack through a link to that stack.

{
  services.seerr = {
    enable = true;
    port = 5055;
    configDir = "/var/lib/seerr";
    stateRevision = 1;
  };

  # Postgres peer authentication wants a user that exists, so not the
  # module's DynamicUser.
  users.users.seerr = {
    isSystemUser = true;
    group = "seerr";
    home = "/var/lib/seerr";
  };
  users.groups.seerr = { };

  services.postgresql = {
    ensureDatabases = [ "seerr" ];
    ensureUsers = [
      {
        name = "seerr";
        ensureDBOwnership = true;
      }
    ];
  };

  systemd.services.seerr = {
    after = [ "postgresql-setup.service" ];
    requires = [ "postgresql-setup.service" ];
    environment = {
      DB_TYPE = "postgres";
      DB_SOCKET_PATH = "/run/postgresql";
      DB_USER = "seerr";
      DB_NAME = "seerr";
    };
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = "seerr";
      Group = "seerr";
    };
  };
}

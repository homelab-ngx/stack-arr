{ ... }:

# Bazarr, subtitles for the shows and movies in Sonarr and Radarr, on the
# stack's Postgres. It reaches them in this stack at localhost and writes
# each subtitle next to its video in the media folder, as the media group.

{
  services.bazarr = {
    enable = true;
    dataDir = "/var/lib/bazarr";
    settings = {
      general.port = 6767;
      postgresql = {
        enabled = true;
        host = "/run/postgresql";
        port = 5432;
        database = "bazarr";
        username = "bazarr";
      };
    };
  };
  users.users.bazarr.extraGroups = [ "media" ];

  services.postgresql = {
    ensureDatabases = [ "bazarr" ];
    ensureUsers = [
      {
        name = "bazarr";
        ensureDBOwnership = true;
      }
    ];
  };

  systemd.services.bazarr = {
    after = [ "postgresql-setup.service" ];
    requires = [ "postgresql-setup.service" ];
    # Subtitles the media group can replace, like the other apps' files.
    serviceConfig.UMask = "0002";
  };
}

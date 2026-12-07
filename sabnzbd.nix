{ lib, pkgs, ... }:

# SABnzbd, a Usenet client, with no VPN. Its settings are its own
# sabnzbd.ini, changed in its web UI. Before each start the stack sets only
# what the stack needs there: the address and port it listens on, and the
# route's hostname on its host whitelist. A new install also gets download
# folders in the media folder, so Sonarr, Radarr and Lidarr import with a
# hardlink.

let
  port = 8080;
  dataDir = "/var/lib/sabnzbd";
  ini = "${dataDir}/sabnzbd.ini";

  python = pkgs.python3.withPackages (ps: [ ps.configobj ]);

  prepare = pkgs.writeText "sabnzbd-prepare.py" ''
    import os
    import socket
    import sys

    from configobj import ConfigObj

    path = sys.argv[1]
    try:
        with open("/run/secrets/HOMELAB_DOMAIN") as f:
            domain = f.read().strip()
    except FileNotFoundError:
        domain = ""

    new = not os.path.exists(path)
    conf = ConfigObj(path, encoding="utf-8", default_encoding="utf-8")
    misc = conf.setdefault("misc", {})

    if new:
        misc["download_dir"] = "/pool/media/sabnzbd/incomplete"
        misc["complete_dir"] = "/pool/media/sabnzbd/complete"
        # Finished files the media group can write, which a hardlink from
        # Sonarr needs.
        misc["permissions"] = "775"
        # Caddy reaches the stack from a private address. The client behind
        # it may not have one (a tailnet address is not private), and then
        # SABnzbd would refuse it.
        misc["verify_xff_header"] = "0"
        misc["check_new_rel"] = "0"
        misc["auto_browser"] = "0"

    misc["host"] = "0.0.0.0"
    misc["port"] = "${toString port}"

    allowed = misc.get("host_whitelist", [])
    if isinstance(allowed, str):
        allowed = [h.strip() for h in allowed.split(",")]
    allowed = [h for h in allowed if h]
    wanted = [socket.gethostname()]
    if domain:
        wanted.append("sabnzbd." + domain)
    for h in wanted:
        if h.lower() not in allowed:
            allowed.append(h.lower())
    misc["host_whitelist"] = allowed

    conf.write()
  '';
in
{
  services.sabnzbd = {
    enable = true;
    group = "media";
    configFile = null;
    allowConfigWrite = true;
  };

  # unrar unpacks the RAR archives most Usenet posts come in.
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "unrar" ];

  systemd.services.sabnzbd = {
    # The module's own preStart writes the settings from Nix over the web
    # UI's on every start. This one keeps them.
    preStart = lib.mkForce "";
    serviceConfig = {
      ExecStartPre = [
        "+${pkgs.writeShellScript "sabnzbd-prepare" ''
          set -eu
          umask 077
          ${python}/bin/python3 -I ${prepare} ${ini}
          chown sabnzbd:media ${ini}
        ''}"
      ];
    };
  };
}

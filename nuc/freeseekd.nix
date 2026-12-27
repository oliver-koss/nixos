# freeseekd (github.com/free-network/freeseek): shares folders peer to peer and serves its web UI
# on 127.0.0.1:7720 (reach it through an SSH tunnel). Runs the binary maciej put in his home, as
# a dynamic user. Its config is /var/lib/freeseek/freeseekd.toml: written once with a random
# web_password, then it's freeseekd's (the web UI edits it; `systemctl reload freeseekd` rereads it).
# Shared folders must be readable by the service's dynamic user.
{ pkgs, lib, ... }:

let
  # Built on Ubuntu against glibc, and there's no nix-ld here: start it through nixpkgs' loader.
  # rtc-node, which it downloads and runs, is static.
  libs = lib.makeLibraryPath [ pkgs.glibc pkgs.stdenv.cc.cc.lib ];
  freeseekd = "${pkgs.glibc}/lib/ld-linux-x86-64.so.2 --library-path ${libs} /run/freeseekd/freeseekd";

  seed = pkgs.writeShellScript "freeseekd-seed-config" ''
    set -eu
    config=/var/lib/freeseek/freeseekd.toml
    [ -e "$config" ] && exit 0
    umask 077
    password=$(head -c 24 /dev/urandom | base64 | tr -d '/+=' | head -c 24)
    cat > "$config" <<TOML
    # freeseekd's config: freeseekd and its web UI change it too. See
    # https://github.com/free-network/freeseek/blob/trunk/crates/daemon/freeseekd.example.toml
    nick = "oliver-nuc"
    data_dir = "data"
    web_password = "$password"
    # web_listen = "127.0.0.1:7720"

    # [[share]]
    # name = "Music"
    # path = "/srv/music"
    TOML
    echo "freeseekd: wrote $config with a random web_password"
  '';
in
{
  systemd.services.freeseekd = {
    description = "freeseekd: freeseek's headless peer and web UI";
    wantedBy = [ "multi-user.target" ];
    # Its directory and rooms come from the local Freenet node (freenet-node.nix).
    wants = [ "network-online.target" "freenet-node.service" ];
    after = [ "network-online.target" "freenet-node.service" ];
    environment.HOME = "/var/lib/freeseek";
    serviceConfig = {
      DynamicUser = true;
      User = "freeseek";
      # Read (and share) radarr's and sonarr's media.
      SupplementaryGroups = [ "radarr" "sonarr" ];
      # The second exists before the sandbox is set up, for ExecPaths below.
      StateDirectory = [ "freeseek" "freeseek/data/rtc-node" ];
      StateDirectoryMode = "0700";
      WorkingDirectory = "/var/lib/freeseek";
      # A dynamic user's state is mounted noexec: allow it where freeseekd keeps the rtc-node it downloads.
      ExecPaths = [ "/var/lib/private/freeseek/data/rtc-node" ];
      # /home/maciej is closed to other users: systemd mounts the binary in before dropping rights.
      BindReadOnlyPaths = [ "/home/maciej/freeseekd-linux-x86_64:/run/freeseekd/freeseekd" ];
      ExecStartPre = seed;
      ExecStart = "${freeseekd} --config /var/lib/freeseek/freeseekd.toml";
      ExecReload = "${pkgs.coreutils}/bin/kill -HUP $MAINPID";
      Restart = "on-failure";
      RestartSec = 10;
    };
  };
}

{ pkgs, ... }: {
  imports = [
    ./mosquitto.nix
#    ./pufferpanel.nix
#    ./calibre-web.nix
#    ./kavita.nix
#    ./immich.nix
    ./rdp.nix
    ./forgejo.nix
    ./ipv6.nix
    ./minecraft/mcsurvival.nix
    ./ygg-ra.nix
    ./monitoring.nix
    ./uptime-kuma.nix
    ./irc.nix
#    ./part-db.nix
#    ./authelia.nix
    ./mktxp.service.nix
    ./netbox.nix
    ./zitadel.nix
    ./oauth2-proxy.nix
    ./freenet-node.nix
    ./freeseekd.nix
  ];

  services.zitadel.enable = true;

  systemd.services.mount-boot = {
    startAt = "daily";
    serviceConfig = {
      ExecStart = "${pkgs.mount}/bin/mount /boot";
    };
  };

  services.openssh = {
#    openFirewall = true;
    ports = [ 22222 ];
    enable = true;
  };

}

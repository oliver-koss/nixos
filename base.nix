{ inputs, config, pkgs, lib, ... }:

with lib;

{
  imports = [
    ./cachix.nix
  ];
  # Enable the OpenSSH daemon.
  services.openssh.enable = true;
  services.openssh.openFirewall = true;

  users.users.oliver = {
    isNormalUser = true;
    extraGroups = [ "wheel" "dialout" "incus-admin" "docker" ]; # Enable ‘sudo’ for the user.
    openssh.authorizedKeys.keys = splitString "\n"
      (builtins.readFile ./oliver.pub);
  };

  users.users.root.openssh.authorizedKeys.keys = splitString "\n"
    (builtins.readFile ./oliver.pub);

  nix.settings.experimental-features = [ "nix-command flakes" ];

  nixpkgs.overlays = [(import ./overlay.nix) inputs.acme.overlays.default ];
  security.sudo.wheelNeedsPassword = false;

  networking.nftables.enable = true;

  mkg.mod = {
    yggdrasil = {
      enable = true;
      port = 15237;
      peers = [ "tcp://ygg.mkg20001.io:80" "tls://ygg.mkg20001.io:443" ];
    };
    firewall-ips = {
      enable = true;
      ips = [
        # laptop
        "200:8825:6543:5fbf:bf60:fbae:9266:b552"
        # servers
        "206:c97d:47a1:ff37:9cc6:df87:3c8a:3fd9"
        # mkg
        "201:39a5:2fa6:ffb0:41e8:475c:e129:f30d"
        # oliver-x220i
        "200:bf21:3442:ac07:10df:6a67:26c4:548b"
        # oliver-arch-desktop
        "200:f263:253c:5760:975f:8c2a:1cb4:f542"
        # oliver-pixel-5
#        "201:dee1:22bb:8679:c514:230:8825:22ab"
        # oliver-pixel-8
        "200:eafc:8ac7:928b:dbb0:f643:cbf3:be9a"
        # oliver-arch-omen
        "202:5ee1:addb:3870:ba28:e4df:d91:9ade"
      ];
    };
  };

  nix.settings.trusted-users = [ "root" "@wheel" ];

  environment.systemPackages = with pkgs; [
    git
    mtr
    tcpdump
    htop
    fastfetch
    p7zip
    ncdu
    rsync
    wget
    dua
    dig
    onefetch
    waypipe

    #alias
    eza

    fzf
    iperf
  ];

  programs.bash.shellAliases = {
    "l" = "eza -l --icons";
    "lsn" = "nautilus .";
    "code" = "codium .";
  };

  environment.etc."bashrc".text = ''
    eval "$(fzf --bash)"
  '';

  services.netdata.enable = false;
  services.netdata.package = pkgs.netdataCloud;
}

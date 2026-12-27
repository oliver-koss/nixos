# A Freenet node (a peer, not a gateway), as on free-network's freenet-prod-mkg
# (github.com/free-network/nixos-infra, hosts/freenet-prod-mkg/freenet-node.nix), which declares
# what `freenet service install --system` generates on Ubuntu. Its WebSocket API is the default
# 127.0.0.1:7509, which freeseekd uses.
#
# The binary is not built by Nix. It is seeded from the latest signed GitHub release (SHA-256
# checked against the release's SHA256SUMS.txt) into the writable state dir the first time, and
# from then on the node updates itself in place: ExecStopPost runs `freenet update`, as the
# generated unit does. The unit is NOT named `freenet`: `freenet update` rewrites a unit of that
# name when it drifts, and on NixOS it is a read-only store symlink.
{ pkgs, lib, ... }:

let
  stateDir = "/var/lib/freenet";
  bin = "${stateDir}/bin/freenet";
  release = "https://github.com/freenet/freenet-core/releases/latest/download";
  asset = "freenet-x86_64-unknown-linux-musl.tar.gz";

  seed = pkgs.writeShellScript "freenet-seed" ''
    set -euo pipefail
    [ -x ${bin} ] && exit 0
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    cd "$tmp"
    curl -fsSL --retry 5 -o ${asset} ${release}/${asset}
    curl -fsSL --retry 5 -o SHA256SUMS.txt ${release}/SHA256SUMS.txt
    grep " ${asset}$" SHA256SUMS.txt | sha256sum -c -
    tar xzf ${asset} freenet
    install -D -m 0755 freenet ${bin}
    echo "freenet: seeded $(${bin} --version | head -1)"
  '';
in
{
  systemd.services.freenet-node = {
    description = "Freenet Node";
    documentation = [ "https://freenet.org" ];
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    # Tools the generated pre-flight and post-stop commands call.
    path = with pkgs; [ coreutils curl gnutar gzip gnugrep gnused procps systemd ];
    environment = {
      HOME = stateDir;
      FREENET_SUPERVISED = "1";
      FREENET_SYSTEMD_FAST_CRASH = "1";
      # Contract state budget (default: RAM/8). The root pool is 94% full: keep it at 2 GiB.
      MAX_HOSTING_STORAGE = toString (2 * 1024 * 1024 * 1024);
    };
    # Crash-loop limiter of the generated unit (#4551): lives in [Unit].
    startLimitBurst = 5;
    startLimitIntervalSec = 120;
    unitConfig.StartLimitAction = "none";
    serviceConfig = {
      Type = "simple";
      User = "freenet";
      Group = "freenet";
      StateDirectory = "freenet";
      ExecStartPre = [
        # Orphan self-heal (#3967, #5187), verbatim from the generated unit.
        (lib.removeSuffix "\n" (builtins.readFile ./freenet-orphan-preflight.cmd))
        "${seed}"
      ];
      ExecStart = "${bin} network";
      ExecStopPost = "-/bin/sh -c 'case \"$$SERVICE_RESULT $$EXIT_CODE\" in \"success killed\") exit 0 ;; esac; case \"$$EXIT_STATUS\" in 0|43) ;; *) FREENET_POST_STOP_EXIT_CODE=\"$$EXIT_STATUS\" ${bin} update --quiet ;; esac'";
      TimeoutStartSec = 120;
      Restart = "always";
      RestartSec = 10;
      RestartSteps = 10;
      RestartMaxDelaySec = 300;
      TimeoutStopSec = 45;
      SuccessExitStatus = "42 43";
      RestartPreventExitStatus = 43;
      StandardOutput = "journal";
      StandardError = "journal";
      SyslogIdentifier = "freenet";
      LimitNOFILE = 65536;
      # The node sizes its resident contract memory at 1/8 of this limit (#6636): 2G -> 256 MiB.
      # About 4 GiB are free here.
      MemoryMax = "2G";
      CPUQuota = "100%";
      OOMPolicy = "continue";
    };
  };

  # The node keeps its auto-update rollback state under HOME, which must be writable
  # (freenet-core docs/nix.md).
  users.users.freenet = {
    isSystemUser = true;
    group = "freenet";
    home = stateDir;
    createHome = true;
  };
  users.groups.freenet = { };
}

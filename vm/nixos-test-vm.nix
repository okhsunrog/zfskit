# NixOS guest for the integration tests, for hosts where the archzfs ISO
# cannot be built or booted (no pacman, no /usr/share/edk2). Same
# contract as the ISO: root over SSH with an empty password on the
# forwarded port, ZFS loaded, nothing persistent.
#
# The guest mounts the host's /nix/store, so a binary built on a NixOS
# host runs inside it unchanged.
{
  nixpkgs ? builtins.getFlake "github:NixOS/nixpkgs/fe13242281a67641c0102cdb1087f0ebe586c7df",
  sshPort ? "2226",
}:
let
  system = "x86_64-linux";
  pkgs = nixpkgs.legacyPackages.${system};
  machine = nixpkgs.lib.nixosSystem {
    inherit system;
    modules = [
      "${nixpkgs}/nixos/modules/virtualisation/qemu-vm.nix"
      {
        system.stateVersion = "26.05";
        networking.hostName = "zfskit-test";
        networking.hostId = "8425e349";
        networking.firewall.enable = false;

        boot.supportedFilesystems = [ "zfs" ];
        boot.zfs.forceImportRoot = false;

        users.mutableUsers = true;
        users.users.root.initialHashedPassword = "";
        security.pam.services.sshd.allowNullPassword = true;
        services.openssh = {
          enable = true;
          settings = {
            PermitRootLogin = "yes";
            PermitEmptyPasswords = "yes";
            PasswordAuthentication = true;
          };
          # The forced-command test drops a snippet here and reloads sshd.
          extraConfig = "Include /etc/ssh/sshd_config.d/*.conf";
        };
        systemd.tmpfiles.rules = [ "d /etc/ssh/sshd_config.d 0755 root root -" ];

        environment.systemPackages = [ pkgs.zfs ];

        virtualisation = {
          memorySize = 2048;
          cores = 2;
          diskSize = 8192;
          graphics = false;
          forwardPorts = [
            {
              from = "host";
              host.port = nixpkgs.lib.toInt sshPort;
              guest.port = 22;
            }
          ];
        };
      }
    ];
  };
in
machine.config.system.build.vm

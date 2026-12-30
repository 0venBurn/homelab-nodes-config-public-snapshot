# Build-time safety guard: refuse to evaluate a host configuration that would
# leave the node without a remote path to root after install or switch.
{ config, lib, ... }:
let
  host = config.users.users.host;
  root = config.users.users.root;

  hostHasPassword = lib.any (x: x != null) [
    host.password
    host.hashedPassword
    host.hashedPasswordFile
    host.initialPassword
    host.initialHashedPassword
  ];

  hostCanSsh =
    host.openssh.authorizedKeys.keys != [ ] || host.openssh.authorizedKeys.keyFiles != [ ];
  hostIsWheel = builtins.elem "wheel" host.extraGroups;
  hostCanSudo = hostIsWheel && (!config.security.sudo.wheelNeedsPassword || hostHasPassword);

  rootCanSsh =
    (root.openssh.authorizedKeys.keys != [ ] || root.openssh.authorizedKeys.keyFiles != [ ])
    && config.services.openssh.settings.PermitRootLogin != "no";
in
{
  assertions = [
    {
      assertion = config.services.openssh.enable;
      message = "lockout-guard: services.openssh must be enabled — nodes are managed remotely.";
    }
    {
      assertion = (hostCanSsh && hostCanSudo) || rootCanSsh;
      message = ''
        lockout-guard: this config has no remote path to root.
          host ssh key: ${lib.boolToString hostCanSsh}
          host in wheel: ${lib.boolToString hostIsWheel}
          sudo usable without console: ${lib.boolToString hostCanSudo}
            (wheelNeedsPassword = ${lib.boolToString config.security.sudo.wheelNeedsPassword}, host has password = ${lib.boolToString hostHasPassword})
          root ssh key: ${lib.boolToString rootCanSsh}
        Set security.sudo.wheelNeedsPassword = false, give `host` a password,
        or add users.users.root.openssh.authorizedKeys.keys.
      '';
    }
  ];
}

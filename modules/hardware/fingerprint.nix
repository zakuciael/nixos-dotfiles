{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkIf mkEnableOption;

  cfg = config.modules.hardware.fingerprint;
in
{
  options.modules.hardware.fingerprint = {
    enable = mkEnableOption "fingerprint reader authentication";
  };

  config = mkIf cfg.enable {
    services.fprintd.enable = true;

    security.pam.services = {
      login.fprintAuth = false;
      sudo.fprintAuth = true;
    };
  };
}

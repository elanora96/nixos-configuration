{ config, ... }:
let
  inherit (config) homelab;
  HA_DOMAIN = "home-assistant.${homelab.domain}";
  homekit = {
    TCPPort = 21063;
    UDPPort = 5353;
  };
in
{
  networking.firewall = {
    allowedTCPPorts = [ homekit.TCPPort ];
    allowedUDPPorts = [ homekit.UDPPort ];
  };

  services.home-assistant = {
    enable = true;
    extraComponents = [
      # Components required to complete the onboarding
      "esphome"
      "met"
      "radio_browser"

      # User chosen components
      # keep-sorted start
      "homekit"
      "jellyfin"
      "opower"
      "snapcast"
      # keep-sorted end
    ];
    config = {
      # Includes dependencies for a basic setup
      # https://www.home-assistant.io/integrations/default_config/
      default_config = { };
      logger = {
        default = "WARNING";
        logs = {
          homeassistant.components.homekit = "DEBUG";
          pyhap = "DEBUG";
        };
      };
    };
  };

  services.nginx.virtualHosts."${HA_DOMAIN}" = {
    forceSSL = true;
    useACMEHost = homelab.domain;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString 8123}";
      proxyWebsockets = true;
      recommendedProxySettings = true;
      extraConfig = ''
        client_max_body_size 512M;
      '';
    };
  };
}

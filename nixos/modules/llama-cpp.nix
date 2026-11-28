{ config, pkgs, ... }:
let
  inherit (config) homelab;
  cfg = config.services.llama-cpp;
  LLAMA_CPP_DOMAIN = "llama-cpp.${homelab.domain}";
  package =
    (pkgs.llama-cpp.override {
      blasSupport = true;
      cudaSupport = true;
      # Needed for Pascal
      cudaPackages = pkgs.cudaPackages_12;
    }).overrideAttrs
      (
        _final: _prev: {
          cmakeFlags =
            let
              inherit (pkgs.lib) cmakeFeature cmakeBool;
              # Pascal arch string does not appear in
              # cudaPackages_12.flags.cmakeCudaArchitecturesString
              cudaArchPascal = "61";
              # Upstream reads these from git, which the release tarball does not ship.
              # They are purely informational: `llama-server --version`, `/props`, and the web UI.
              buildNumber = "11146";
              buildCommit = "7fe450e";
            in
            [
              (cmakeBool "GGML_NATIVE" false)
              (cmakeBool "LLAMA_BUILD_EXAMPLES" false)
              (cmakeBool "LLAMA_BUILD_SERVER" true)
              (cmakeBool "LLAMA_BUILD_TESTS" false)
              (cmakeBool "LLAMA_BUILD_IS_DEV" false)
              (cmakeBool "LLAMA_OPENSSL" true)
              (cmakeBool "BUILD_SHARED_LIBS" true)
              (cmakeBool "GGML_CUDA" true)
              (cmakeFeature "LLAMA_BUILD_NUMBER" buildNumber)
              (cmakeFeature "LLAMA_BUILD_COMMIT" buildCommit)
              (cmakeFeature "CMAKE_CUDA_ARCHITECTURES" cudaArchPascal)
            ];
        }
      );

in
{
  environment.systemPackages = [
    package
  ];

  services.llama-cpp = {
    inherit package;
    enable = true;
    settings.models-preset = (pkgs.formats.ini { }).generate "models-preset.ini" {
      "NVIDIA-Nemotron-3.5-Bolt-E4B-4GB" = {
        hf-repo = "unsloth/NVIDIA-Nemotron-3.5-Bolt-E4B-GGUF";
        hf-file = "NVIDIA-Nemotron-3.5-Bolt-E4B-UD-Q4_K_XL.gguf";
        alias = "unsloth/NVIDIA-Nemotron-3.5-Bolt-E4B-GGUF";
        temp = "1.0";
        top-p = "0.95";
      };
      "Qwen3.8-27B-GGUF" = {
        hf-repo = "unsloth/Qwen3.8-27B-GGUF";
        hf-file = "Qwen3.8-27B-Q8_0.gguf";
        alias = "unsloth/Qwen3.8-27B-GGUF";
        temp = "0.7";
        top-p = "0.80";
        top-k = "20";
        min-p = "0.0";
        presence-penalty = "1.5";
        repeat-penalty = "1.0";
      };
    };
  };

  services.nginx.virtualHosts.${LLAMA_CPP_DOMAIN} = {
    forceSSL = true;
    useACMEHost = homelab.domain;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString cfg.settings.port}";
      proxyWebsockets = true;
      recommendedProxySettings = true;
      extraConfig = ''
        client_max_body_size 512M;
      '';
    };
  };
}

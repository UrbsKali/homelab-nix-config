{ pangolin-cli, fetchFromGitHub, ... }:

# Updated by `nix run .#update-pangolin`, independently of nixpkgs releases.
pangolin-cli.overrideAttrs (_: rec {
  version = "0.21.0";
  src = fetchFromGitHub {
    owner = "fosrl";
    repo = "cli";
    tag = version;
    hash = "sha256-GbN8kKlixvo1BObE9fRYZ92jTnNdtOnHTpnOaeKB770=";
  };
  vendorHash = "sha256-6xLlZs62vKhtZU/t8rkc2rA2f3QqJXaF5yaytcbX6k0=";

  ldflags = [
    "-X github.com/fosrl/cli/internal/version.Version=${version}"
    "-X github.com/fosrl/cli/internal/config.ManagedBy=nix"
  ];

  # Follow the embedded clients in each release without pinning their versions here.
  preBuild = ''
    newtVersion=$(awk '$1 == "github.com/fosrl/newt" { sub(/^v/, "", $2); print $2 }' go.mod)
    olmVersion=$(awk '$1 == "github.com/fosrl/olm" { sub(/^v/, "", $2); print $2 }' go.mod)
    test -n "$newtVersion"
    test -n "$olmVersion"
    ldflags+=" -X github.com/fosrl/cli/internal/version.NewtVersionOverride=$newtVersion"
    ldflags+=" -X github.com/fosrl/cli/internal/version.OlmVersionOverride=$olmVersion"
  '';
})

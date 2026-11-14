{
  description = "Homelab NixOS Configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, sops-nix, ... }@inputs:
  let
    forAllSystems = nixpkgs.lib.genAttrs [ "x86_64-linux" ];
  in
  {
    packages = forAllSystems (system:
      let
        pkgs = inputs.nixpkgs-unstable.legacyPackages.${system};
        upstream = pkgs.callPackage ./pkgs/pangolin-cli.nix {};
      in
      {
        # Keep the upstream pin available to the updater even when unstable catches up.
        pangolin-cli-upstream = upstream;
        pangolin-cli = if pkgs.lib.versionAtLeast pkgs.pangolin-cli.version upstream.version then
          pkgs.pangolin-cli
        else
          upstream;

        update-pangolin = pkgs.writeShellApplication {
          name = "update-pangolin";
          runtimeInputs = [ pkgs.git pkgs.nix pkgs.nix-update ];
          text = ''
            cd "$(git rev-parse --show-toplevel)"
            exec nix-update --file pkgs/update.nix pangolin-cli-upstream \
              --override-filename pkgs/pangolin-cli.nix \
              --use-github-releases --build "$@"
          '';
        };
      });

    nixosConfigurations = {
      challenger = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/challenger
          sops-nix.nixosModules.sops
        ];
      };
      maxo = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/maxo
          sops-nix.nixosModules.sops
        ];
      };
      erotips = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/erotips
          sops-nix.nixosModules.sops
        ];
      };
      creamychocolat = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/creamychocolat
          sops-nix.nixosModules.sops
        ];
      };
    };
  };
}

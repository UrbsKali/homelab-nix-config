{ system ? builtins.currentSystem }:

# Let nix-update evaluate the live checkout while it rewrites the package pin.
let
  flake = builtins.getFlake (toString ../.);
in
{
  pangolin-cli-upstream = flake.packages.${system}.pangolin-cli-upstream;
}

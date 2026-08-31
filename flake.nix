{
  description = "Tony's Home Manager configuration";

  inputs = {
    nixpkgs.url = "git+https://ghproxy.201014.xyz/https://github.com/NixOS/nixpkgs.git?ref=nixos-unstable";
    home-manager = {
      url = "git+https://ghproxy.201014.xyz/https://github.com/nix-community/home-manager.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      homeConfigurations.tony = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        modules = [ ./home.nix ];
      };
    };
}

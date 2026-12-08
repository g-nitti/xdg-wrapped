{
  description = "XDG project environments and wrappers for VSCodium and OpenSSH";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs, ... }:
    let
      forLinux = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ];
      overlay = final: _prev: {
        codium-xdg = final.callPackage ./packages/codium-xdg.nix { };
        ssh-xdg = final.callPackage ./packages/ssh-xdg.nix { };
        xdg = final.callPackage ./packages/xdg.nix { };
      };
    in
    {
      overlays.default = overlay;

      packages = forLinux (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ overlay ];
          };
        in
        {
          inherit (pkgs) codium-xdg ssh-xdg xdg;
        }
      );

      checks = forLinux (system: {
        ssh-xdg = nixpkgs.legacyPackages.${system}.callPackage ./tests/ssh-xdg.nix {
          inherit (self.packages.${system}) ssh-xdg;
        };
        xdg = nixpkgs.legacyPackages.${system}.callPackage ./tests/xdg.nix {
          inherit (self.packages.${system}) xdg;
        };
      });
    };
}

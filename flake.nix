{
  description = "XDG-aware wrappers for VSCodium and OpenSSH";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      overlay = final: _prev: {
        codium-xdg = final.callPackage ./packages/codium-xdg.nix { };
        ssh-xdg = final.callPackage ./packages/ssh-xdg.nix { };
      };
    in
    {
      overlays.default = overlay;

      packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ overlay ];
          };
        in
        {
          inherit (pkgs) codium-xdg ssh-xdg;
        }
      );
    };
}

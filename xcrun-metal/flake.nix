# SPDX-FileCopyrightText: None
# SPDX-FileContributor: Claude (AI-generated)
#
# SPDX-License-Identifier: CC0-1.0

{
  inputs.nixpkgs.url = "git+https://github.com/NixOS/nixpkgs?shallow=1&ref=nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      system = "aarch64-darwin";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system}.default = pkgs.stdenv.mkDerivation {
        name = "xcrun-metal";
        src = ./xcrun-metal.m;
        dontUnpack = true;

        buildPhase = ''
          runHook preBuild
          $CC -O2 -fobjc-arc -framework Foundation -framework Metal $src -o xcrun-metal
          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall
          install -Dm755 xcrun-metal $out/bin/xcrun-metal
          runHook postInstall
        '';

        meta = {
          description = "Compile Metal shaders to AIR without Xcode";
          license = pkgs.lib.licenses.cc0;
          mainProgram = "xcrun-metal";
          platforms = [ system ];
        };
      };
    };
}

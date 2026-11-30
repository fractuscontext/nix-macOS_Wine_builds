# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# `create-portable -i STORE_PATH -o FILE.zip`: zips a Wine build, x86_64 or
# ARM64, with its dylibs bundled, so it runs outside Nix (see create-portable.sh).
{
  lib,
  writeShellApplication,
  coreutils,
  findutils,
  zip,
  darwin,
  pkgs-aarch64,
  pkgs-x86_64,
  nix-dylibbundler,
  # The libraries each line of Wine links against (its passthru.targetDeps)
  x86_64WineDeps,
  aarch64WineDeps,
  # The Vulkan driver each line uses (its passthru.vulkanDriver): MoltenVK or KosmicKrisp
  x86_64VulkanDriver,
  aarch64VulkanDriver,
}:

let
  # Loaded at runtime by GStreamer and GnuTLS rather than linked by Wine
  pluginDeps =
    pkgs: with pkgs; [
      gst_all_1.gst-plugins-good
      gst_all_1.gst-plugins-bad
      gst_all_1.gst-plugins-ugly
      gst_all_1.gst-libav
      gmp
      p11-kit
      bzip2
      libidn2
      libtasn1
    ];
  libs = deps: lib.escapeShellArgs (map lib.getLib deps);
in
writeShellApplication {
  name = "create-portable";

  runtimeInputs = [
    coreutils
    findutils
    zip
    nix-dylibbundler
    # codesign, to re-sign the ARM64 libraries the bundler relinks
    darwin.sigtool
  ];

  # Bundler and install_name_tool run natively; the bundled libs match the build's arch
  text = ''
    x86_64Pkgs=(${libs (x86_64WineDeps ++ pluginDeps pkgs-x86_64)})
    aarch64Pkgs=(${libs (aarch64WineDeps ++ pluginDeps pkgs-aarch64)})
    x86_64VulkanDriver=${x86_64VulkanDriver}
    aarch64VulkanDriver=${aarch64VulkanDriver}
    installNameTool=${darwin.cctools}/bin/install_name_tool
  ''
  + builtins.readFile ./create-portable.sh;

  meta = {
    description = "Zip a Wine build with its dylibs bundled, so it runs outside Nix";
    platforms = [ "aarch64-darwin" ];
  };
}

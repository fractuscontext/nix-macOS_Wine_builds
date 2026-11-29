# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Wine WoW64 (x86_64 + i386) for macOS, built from a Wine 11 release tarball (version
# and src come from the caller; default.nix passes the upstream pin or an entry of
# releases.json). Build tools come from pkgs-aarch64 and run natively on Apple Silicon, while the
# libraries and SDK come from pkgs-x86_64; Wine's generated Intel tools and configure
# probes run under Rosetta. Plain install into $out: no dylib bundling or DXMT.
#
# Compiles with stdenv.cc.cc, the unwrapped clang, so cc-wrapper's host flags never
# apply; `override { stdenv = ccacheStdenv; }` swaps it for nixpkgs' ccache-links
# around that same clang, and the build then goes through ccache.
{
  lib,
  stdenv,
  pkgs-aarch64,
  pkgs-x86_64,
  version,
  src,
}:

let
  clang = stdenv.cc.cc;

  # PE objects: clang stamps the build time into each COFF header unless told not
  # to, which made the objects winebuild copies into the .a import libs differ per build
  peFlags = "-O2 -mno-incremental-linker-compatible";

  macosMin = "15.0";
  sdkRoot = "${pkgs-x86_64.apple-sdk_15}/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk";
  targetFlags = "-target x86_64-apple-darwin -mmacosx-version-min=${macosMin} -isysroot ${sdkRoot}";

  targetDeps = with pkgs-x86_64; [
    freetype
    libpng
    zlib
    gnutls
    lcms2
    SDL2
    ffmpeg
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    glib
    pcre2
    libffi
    vulkan-loader
    moltenvk
    # nixpkgs' SDK leaves resolv.h and libresolv out; without them dnsapi reports
    # "No libresolv support" and DnsQuery fails. No pkg-config file, so CFLAGS and
    # LDFLAGS below point at it directly
    darwin.libresolv
  ];
  libresolv = pkgs-x86_64.darwin.libresolv;
in
pkgs-aarch64.stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "wine-darwin";
  inherit version src;

  strictDeps = true;

  # Order matters: stdenv.cc comes first so its ld is the one clang finds
  nativeBuildInputs = with pkgs-aarch64; [
    coreutils
    stdenv.cc
    flex
    # flex shells out to m4; without it macOS's /usr/bin/m4 xcrun stub is hit
    m4
    bison
    pkg-config
    gnumake
    gettext
    darwin.cctools
    gawk
    llvmPackages.bintools-unwrapped
    llvmPackages.lld
  ];

  # Run the compiler once up front: a compiler wrapper that refuses to run (such as
  # ccache with a missing cache dir) then says why in the build log, rather than
  # inside config.log behind "C compiler cannot create executables"
  preConfigure = ''
    "$CC" --version
  '';

  env = {
    # Full paths, so the wrapped clang from stdenv.cc is never picked up
    CC = "${clang}/bin/clang";
    CXX = "${clang}/bin/clang++";
    i386_CC = "${clang}/bin/clang";
    i386_CXX = "${clang}/bin/clang++";
    i386_CFLAGS = "-march=nehalem ${peFlags}";
    i386_CXXFLAGS = "-march=nehalem ${peFlags}";
    x86_64_CC = "${clang}/bin/clang";
    x86_64_CXX = "${clang}/bin/clang++";
    x86_64_CFLAGS = "-march=x86-64-v2 -mtune=nehalem ${peFlags}";
    x86_64_CXXFLAGS = "-march=x86-64-v2 -mtune=nehalem ${peFlags}";
    MACOSX_DEPLOYMENT_TARGET = macosMin;
    SDKROOT = sdkRoot;
    PKG_CONFIG_LIBDIR = lib.makeSearchPathOutput "dev" "lib/pkgconfig" targetDeps;
    CFLAGS = "${targetFlags} -I${lib.getDev libresolv}/include";
    LDFLAGS = toString [
      targetFlags
      # Leave room in each Mach-O header, so that create-portable's install_name_tool
      # can add rpaths or write longer install names without "larger updated load
      # commands do not fit"; the unwrapped clang never gets cc-wrapper's padding
      "-Wl,-headerpad_max_install_names"
      "-L${pkgs-x86_64.moltenvk}/lib"
      "-L${pkgs-x86_64.vulkan-loader}/lib"
      "-L${lib.getLib libresolv}/lib"
      "-F${sdkRoot}/System/Library/Frameworks"
    ];
  };

  configurePlatforms = [ ];
  configureFlags = [
    "--build=x86_64-apple-darwin"
    "--enable-archs=x86_64,i386"
    "--disable-winedbg"
    "--disable-tests"
    "--disable-winebth_sys"
    "--disable-win16"
    "--with-coreaudio"
    "--with-ffmpeg"
    "--with-freetype"
    "--with-gettext"
    "--with-gnutls"
    "--with-gstreamer"
    "--with-pthread"
    "--with-sdl"
    "--with-vulkan"
    "--without-alsa"
    "--without-capi"
    "--without-cups"
    "--without-dbus"
    "--without-fontconfig"
    "--without-gettextpo"
    "--without-gphoto"
    "--without-gssapi"
    "--without-hwloc"
    "--without-inotify"
    "--without-krb5"
    "--without-netapi"
    "--without-opencl"
    "--without-oss"
    "--without-pcap"
    "--without-pcsclite"
    "--without-pulse"
    "--without-sane"
    "--without-udev"
    "--without-unwind"
    "--without-usb"
    "--without-v4l2"
    "--without-wayland"
    "--without-x"
  ];

  enableParallelBuilding = true;

  # Wine dlopens some libraries by bare name (configure's SONAME_* defines, e.g.
  # libfreetype.6.dylib, libgnutls.30.dylib), which dyld resolves only through the
  # caller's @loader_path/ rpath, i.e. inside x86_64-unix. Link each one there, or
  # fonts, TLS and SDL silently go missing. Vulkan is served straight from MoltenVK.
  postInstall = ''
    unixLib="$out/lib/wine/x86_64-unix"
    for soname in $(sed -n 's/^#define SONAME_[A-Z0-9_]* "\(.*\)"$/\1/p' include/config.h); do
      for dir in ${lib.concatMapStringsSep " " (dep: "${lib.getLib dep}/lib") targetDeps}; do
        if [ -e "$dir/$soname" ]; then
          ln -sf "$dir/$soname" "$unixLib/$soname"
          break
        fi
      done
    done
    ln -sf ${pkgs-x86_64.moltenvk}/lib/libMoltenVK.dylib "$unixLib/libvulkan.1.dylib"
  '';

  # The output mixes x86_64 Mach-O with PE DLLs, which the host strip would mangle
  dontStrip = true;

  passthru = {
    # The x86_64 libraries Wine links against, for packages that bundle them
    inherit targetDeps;

    # The same build stopped after ./configure (patches applied), keeping config.log:
    # a quick check that the toolchain and dependencies still fit. Built from
    # finalPackage, so a variant's .configure includes that variant's changes.
    configure = finalAttrs.finalPackage.overrideAttrs (old: {
      pname = "${old.pname}-configure";
      dontBuild = true;
      dontInstall = true;
      dontFixup = true;
      postConfigure = ''
        mkdir -p $out
        cp config.log $out/
      '';
    });
  };

  meta = {
    description = "Wine WoW64 (x86_64 and i386) for macOS";
    homepage = "https://www.winehq.org/";
    changelog = "https://gitlab.winehq.org/wine/wine/-/releases/wine-${finalAttrs.version}";
    license = lib.licenses.lgpl21Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = "wine";
    platforms = [ "aarch64-darwin" ];
  };
})

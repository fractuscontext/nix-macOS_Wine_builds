# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# Native ARM64 Wine for macOS, the recipe for Wine 11.23 onwards (version and src come
# from the caller; nix/wine.nix passes the upstream pin or an entry of
# pkgs/wine-releases.json). 11.23 added ARM64 macOS support, which needs macOS 27, so
# the Unix side is aarch64 and links against the same nixpkgs it builds with. The PE
# side is ARM64X (arm64ec plus aarch64) and i386. x86 programs run through the
# emulator DLLs passed as `fex` (pkgs/fex_2611): libarm64ecfex.dll runs x86_64
# programs and libwow64fex.dll 32-bit ones. Both are installed next to Wine's own DLLs
# and set in wine.inf as the HKLM\Software\Microsoft\Wow64\amd64 and x86 emulators,
# in place of Windows' xtajit64.dll and xtajit.dll.
# Plain install into $out: no dylib bundling or DXMT.
#
# Wine wraps the loader in wine.app and signs it with loader/wine_arm64_entitlements.plist
# at build time; sigtool's codesign does that in the sandbox, ad-hoc (identity "-").
# Wine's configure warns that an ad-hoc signed ARM64 Wine crashes on launch on an
# unmodified macOS, because the entitlement it asks for needs a provisioning profile.
#
# Compiles with stdenv.cc.cc, the unwrapped clang, so cc-wrapper's host flags never
# apply; `override { stdenv = ccacheStdenv; }` swaps it for nixpkgs' ccache-links
# around that same clang, and the build then goes through ccache.
{
  lib,
  stdenv,
  pkgs-aarch64,
  version,
  src,
  # What the dxmt patch installs
  dxmt,
  # Package providing lib/wine/aarch64-windows/libarm64ecfex.dll and libwow64fex.dll;
  # null leaves Wine's defaults, xtajit64.dll and xtajit.dll, which Wine doesn't ship
  fex ? null,
}:

let
  clang = stdenv.cc.cc;

  # Vulkan through KosmicKrisp, Mesa's Vulkan driver on Metal, rather than MoltenVK,
  # which Khronos is deprecating: nixpkgs' loader with its driver search path set to
  # Mesa's share/, as nixpkgs PR 594450 does for vulkan-loader itself. KosmicKrisp has
  # VK_EXT_metal_surface, which winemac draws Vulkan windows with
  vulkan-loader = pkgs-aarch64.vulkan-loader.overrideAttrs (old: {
    cmakeFlags = lib.filter (flag: !lib.hasPrefix "-DSYSCONFDIR=" flag) old.cmakeFlags ++ [
      "-DSYSCONFDIR=${pkgs-aarch64.mesa}/share"
    ];
  });

  # PE objects: clang stamps the build time into each COFF header unless told not
  # to, which made the objects winebuild copies into the .a import libs differ per build
  peFlags = "-O2 -mno-incremental-linker-compatible";

  # Wine 11.23 calls macOS 27 APIs on ARM64 (posix_spawnattr_set_4k_page_size_np and
  # the custom x18 ABI switches), so both the SDK and the deployment target are 27
  macosMin = "27.0";
  sdkRoot = "${pkgs-aarch64.apple-sdk_27}/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk";
  targetFlags = "-target arm64-apple-darwin -mmacosx-version-min=${macosMin} -isysroot ${sdkRoot}";

  targetDeps = with pkgs-aarch64; [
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
    # nixpkgs' SDK leaves resolv.h and libresolv out; without them dnsapi reports
    # "No libresolv support" and DnsQuery fails. No pkg-config file, so CFLAGS and
    # LDFLAGS below point at it directly
    darwin.libresolv
  ];
  libresolv = pkgs-aarch64.darwin.libresolv;
in
pkgs-aarch64.stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "wine";
  inherit version src;

  # Part of FEX support, not an optional patch: Wine on macOS doesn't fill the ARM64 ID
  # registers, which FEX reads its host features from. Without them x86 programs lose SSE4.2
  # and AES, and FEX its fast atomics
  patches = [ ./macos-id-regs.patch ];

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
    # codesign for wine.app; configure finds it on PATH
    darwin.sigtool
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
    aarch64_CC = "${clang}/bin/clang";
    aarch64_CXX = "${clang}/bin/clang++";
    aarch64_CFLAGS = peFlags;
    aarch64_CXXFLAGS = peFlags;
    arm64ec_CC = "${clang}/bin/clang";
    arm64ec_CXX = "${clang}/bin/clang++";
    arm64ec_CFLAGS = peFlags;
    arm64ec_CXXFLAGS = peFlags;
    # arm64ec also builds a few x86_64 PE parts (configure's extra_arch)
    x86_64_CC = "${clang}/bin/clang";
    x86_64_CXX = "${clang}/bin/clang++";
    x86_64_CFLAGS = peFlags;
    x86_64_CXXFLAGS = peFlags;
    i386_CC = "${clang}/bin/clang";
    i386_CXX = "${clang}/bin/clang++";
    i386_CFLAGS = "-march=nehalem ${peFlags}";
    i386_CXXFLAGS = "-march=nehalem ${peFlags}";
    MACOSX_DEPLOYMENT_TARGET = macosMin;
    SDKROOT = sdkRoot;
    PKG_CONFIG_LIBDIR = lib.makeSearchPathOutput "dev" "lib/pkgconfig" targetDeps;
    # SDK 27's TargetConditionals.h leaves the TARGET_OS_* macros to the compiler and
    # makes an undefined one an error. Upstream clang doesn't define TARGET_OS_BRIDGE,
    # which libresolv's resolv.h tests, so configure missed resolv.h and dnsapi reported
    # "No libresolv support". Apple's clang defines it as 0, and so does this
    CFLAGS = "${targetFlags} -DTARGET_OS_BRIDGE=0 -I${lib.getDev libresolv}/include";
    LDFLAGS = toString [
      targetFlags
      # Leave room in each Mach-O header, so that create-portable's install_name_tool
      # can add rpaths or write longer install names without "larger updated load
      # commands do not fit"; the unwrapped clang never gets cc-wrapper's padding
      "-Wl,-headerpad_max_install_names"
      "-L${vulkan-loader}/lib"
      "-L${lib.getLib libresolv}/lib"
      "-F${sdkRoot}/System/Library/Frameworks"
    ];
  };

  configureFlags = [
    "--enable-archs=arm64ec,aarch64,i386"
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

  # Make FEX the default x86_64 and 32-bit x86 emulator of new prefixes
  postPatch = lib.optionalString (fex != null) ''
    substituteInPlace loader/wine.inf.in \
      --replace-fail \
        'HKLM,Software\Microsoft\Wow64\amd64,,2,"xtajit64.dll"' \
        'HKLM,Software\Microsoft\Wow64\amd64,,2,"libarm64ecfex.dll"' \
      --replace-fail \
        'HKLM,Software\Microsoft\Wow64\x86,,2,"xtajit.dll"' \
        'HKLM,Software\Microsoft\Wow64\x86,,2,"libwow64fex.dll"'
  '';

  enableParallelBuilding = true;

  # Wine dlopens some libraries by bare name (configure's SONAME_* defines, e.g.
  # libfreetype.6.dylib, libgnutls.30.dylib), which dyld resolves only through the
  # caller's @loader_path/ rpath, i.e. inside aarch64-unix. Link each one there, or
  # fonts, TLS and SDL silently go missing. libvulkan.1.dylib is the loader above,
  # which finds KosmicKrisp through Mesa's ICD file.
  postInstall = ''
    unixLib="$out/lib/wine/aarch64-unix"
    for soname in $(sed -n 's/^#define SONAME_[A-Z0-9_]* "\(.*\)"$/\1/p' include/config.h); do
      for dir in ${lib.concatMapStringsSep " " (dep: "${lib.getLib dep}/lib") targetDeps}; do
        if [ -e "$dir/$soname" ]; then
          ln -sf "$dir/$soname" "$unixLib/$soname"
          break
        fi
      done
    done
  ''
  + lib.optionalString (fex != null) ''
    # Next to Wine's own DLLs, where Wine finds them by name (FEX installs there too)
    cp ${fex}/lib/wine/aarch64-windows/{libarm64ecfex,libwow64fex}.dll $out/lib/wine/aarch64-windows/
  '';

  # The output mixes Mach-O with PE DLLs, which the host strip would mangle, and
  # stripping wine.app would also break its signature
  dontStrip = true;

  passthru = {
    # The aarch64 libraries Wine links against, for packages that bundle them
    inherit targetDeps;
    # The Vulkan driver, which create-portable bundles: KosmicKrisp, behind the loader
    vulkanDriver = "${pkgs-aarch64.mesa}/lib/libvulkan_kosmickrisp.dylib";
  }
  # withPatches, extraPatches and .configure
  // import ../../nix/wine-passthru.nix {
    inherit lib finalAttrs dxmt;
  };

  meta = {
    description = "Wine for ARM64 macOS (aarch64, and 32-bit x86 through FEX)";
    homepage = "https://www.winehq.org/";
    changelog = "https://gitlab.winehq.org/wine/wine/-/releases/wine-${finalAttrs.version}";
    license = lib.licenses.lgpl21Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = "wine";
    platforms = [ "aarch64-darwin" ];
  };
})

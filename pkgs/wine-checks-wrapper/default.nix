# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# `wine-checks-wrapper JOB BUILD ARGS...`: the test jobs in ./justfile (WineTest, Coreinfo, 7-Zip,
# y-cruncher), run with just and the tools they need
{
  writeShellApplication,
  just,
  coreutils,
  curl,
  diffutils,
  gnugrep,
  _7zz,
}:

writeShellApplication {
  name = "wine-checks-wrapper";

  runtimeInputs = [
    just
    coreutils
    curl
    diffutils
    gnugrep
    _7zz
  ];

  # The working directory stays the caller's, so BUILD can name a package of the flake there
  text = ''
    exec just --justfile ${./justfile} --working-directory "$PWD" "$@"
  '';

  meta = {
    description = "Test jobs for Wine builds: WineTest, and the CPU features and speed x86-64 programs get";
    platforms = [ "aarch64-darwin" ];
  };
}

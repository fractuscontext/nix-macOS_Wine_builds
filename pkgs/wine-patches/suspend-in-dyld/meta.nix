# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

{
  description = "Don't abort a thread that is suspended while it loads a library, which killed CEF at startup";
  source = "https://github.com/fractuscontext/wine-darwin-nix";
  # Only the native ARM64 builds are affected
  ranges = [
    {
      min = "11.23";
      max = "12.0";
    }
  ];
  default = true;
}

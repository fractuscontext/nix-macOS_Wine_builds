# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

{
  description = "Add the userenv function Chromium/CEF looks up when it starts an AppContainer process, instead of crashing the browser";
  source = "https://github.com/fractuscontext/wine-darwin-nix";
  # Checked against 11.22 and 11.23; upstream master still lacks the function
  ranges = [
    {
      min = "11.22";
      max = "12.0";
    }
  ];
  default = true;
}

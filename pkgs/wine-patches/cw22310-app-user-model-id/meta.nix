# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Support app user model IDs on macOS, so Steam and the Rockstar Games Launcher get one Dock icon, and quitting the Epic Games Launcher quits its web helpers too";
  # CrossOver 26.3.0, CW HACK 22310, 23655, 24199
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.4; from 11.5 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.5";
    }
  ];
  default = false;
}

# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Don't create Dock icons for helper processes such as GOG Galaxy's notification renderer";
  # CrossOver 26.3.0, CW HACK 24141
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.23
  ranges = [
    {
      min = "11.0";
      max = "12.0";
    }
  ];
  default = false;
}

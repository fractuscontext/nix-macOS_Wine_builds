# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Draw the Quicken main window without Cocoa window decorations";
  # CrossOver 26.3.0, CW HACK 16933
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.19; from 11.20 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.20";
    }
  ];
  default = false;
}

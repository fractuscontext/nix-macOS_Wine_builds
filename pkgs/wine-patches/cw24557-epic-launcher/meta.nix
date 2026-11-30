# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Epic Games Launcher fixes: pump messages during IE page navigation, and start the launcher on the default window station";
  # CrossOver 26.3.0, CW HACK 24557, 24590, 24920, 24938
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.20; from 11.21 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.21";
    }
  ];
  default = false;
}

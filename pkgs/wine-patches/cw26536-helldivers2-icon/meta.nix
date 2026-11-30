# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Set Helldivers 2's app icon only once";
  # CrossOver 26.3.0, CW HACK 26536
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.1; from 11.2 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.2";
    }
  ];
  default = false;
}

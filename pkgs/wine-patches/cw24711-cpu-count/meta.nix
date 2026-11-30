# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "WINENCPU=<n> limits the number of processors Wine reports";
  # CrossOver 26.3.0, CW HACK 24711
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to Wine 11.0 only; from 11.1 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.1";
    }
  ];
  default = false;
}

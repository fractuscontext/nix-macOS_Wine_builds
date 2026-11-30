# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Retry write and execute faults on pages that are writable and executable at once, instead of crashing";
  # CrossOver 26.3.0, CW HACK 24945, 25719
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.7; from 11.8 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.8";
    }
  ];
  default = false;
}

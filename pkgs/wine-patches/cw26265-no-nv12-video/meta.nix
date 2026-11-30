# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Skip the NV12 output format in Media Foundation's video decoder on macOS";
  # CrossOver 26.3.0, CW HACK 26265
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

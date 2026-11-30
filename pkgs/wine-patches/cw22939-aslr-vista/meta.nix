# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Only use ASLR for programs built for Windows Vista or later";
  # CrossOver 26.3.0, CW HACK 22939
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.5; from 11.6 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.6";
    }
  ];
  default = false;
}

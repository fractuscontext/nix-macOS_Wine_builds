# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Enable rumble over Bluetooth for PS4 and PS5 controllers";
  # CrossOver 26.3.0, CW HACK 19629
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

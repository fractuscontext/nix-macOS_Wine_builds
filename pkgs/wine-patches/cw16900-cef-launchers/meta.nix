# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Fix specific libcef.dll and Qt WebEngine builds in memory, for Wizard101, BeamNG.drive, the Rockstar Games Launcher, Ubisoft Connect, the EA app and Cities: Skylines 2";
  # CrossOver 26.3.0, CW HACK 16900, 18582, 19114, 19252, 21548, 22584, 22901, 23854, 25737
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

# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Treat the Epic Games Launcher's windows that are left out of the Window menu as having no visible content";
  # CrossOver 26.3.0, CW HACK 24152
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

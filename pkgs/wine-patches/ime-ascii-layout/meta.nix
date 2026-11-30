# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Keep letter keys working in games while a Japanese, Korean or other input method is selected";
  source = "https://github.com/BCD1210/soju/blob/main/patches/winemac-ime-ascii-layout.patch";
  # Checked with a dry run against every Wine release from 11.0 to 11.23
  ranges = [
    {
      min = "11.0";
      max = "12.0";
    }
  ];
  default = true;
}

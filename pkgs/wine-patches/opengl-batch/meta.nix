# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Batch old-style 32-bit OpenGL calls, which speeds up games like Half-Life under Rosetta (SOJU_GL_BATCH=0 turns it off)";
  source = "https://github.com/BCD1210/soju/blob/main/patches/opengl32-wow64-batch.patch";
  # Checked with a dry run against every Wine release from 11.0 to 11.23
  ranges = [
    {
      min = "11.0";
      max = "12.0";
    }
  ];
  default = true;
}

# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "CX_FWD_COMPAT_GL_CTX=1 requests forward-compatible OpenGL contexts";
  # CrossOver 26.3.0, CW HACK 24834
  source = "https://www.codeweavers.com/crossover/source";
  # Applies without fuzz to every Wine release from 11.0 to 11.12; from 11.13 upstream changed the code around it
  ranges = [
    {
      min = "11.0";
      max = "11.13";
    }
  ];
  default = false;
}

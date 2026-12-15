#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""بيكتب ملفات SVG بتاعة الأيقونة في tool/icon.

بعده شغّل:  node tool/icon/render.js   ثم   dart run flutter_launcher_icons
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mark  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))

for kind, name in (("full", "icon.svg"),
                   ("fg", "icon_foreground.svg"),
                   ("mono", "icon_monochrome.svg")):
    path = os.path.join(HERE, name)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(mark.final(kind))
    print("wrote", name)

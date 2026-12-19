#!/usr/bin/env python3
"""Build assets/images/share/*.webp from the curated masters.

The share-card photo library (see lib/core/share/share_photos.dart) ships as
WebP, long side <= 1600 px, quality ~72. Masters are not in the repository;
pass a folder that holds `<stem>.jpg` (or `.src`) per photo, where <stem> is
the file name below without its `Pxx_` prefix (`u_` prefix optional).

  python3 -I scripts/build_share_photos.py <masters_dir> [quality]

Run with the Python interpreter in isolated mode: the masters are untrusted.
"""
import json
import os
import sys

from PIL import Image, ImageOps

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'images', 'share')
LONG = 1600


def find(masters, stem):
    for name in (stem, 'u_' + stem):
        for ext in ('.jpg', '.src', '.jpeg', '.png'):
            p = os.path.join(masters, name + ext)
            if os.path.exists(p):
                return p
    return None


def main():
    masters = sys.argv[1]
    quality = int(sys.argv[2]) if len(sys.argv) > 2 else 72
    codes = json.load(open(os.path.join(masters, 'files.json')))  # [{"file": "P01_x", "stem": "x"}]
    total = 0
    for item in codes:
        src = find(masters, item['stem'])
        if src is None:
            print('missing master for', item['file'])
            continue
        im = ImageOps.exif_transpose(Image.open(src)).convert('RGB')
        w, h = im.size
        k = min(1.0, LONG / max(w, h))
        if k < 1.0:
            im = im.resize((round(w * k), round(h * k)), Image.LANCZOS)
        out = os.path.join(OUT, item['file'] + '.webp')
        im.save(out, 'WEBP', quality=quality, method=6)
        total += os.path.getsize(out)
        print(item['file'], im.size, os.path.getsize(out) // 1024, 'KB')
    print('total', round(total / 1e6, 2), 'MB')


if __name__ == '__main__':
    main()

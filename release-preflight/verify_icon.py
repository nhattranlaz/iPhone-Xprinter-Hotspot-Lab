"""Fail-closed checks of an exported iOS app's primary icon and CAR metadata."""
import argparse
import json
import plistlib
from pathlib import Path

ICON = 'AppIcon'
REQUIRED = frozenset({(120, 120), (180, 180), (1024, 1024)})


def check_primary_icon(info):
    if not isinstance(info, dict):
        raise ValueError('invalid Info.plist dictionary')
    icons = info.get('CFBundleIcons')
    if not isinstance(icons, dict):
        raise ValueError('missing CFBundleIcons dictionary')
    primary = icons.get('CFBundlePrimaryIcon')
    if not isinstance(primary, dict) or primary.get('CFBundleIconName') != ICON:
        raise ValueError('missing or wrong primary icon name')
    if 'CFBundleIconName' in info and info['CFBundleIconName'] != ICON:
        raise ValueError('conflicting root icon name')
    files = primary.get('CFBundleIconFiles')
    if not isinstance(files, list) or not files or not all(
        isinstance(f, str) and f.strip() for f in files
    ):
        raise ValueError('missing or invalid primary icon files')


def check_renditions(rows):
    if not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
        raise ValueError('invalid assetutil JSON array')
    sizes = set()
    for row in rows:
        if row.get('Name') != ICON or row.get('AssetType') != 'Icon Image':
            continue
        width, height = row.get('PixelWidth'), row.get('PixelHeight')
        if type(width) is not int or type(height) is not int or min(width, height) <= 0:
            raise ValueError('invalid AppIcon rendition dimensions')
        sizes.add((width, height))
    if not REQUIRED <= sizes:
        raise ValueError('missing required AppIcon rendition sizes')
    return sorted(REQUIRED)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--info', required=True, type=Path)
    parser.add_argument('--assets', type=Path)
    args = parser.parse_args()
    try:
        check_primary_icon(plistlib.loads(args.info.read_bytes()))
        print('PASS primary AppIcon metadata')
        if args.assets is not None:
            sizes = check_renditions(json.loads(args.assets.read_text(encoding='utf-8')))
            print('PASS compiled AppIcon renditions: ' + ', '.join(f'{w}x{h}' for w, h in sizes))
    except (ValueError, OSError, TypeError, plistlib.InvalidFileException):
        print('BLOCKED: missing or invalid primary icon evidence')
        raise SystemExit(1)


if __name__ == '__main__':
    main()

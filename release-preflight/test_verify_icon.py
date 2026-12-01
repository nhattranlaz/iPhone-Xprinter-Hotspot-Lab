import copy
import json
import plistlib
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from verify_icon import check_primary_icon, check_renditions


class IconChecks(unittest.TestCase):
    def setUp(self):
        self.info = {'CFBundleIcons': {'CFBundlePrimaryIcon': {
            'CFBundleIconName': 'AppIcon', 'CFBundleIconFiles': ['AppIcon60x60']}}}
        self.primary = self.info['CFBundleIcons']['CFBundlePrimaryIcon']
        self.rows = [{'Platform': 'ios'}] + [
            {'Name': 'AppIcon', 'AssetType': 'Icon Image', 'PixelWidth': s, 'PixelHeight': s}
            for s in (120, 180, 1024)]

    def test_nested(self): check_primary_icon(self.info)
    def test_matching_root(self):
        self.info['CFBundleIconName'] = 'AppIcon'
        check_primary_icon(self.info)
    def test_conflicting_root(self):
        self.info['CFBundleIconName'] = 'Other'
        with self.assertRaises(ValueError): check_primary_icon(self.info)
    def test_root_only(self):
        with self.assertRaises(ValueError): check_primary_icon({'CFBundleIconName': 'AppIcon'})
    def test_bad_root_type(self):
        with self.assertRaises(ValueError): check_primary_icon([])
    def test_bad_icons_type(self):
        self.info['CFBundleIcons'] = 'AppIcon'
        with self.assertRaises(ValueError): check_primary_icon(self.info)
    def test_bad_primary_type(self):
        self.info['CFBundleIcons']['CFBundlePrimaryIcon'] = 'AppIcon'
        with self.assertRaises(ValueError): check_primary_icon(self.info)
    def test_missing_name(self):
        del self.primary['CFBundleIconName']
        with self.assertRaises(ValueError): check_primary_icon(self.info)
    def test_wrong_name(self):
        self.primary['CFBundleIconName'] = 'Other'
        with self.assertRaises(ValueError): check_primary_icon(self.info)
    def test_missing_files(self):
        del self.primary['CFBundleIconFiles']
        with self.assertRaises(ValueError): check_primary_icon(self.info)
    def test_bad_files(self):
        for value in ([], '', [''], [1], ['  ']):
            with self.subTest(value=value):
                self.primary['CFBundleIconFiles'] = value
                with self.assertRaises(ValueError): check_primary_icon(self.info)
    def test_valid_renditions(self):
        self.assertEqual(check_renditions(self.rows), [(120, 120), (180, 180), (1024, 1024)])
    def test_missing_each_size(self):
        for index in (1, 2, 3):
            with self.subTest(index=index):
                rows = copy.deepcopy(self.rows); del rows[index]
                with self.assertRaises(ValueError): check_renditions(rows)
    def test_unrelated_image(self):
        self.rows[2]['Name'] = 'Other'
        with self.assertRaises(ValueError): check_renditions(self.rows)
    def test_wrong_asset_type(self):
        self.rows[2]['AssetType'] = 'Image'
        with self.assertRaises(ValueError): check_renditions(self.rows)
    def test_cross_row_dimensions(self):
        self.rows[2]['PixelHeight'] = 1024
        self.rows[3]['PixelHeight'] = 180
        with self.assertRaises(ValueError): check_renditions(self.rows)
    def test_dimension_types(self):
        for value in ('180', True, None, 0, -180, 180.0):
            with self.subTest(value=value):
                self.rows[2]['PixelWidth'] = value
                with self.assertRaises(ValueError): check_renditions(self.rows)
    def test_missing_dimension(self):
        del self.rows[2]['PixelHeight']
        with self.assertRaises(ValueError): check_renditions(self.rows)
    def test_bad_json_shape(self):
        for value in ({}, None, [1], 'AppIcon'):
            with self.subTest(value=value):
                with self.assertRaises(ValueError): check_renditions(value)
    def test_extra_metadata(self):
        self.rows.extend([{'Name': 'AppIcon', 'AssetType': 'MultiSized Image'}, {'Name': 'Other'}])
        self.assertEqual(len(check_renditions(self.rows)), 3)
    def test_cli_binary_xml_and_fail_closed(self):
        script = Path(__file__).with_name('verify_icon.py')
        with tempfile.TemporaryDirectory() as folder:
            info = Path(folder) / 'Info.plist'; assets = Path(folder) / 'assets.json'
            assets.write_text(json.dumps(self.rows, separators=(',', ':')), encoding='utf-8')
            cmd = [sys.executable, str(script), '--info', str(info), '--assets', str(assets)]
            for fmt in (plistlib.FMT_BINARY, plistlib.FMT_XML):
                info.write_bytes(plistlib.dumps(self.info, fmt=fmt))
                run = subprocess.run(cmd, capture_output=True, text=True)
                self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            assets.write_text('{broken', encoding='utf-8')
            self.assertEqual(subprocess.run(cmd, capture_output=True).returncode, 1)
            assets.unlink()
            self.assertEqual(subprocess.run(cmd, capture_output=True).returncode, 1)
            info.write_bytes(b'not a plist')
            self.assertEqual(subprocess.run(cmd[:-2], capture_output=True).returncode, 1)


if __name__ == '__main__':
    unittest.main(verbosity=2)

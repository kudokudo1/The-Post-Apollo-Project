#!/usr/bin/env python3
import os
import sys
import unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_screen_color_picker as picker

class ColorPickerTests(unittest.TestCase):
    def test_exact_pixel_and_geometry(self):
        self.assertEqual(picker.geometry(b"-123,45 1x1"),"-123,45 1x1")
        self.assertEqual(picker.pixel(b"P6\n1 1\n255\n\x13\x42\xF5"),"#1342F5")
        for value in (b"0,0 2x1",b"0,0 1x1;echo",b"99,92 1x1\nextra"):
            with self.assertRaises(picker.PickError):picker.geometry(value)
        for value in (b"P6\n2 1\n255\n123456",b"P6\n1 1\n255\n1234",b"P6\n1 1\n255\n12"):
            with self.assertRaises(picker.PickError):picker.pixel(value)
    def test_fixed_single_pixel_pipeline(self):
        with patch.dict(os.environ,{"WAYLAND_DISPLAY":"fixture-only"}), patch.object(picker.shutil,"which",side_effect=["/fixture/slurp","/fixture/grim"]),patch.object(picker,"bounded_command",side_effect=[(0,b"8,-16 1x1"),(0,b"P6\n1 1\n255\n\x12\xAB\xCD")]) as run:
            self.assertEqual(picker.pick(),"#12ABCD")
            self.assertEqual(run.call_args_list[1].args[0],["/fixture/grim","-s","1","-g","8,-16 1x1","-t","ppm","-"])
            self.assertIn("-p",run.call_args_list[0].args[0])
        with patch.dict(os.environ,{"WAYLAND_DISPLAY":"fixture-only"}), patch.object(picker.shutil,"which",side_effect=["/fixture/slurp","/fixture/grim"]),patch.object(picker,"bounded_command",return_value=(1,b"")) as run:
            with self.assertRaises(picker.PickError) as error:picker.pick()
            self.assertEqual(error.exception.code,1);self.assertEqual(run.call_count,1)
        with patch.dict(os.environ,{"WAYLAND_DISPLAY":"fixture-only"}), patch.object(picker.shutil,"which",return_value=None):
            with self.assertRaises(picker.PickError) as error:picker.pick()
            self.assertEqual(error.exception.code,69)
    def test_bounded_child_output(self):
        self.assertEqual(picker.bounded_command([sys.executable,"-c","print('abc',end='')"],2,3),(0,b"abc"))
        with self.assertRaises(picker.PickError) as error:
            picker.bounded_command([sys.executable,"-c","print('x'*5000)"],2,64)
        self.assertEqual(error.exception.code,65)
        with self.assertRaises(picker.PickError) as error:
            picker.bounded_command([sys.executable,"-c","import time;time.sleep(20)"],.1,64)
        self.assertEqual(error.exception.code,70)

if __name__=="__main__":unittest.main()

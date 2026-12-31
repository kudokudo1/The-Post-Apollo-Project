import importlib.util
import base64
import os
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("camera_preview",ROOT/"scripts/camera/camera_preview.py")
preview=importlib.util.module_from_spec(spec);spec.loader.exec_module(preview)

class PreviewTests(unittest.TestCase):
    def test_real_bounded_mjpeg_frames(self):
        tool=shutil.which("ffmpeg")
        if not tool:self.skipTest("FFmpeg unavailable")
        proc=subprocess.Popen([tool,"-hide_banner","-loglevel","error","-f","lavfi","-i","testsrc=size=320x240:rate=5","-frames:v","3","-q:v","5","-threads","1","-f","image2pipe","-vcodec","mjpeg","pipe:1"],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL)
        try:
            frames=list(preview.jpeg_frames(proc))
            self.assertEqual(proc.wait(2),0)
            self.assertEqual(len(frames),3)
            for frame in frames:self.assertTrue(frame.startswith(b"\xff\xd8") and frame.endswith(b"\xff\xd9") and len(frame)<preview.MAX_FRAME)
        finally:preview.stop_process(proc);proc.stdout.close()

    def test_real_qr_decoder_if_available(self):
        tool=shutil.which("ffmpeg");library=os.environ.get("PA_TEST_ZBAR_LIBRARY") or preview.ctypes.util.find_library("zbar")
        if not tool or not library:self.skipTest("local optional QR decoder unavailable")
        # Synthetic QR generated offline by FFmpeg qrencodesrc. The
        # encoded PNG lets Fedora's ffmpeg-free test regardless of encoder support.
        qr_png=base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAKAAAACgCAIAAAAErfB6AAAACXBIWXMAAAABAAAAAQBPJcTWAAAC0UlEQVR4nO3d0W6DMBAF0SL1/3+ZvgdUrW52sRnNeU4TmpEl1zXmOM/zR1y/qy9AswwMZ2A4A8MZGM7AcAaGMzCcgeEMDGdguFLg4zjmr+Q/twvm16vK1tUr77P8G4h/O0cwnIHhDAxnYDgDw4WBR/eBFKeslblu5Trj32XuS2ictDuC4QwMZ2A4A8MZGM7AcJ2Bs8l9/MdG5eM2vKTGj6twBMMZGM7AcAaGMzAcPPCem2+eBA8sA8MZGM7AcAaGe3Fgj4+peHFgVRgYzsBwBoYzMFxn4IentZVV5esljV7khhN7RzCcgeEMDGdgOAPDhYH33BeR3VAaH+ay55fwwREMZ2A4A8MZGM7AcKXAGy6x3sruNxw9qGU5RzCcgeEMDGdgOAPDGRiu858NXWv9scofM9ePG72AbF9R8eutcATDGRjOwHAGhjMwXPjcpPhBRo2zyuwCup6t9M3LWn6qyBEMZ2A4A8MZGM7AcLOBR+fM2Q9mlxS/bPQbqHAEwxkYzsBwBoYzMNz6wI13b2brzA9vam+8f7VifWCNMjCcgeEMDGdguPD20Xi5uKJxVjm6xWJuJ4b7olVlYDgDwxkYzsBwYeD3Hqs9epRh5c1HV56vHMFwBoYzMJyB4QwMF95d+LDRPR7Ljwh3R4dyBoYzMJyB4QwMZ2C4Hf/Z0PhX2fLz3RtPV3TLjm4YGM7AcAaGMzBcZ+Bs9htPWefOH288oXv5NN4RDGdgOAPDGRjOwHAvDjz3rNF4MbxrFd21aFUZGM7AcAaGMzDciwN3HQgeP3qna1nbA8GVMzCcgeEMDGdguM7AD5+s3bXOHN+92bVdJHtNkSMYzsBwBoYzMJyB4cLAy49lGZ3EFs3t33AWrSoDwxkYzsBwBoYzMFz43KQ9LX+O6Nr3ueUIhjMwnIHhDAxnYDgDwxkYzsBwBoYzMJyB4QwMZ2A4A8MZGM7AcAaG+wPEYxl1GDcSVgAAAABJRU5ErkJggg==")
        args=[tool,"-hide_banner","-loglevel","error","-f","image2pipe","-i","pipe:0","-vf","scale=400:400:flags=neighbor,pad=640:480:(ow-iw)/2:(oh-ih)/2:white","-frames:v","1","-pix_fmt","gray","-threads","1","-f","rawvideo","pipe:1"]
        reply=subprocess.run(args,input=qr_png,capture_output=True,check=True)
        self.assertEqual(preview.decode_qr(reply.stdout,library),"Fixture-QR")
        self.assertIsNone(preview.decode_qr(bytes([255])*(640*480),library))
        with self.assertRaises(ValueError):preview.decode_qr(b"bad",library)

    def test_non_device_is_rejected(self):
        self.assertFalse(preview.native_node("/tmp/video9"))
        self.assertFalse(preview.native_node("/dev/null"))

if __name__=="__main__":unittest.main()

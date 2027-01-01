"""Exact local new-file receipt: path replacement, symlink and collision refusal."""
import os,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts/media'))
from credenza_new_file import selected,Refused

class NewFile(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name);self.folder=self.root/'selected';self.folder.mkdir()
        st=self.folder.stat();self.value={'folder':str(self.folder),'parent':[str(st.st_dev),str(st.st_ino)],'name':'file.md'}
    def test_exact_and_existing(self):
        with selected(self.value,{'.md'}) as path:path.write_bytes(b'fixture')
        self.assertEqual((self.folder/'file.md').read_bytes(),b'fixture')
        with self.assertRaises(Refused):
            with selected(self.value,{'.md'}):self.fail('collision admitted')
        self.assertEqual((self.folder/'file.md').read_bytes(),b'fixture')
    def test_symlink_and_replaced(self):
        moved=self.root/'moved';self.folder.rename(moved);self.folder.mkdir()
        with self.assertRaises(Refused):
            with selected(self.value,{'.md'}):self.fail('changed parent admitted')
        self.folder.rmdir();self.folder.symlink_to(moved,target_is_directory=True)
        with self.assertRaises(OSError):
            with selected(self.value,{'.md'}):self.fail('symlink admitted')
    def test_renamed_during_write_reports_uncertain(self):
        moved=self.root/'moved'
        with self.assertRaisesRegex(Refused,'CHECK OUTPUT BEFORE RETRY'):
            with selected(self.value,{'.md'}) as path:
                self.folder.rename(moved);self.folder.mkdir();path.write_bytes(b'fixture')
        self.assertEqual((moved/'file.md').read_bytes(),b'fixture');self.assertFalse((self.folder/'file.md').exists())
    def test_dangling_and_wrong_extension(self):
        (self.folder/'file.md').symlink_to(self.folder/'missing')
        with self.assertRaises(Refused):
            with selected(self.value,{'.md'}):self.fail('dangling destination admitted')
        with self.assertRaises(Refused):
            with selected({**self.value,'name':'file.mp4'},{'.md'}):self.fail('wrong extension admitted')

if __name__=='__main__':unittest.main()

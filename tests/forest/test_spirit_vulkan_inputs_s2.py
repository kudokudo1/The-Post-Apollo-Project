"""Offline candidate input-boundary tests; no Vulkan or actual device access."""
import hashlib
import json
import os
import stat
import unittest
from dataclasses import replace
from types import SimpleNamespace
from unittest.mock import patch

import spirit_vulkan_inputs_s2 as S
from h14d_resource_witness import Hold


class InputsTests(unittest.TestCase):
    def setUp(self):
        self.icd = {"file_format_version":"1.0.0",
                    "ICD":{"library_path":S.BUNDLE+"/"+S.DRIVER,
                           "api_version":"1.3.0"}}
        self.files = tuple(S.DriverFile(n, 1, "a"*64)
                           for n in (S.ICD,S.LOADER,S.DRIVER))

    def test_exact_input_inventory(self):
        self.assertEqual(S._inventory(self.files), {S.ICD,S.LOADER,S.DRIVER})
        for files in (self.files[:-1],self.files+(self.files[0],),
                      tuple(replace(f,size=S.MAX_BYTES) for f in self.files)):
            with self.assertRaises(Hold):
                S._inventory(files)
        for name in ("../libvulkan.so.1","layer.json","/libfoo.so","libfoo.so/other"):
            with self.assertRaises(Hold):
                S.DriverFile(name,1,"a"*64)

    def test_single_absolute_icd(self):
        S.verify_icd(json.dumps(self.icd).encode())
        for path in ("libvulkan_radeon.so","/usr/lib64/libvulkan_radeon.so",
                     S.BUNDLE+"/other.so"):
            changed={**self.icd,"ICD":{**self.icd["ICD"],"library_path":path}}
            with self.assertRaises(Hold):
                S.verify_icd(json.dumps(changed).encode())
        with self.assertRaises(Hold):
            S.verify_icd(b'{"file_format_version":"1.0.0","ICD":{},"ICD":{}}')
        with self.assertRaises(Hold):
            S.verify_icd(json.dumps({**self.icd,"layer":{}}).encode())

    def test_pinned_file_bytes_and_identity(self):
        data=b"fixture"
        item=S.DriverFile(S.LOADER,len(data),hashlib.sha256(data).hexdigest())
        st=SimpleNamespace(st_mode=stat.S_IFREG|0o444,st_uid=0,st_nlink=1,
                           st_dev=2,st_ino=3,st_size=len(data),st_mtime_ns=10,st_ctime_ns=10)
        with patch.object(S,"_deadline"),patch.object(S.os,"open",return_value=7), \
             patch.object(S.os,"close") as close,patch.object(S.os,"fstat",return_value=st), \
             patch.object(S.os,"stat",return_value=st), \
             patch.object(S.os,"read",side_effect=[data,b""]):
            S._read_pinned(9,item,100)
            close.assert_called_once_with(7)
        for changed in (replace(item,sha256="0"*64),replace(item,size=999)):
            with patch.object(S,"_deadline"),patch.object(S.os,"open",return_value=7), \
                 patch.object(S.os,"close"),patch.object(S.os,"fstat",return_value=st), \
                 patch.object(S.os,"stat",return_value=st), \
                 patch.object(S.os,"read",side_effect=[data,b""]),self.assertRaises(Hold):
                S._read_pinned(9,changed,100)

    def test_device_dac_uses_dedicated_credentials_and_exact_node(self):
        st=SimpleNamespace(st_mode=stat.S_IFCHR|0o660,st_dev=2,st_ino=3,
                           st_rdev=os.makedev(226,128))
        args=dict(uid=100,gid=101,render_minor=128,original_node=(2,3,st.st_rdev))
        with patch.object(S.os,"getresuid",return_value=(100,)*3), \
             patch.object(S.os,"getresgid",return_value=(101,)*3), \
             patch.object(S.os,"getgroups",return_value=[]) as groups, \
             patch.object(S.os,"open",return_value=9),patch.object(S.os,"close"), \
             patch.object(S.os,"listdir",return_value=["renderD128"]), \
             patch.object(S.os,"stat",return_value=st), \
             patch.object(S.os,"access",return_value=True) as access:
            S.verify_device_dac(**args)
            access.assert_called_once_with("renderD128",os.R_OK|os.W_OK,dir_fd=9,
                                           effective_ids=True,follow_symlinks=False)
            access.return_value=False
            with self.assertRaisesRegex(Hold,"DAC_HOLD"):
                S.verify_device_dac(**args)
            groups.return_value=[44]
            with self.assertRaisesRegex(Hold,"DEDICATED_IDENTITY"):
                S.verify_device_dac(**args)

    def test_environment_exact_no_ambient_loader_settings(self):
        base={"PATH":"/usr/bin:/bin","HOME":"/scratch"}
        env={**base,"VK_DRIVER_FILES":S.BUNDLE+"/"+S.ICD,
             "VK_LOADER_LAYERS_DISABLE":"*","LD_LIBRARY_PATH":S.BUNDLE,
             "OLLAMA_VULKAN":"1","GGML_VK_VISIBLE_DEVICES":"0"}
        S.verify_provider_environment(env,base)
        for changed in ({**env,"VK_ADD_DRIVER_FILES":"/tmp/other.json"},
                        {**env,"GGML_VK_VISIBLE_DEVICES":"1"},
                        {**env,"LD_PRELOAD":"/tmp/other.so"}):
            with self.assertRaises(Hold):
                S.verify_provider_environment(changed,base)
        with self.assertRaises(Hold):
            S.verify_provider_environment(env,{**base,"VK_LAYER_PATH":"/tmp"})


if __name__=="__main__":
    unittest.main()

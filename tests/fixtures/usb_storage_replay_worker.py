#!/usr/bin/env python3
"""Private test-only source, using the actual watcher with a synthetic attachment."""
import importlib.util, os, sys, time
from pathlib import Path
root=Path(os.environ['PA_USB_REPLAY_REPO'])
spec=importlib.util.spec_from_file_location('usb_inventory',root/'services/media/UsbStorageInventory.py')
watch=importlib.util.module_from_spec(spec);spec.loader.exec_module(watch)
if sys.argv[1:]!=['--watch']:
    raise SystemExit(65)
packet={'version':1,'ok':True,'devices':[{'id':'a'*64,'mountState':'mounted'}]}
for snapshot in watch.watch_packets(lambda:packet,pause=lambda _:time.sleep(.20)):
    print(snapshot,flush=True)

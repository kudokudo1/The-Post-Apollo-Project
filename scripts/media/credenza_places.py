#!/usr/bin/python3
"""Resolve the existing user's canonical Pictures place without reading contents."""
import json
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'camera'))
from camera_cli import picture_directory,safe_user_folder

if __name__=='__main__':
    # Camera already owns the bounded, non-executable XDG Pictures config
    # parser and its public-home/no-symlink directory policy. Do not create
    # a missing XDG directory or invent a physical-media receipt.
    folder=safe_user_folder(picture_directory())
    print(json.dumps({'pictures':str(folder) if folder else ''},ensure_ascii=True))

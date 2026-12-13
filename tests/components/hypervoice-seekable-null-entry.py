#!/usr/bin/env python3
"""CI-only entry point. Same production worker, real mpv with null output."""
import importlib.util
from pathlib import Path
import shutil
import signal
import sys
spec=importlib.util.spec_from_file_location("seekable",Path(__file__).with_name("seekable-original.py"))
worker=importlib.util.module_from_spec(spec)
spec.loader.exec_module(worker)
worker.parent_guard(worker.os.getppid())
signal.signal(signal.SIGTERM,worker.stop_handler)
signal.signal(signal.SIGINT,worker.stop_handler)
sys.exit(worker.exit_with_custody(lambda: worker.session(shutil.which("mpv"),output="null")))

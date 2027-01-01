"""Existing canonical XDG Pictures place discovery; no directory creation."""
import json,os,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
class Places(unittest.TestCase):
    def test_existing_custom_default_and_refusal(self):
        with tempfile.TemporaryDirectory() as temp:
            home=Path(temp);config=home/'.config';config.mkdir()
            env=dict(os.environ,HOME=str(home),XDG_CONFIG_HOME=str(config))
            def query():
                r=subprocess.run(['/usr/bin/python3','-B',str(ROOT/'scripts/media/credenza_places.py')],env=env,capture_output=True,check=True)
                return json.loads(r.stdout)['pictures']
            self.assertEqual(query(),'');self.assertFalse((home/'Pictures').exists())
            (home/'Pictures').mkdir();self.assertEqual(query(),str(home/'Pictures'))
            custom=home/'My Pictures';custom.mkdir();cfg=config/'user-dirs.dirs';cfg.write_text('XDG_PICTURES_DIR="$HOME/My Pictures"\n')
            self.assertEqual(query(),str(custom))
            marker=home/"fixture-not-executed";cfg.write_text(f'XDG_PICTURES_DIR="$(touch {marker})"\n')
            self.assertEqual(query(),str(home/'Pictures'));self.assertFalse(marker.exists())
            cfg.write_text('XDG_PICTURES_DIR="$HOME/redirect"\n');(home/'redirect').symlink_to(custom,target_is_directory=True)
            self.assertEqual(query(),str(home/'Pictures'))
if __name__=='__main__':unittest.main()

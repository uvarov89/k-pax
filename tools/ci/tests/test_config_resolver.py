import sys, unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"wrappers"/"scripts"))
from config_patch import run_bash_resolve
import subprocess
class ConfigResolverTest(unittest.TestCase):
    def test_known_kind(self):
        self.assertEqual(run_bash_resolve("singbox")["PATH"],"/etc/sing-box/config.json")
    def test_invalid_kind(self):
        with self.assertRaises(subprocess.CalledProcessError):
            run_bash_resolve('invalid"kind')
if __name__ == "__main__": unittest.main()

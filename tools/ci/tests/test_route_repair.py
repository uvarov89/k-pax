import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"wrappers"/"scripts"))
from route_repair import apply, TX_BASE, TX_ACTION, READ_ENTRY
class RepairTests(unittest.TestCase):
    def test_fixed_remote_code_compiles(self):
        compile(TX_BASE+TX_ACTION,"remote","exec")
        compile(READ_ENTRY,"entry","exec")
    def test_bad_digest_fails_before_remote(self):
        def forbidden(*a,**k): self.fail("remote must not be called")
        with self.assertRaises(ValueError):
            apply(forbidden,forbidden,{},"pl","de","a"*64,"b"*64,"c"*64,{}, {})
if __name__=="__main__": unittest.main()

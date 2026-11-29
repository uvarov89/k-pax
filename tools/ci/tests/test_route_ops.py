import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"wrappers"/"scripts"))
from route_ops import recovery_plan,matches
UID="a"*64
def fixtures():
    u={"name_hash":"b"*64,"uuid_hash":UID,"flow":"vision","named":True,"customer_name":False}
    def exitnode(users):
        return {"hash":"fixture","inbounds":[{"port":443,"reality":True,"users":users}],"outbounds":[]}
    def front():
        return {"hash":"front","inbounds":[],"outbounds":[{"tag":"to-"+t,"uuid_hash":UID,"flow":"vision"} for t in ("de","fi","pl")]}
    return {"ru":front(),"ru2":front(),"de":exitnode([u.copy()]),"fi":exitnode([u.copy()]),"pl":exitnode([])}
class TestPlan(unittest.TestCase):
    def test_fronts_distinguish_ru_and_ru2(self):
        from route_ops import FRONTS, EXITS
        self.assertIn("ru", FRONTS)
        self.assertIn("ru2", FRONTS)
        self.assertNotEqual(FRONTS["ru"], FRONTS["ru2"])
        for t in EXITS:
            # Labels used by PROBE lines must stay distinct per front+exit.
            self.assertNotEqual(f"ru-{t}", f"ru2-{t}")
            self.assertNotEqual(f"direct-{t}", f"ru-{t}")

    def test_valid(self):
        source,digest=recovery_plan(fixtures(),"pl",set())
        self.assertEqual(source,"de"); self.assertEqual(len(digest),64)
    def test_customer_refused(self):
        with self.assertRaises(ValueError): recovery_plan(fixtures(),"pl",{UID})
    def test_kp_named_non_customer_allowed(self):
        s=fixtures()
        for k in ("de","fi"):
            s[k]["inbounds"][0]["users"][0]["customer_name"]=True
        source,digest=recovery_plan(s,"pl",set())
        self.assertEqual(source,"de"); self.assertEqual(len(digest),64)
    def test_disagreement_refused(self):
        s=fixtures();s["ru2"]["outbounds"][2]["uuid_hash"]="c"*64
        with self.assertRaises(ValueError): recovery_plan(s,"pl",set())
    def test_existing_refused(self):
        s=fixtures();s["pl"]["inbounds"][0]["users"]=copy.deepcopy(s["de"]["inbounds"][0]["users"])
        with self.assertRaises(ValueError): recovery_plan(s,"pl",set())
    def test_no_authority_refused(self):
        s=fixtures()
        for k in ("de","fi"): s[k]["inbounds"][0]["users"]=[]
        with self.assertRaises(ValueError): recovery_plan(s,"pl",set())
    def test_digest_changes(self):
        s=fixtures();d=recovery_plan(s,"pl",set())[1];s["pl"]["hash"]="changed"
        self.assertNotEqual(d,recovery_plan(s,"pl",set())[1])
if __name__=="__main__": unittest.main()

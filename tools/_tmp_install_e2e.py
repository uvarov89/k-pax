from pathlib import Path
p = Path("/tmp/e2e_vpn.sh")
d = Path("/usr/local/lib/kpax-ci/scripts/e2e_vpn.sh")
d.write_bytes(p.read_bytes().replace(b"\r\n", b"\n").replace(b"\r", b"\n"))
d.chmod(0o755)
print("ok")

import os, resource, signal, subprocess, sys, tempfile
from pathlib import Path

exe = str(Path(sys.argv[1]).resolve())
root = Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory(prefix="forja-export-qa-") as tmp:
    t = Path(tmp)
    env = dict(os.environ, FORJA_TEST="1", XDG_DATA_HOME=str(t/"data"),
               XDG_CONFIG_HOME=str(t/"config"), XDG_CACHE_HOME=str(t/"cache"))
    def restrict():
        signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
        resource.setrlimit(resource.RLIMIT_FSIZE, (1024,1024))
    def run(name, limited=False):
        cmd=[exe,"--headless","--path",str(root/"editor"),"-s",
             str(root/"tests/quality_pack_limit.gd"),"--",str(t/name)]
        a=subprocess.run(cmd,env=env,check=True,capture_output=True,text=True,
                         preexec_fn=restrict if limited else None)
        print(a.stdout)
        return a.stdout
    assert "PACK SUCCESS=true ORIGINAL_UNCHANGED=true" in run("normal")
    out=run("limitado",True)
    assert "FILE IDLE.tres 1024" in out
    assert "PACK SUCCESS=false ORIGINAL_UNCHANGED=true" in out

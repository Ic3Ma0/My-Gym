"""Verify both offline indices against the actual packaged skeletons, not an upstream checkout."""
import base64
import csv
import hashlib
import json
import zlib
from functools import lru_cache
from pathlib import Path

base = Path("assets/motion-b")
old = json.loads((base / "catalog.js").read_text().split("=",1)[1])
new = json.loads((base / "extra-index.js").read_text().strip().removeprefix("Object.assign(clips,").removesuffix(")"))
assert len(old)==108 and not old.keys() & new.keys()
expected = {r["id"]+"-"+sex for r in csv.DictReader(Path("tools/catalog/coverage.tsv").open(),delimiter="\t")
            for sex in ("male","female") if r[sex]=="ok"}
assert set(new)==expected

@lru_cache(48)
def files(name):
    register=(base/(name+".js")).read_text().strip()
    assert register.startswith("register(") and register.endswith(")")
    return {k:zlib.decompress(base64.b64decode(v)) for k,v in json.loads(register[9:-1]).items()}

def check(key,deps):
    sex=key.rsplit("-",1)[1]
    assert sex==deps[0] and ("skins/"+sex+".jpg") in files(sex)
    blob=files(deps[1])["clips/"+key+".bin"]
    assert blob[:4]==b"TTF1"
    offset=int.from_bytes(blob[4:8],"little")
    h=json.loads(blob[8:offset])
    rig=h["rig"]
    assert rig.endswith("-"+sex) and rig in deps
    parts=files(rig)
    assert hashlib.sha256(parts["rigs/"+rig+".bin"]).hexdigest()==h["rigHash"], key
    assert all(offset+pos+size<=len(blob) for pos,size in h["layout"].values())
    needed={h.get("prop"),h.get("stationary"),*h.get("rigid",[]),*(p[0] for p in h.get("pieces",[]))}-{None}
    available={f for dep in deps[2:] if dep!=rig for f in files(dep)}
    assert available=={"equipment/"+k+ext for k in needed for ext in (".bin",".json")},key
    return rig

for index in [old,new]:
    rigs=[check(k,deps) for k,(_,deps) in index.items()]
    print(len(index),"matched. Overhead male/female",rigs.count("body-overhead-male"),rigs.count("body-overhead-female"))

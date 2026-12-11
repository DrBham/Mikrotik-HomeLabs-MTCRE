"""Export one lab's topology from the working GNS3 project into GNS3/<LAB>/<LAB>.gns3.

The working project (MTCRE-HomeLab) holds every lab zone. Each lab gets its own copy with a new
project id, only its nodes, the links between them, and the notes inside its zone.

Usage:
  python Export-LabTopology.py LAB-01 --nodes CHR-R1 CHR-R2 CHR-R3 PC1 PC2 PC3 \
      --drop-link CHR-R1:ether5 --drop-note "/32 pair"
"""
import argparse, json, re, uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SRC = ROOT.parent / "MTCRE-HomeLab" / "MTCRE-HomeLab.gns3"
MARGIN = 300  # notes this far around the lab's nodes count as part of its zone

ap = argparse.ArgumentParser()
ap.add_argument("lab")
ap.add_argument("--nodes", nargs="+", required=True)
ap.add_argument("--drop-link", nargs="*", default=[], help="NODE:PORT label of links to leave out")
ap.add_argument("--drop-note", nargs="*", default=[], help="text of notes to leave out")
a = ap.parse_args()

p = json.loads(SRC.read_text(encoding="utf-8"))
t = p["topology"]
names = {n["node_id"]: n["name"] for n in t["nodes"]}
missing = set(a.nodes) - set(names.values())
assert not missing, f"nodes not in project: {missing}"

t["nodes"] = [n for n in t["nodes"] if n["name"] in a.nodes]
keep = {n["node_id"] for n in t["nodes"]}

def dropped(link):
    return any(f'{names[e["node_id"]]}:{e["label"]["text"]}' in a.drop_link for e in link["nodes"])

t["links"] = [l for l in t["links"] if all(e["node_id"] in keep for e in l["nodes"]) and not dropped(l)]

xs = [n["x"] for n in t["nodes"]]; ys = [n["y"] for n in t["nodes"]]
box = (min(xs) - MARGIN, min(ys) - MARGIN, max(xs) + MARGIN, max(ys) + MARGIN)

def text(d):
    return " ".join(re.findall(r">([^<]+)<", d["svg"])).strip()

t["drawings"] = [d for d in t["drawings"]
                 if box[0] <= d["x"] <= box[2] and box[1] <= d["y"] <= box[3]
                 and text(d) not in a.drop_note]

p["project_id"] = str(uuid.uuid4())
p["name"] = a.lab
# New ids for every node, link and note: the GNS3 server keys nodes by id across projects,
# so a copy that reuses the working project's ids fails with "nio not found".
old = [n["node_id"] for n in t["nodes"]] + [l["link_id"] for l in t["links"]] + [d["drawing_id"] for d in t["drawings"]]
s = json.dumps(p, indent=4)
for i in old:
    s = s.replace(i, str(uuid.uuid4()))
out = ROOT / a.lab / f"{a.lab}.gns3"
out.parent.mkdir(exist_ok=True)
out.write_text(s, encoding="utf-8")
p = json.loads(s); t = p["topology"]; keep = {n["node_id"] for n in t["nodes"]}

# self-check: every link endpoint is a kept node
assert all(e["node_id"] in keep for l in t["links"] for e in l["nodes"])
print(f"{out.name}: {len(t['nodes'])} nodes, {len(t['links'])} links, {len(t['drawings'])} notes")

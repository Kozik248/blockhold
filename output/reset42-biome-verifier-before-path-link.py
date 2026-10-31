from pathlib import Path
import sys,zipfile,hashlib,shutil
R=Path(r"D:\GoDot\blockhold");sys.path.insert(0,str(R/"tools"))
from run_checkpointed_regression import read,atomic_json,sources,digest,validate_part
from prepare_cpu_snapshot import auxiliary,validate_uids
files=[]
def verify(name,counts):
 mp=R/"output"/(name+"-manifest.json");m=read(mp);P=Path(m["root"]);assert sources(P)==m["source_sha256"] and auxiliary(P)==m["auxiliary_sha256"];validate_uids(P);files.append(mp);rows=[];images=[]
 assert read(R/"output"/(name+"-controller.json"))=={"headless":0,"gpu":0};files.append(R/"output"/(name+"-controller.json"))
 for group,count in counts.items():
  rp=P/"output"/(name+"-"+group+".json");d=read(rp);assert d["completed"]==d["selected"]==d["passed"]==count and d["failed"]==0 and d["run_passed"] and d["source_changed"] is False;files.append(rp)
  for part in d["parts"]:
   assert validate_part(Path(part["report"]),part["test"],m["source_sha256"],P)==part and part["passed"] and not part["result"]["script_errors"]
   files.append(Path(part["report"]));files.extend(Path(x) for x in part["evidence_sha256"]);rows.append(dict(group=group,test=part["test"],summary=part["result"]["summary"]));images.extend(part["result"]["png_artifacts"])
 return m,rows,images
first,first_rows,first_images=verify("reset42-biome-palette",{"headless":11,"gpu":3})
m,rows,images=verify("reset42-biome-caps-final",{"headless":6,"gpu":3});P=Path(m["root"]);assert len(m["source_sha256"])==718 and len(m["auxiliary_sha256"])==667
vp=R/"output/reset42-biome-caps-visual-review.json";review=read(vp);actual={x["snapshot"]:digest(x["snapshot"]) for x in images if Path(x["snapshot"]).name.startswith(("biome-editor-","biome-preview-","biome-trial-"))};assert len(actual)==24 and review["reviewed"] and review["directly_reviewed"]==actual;files.append(vp)
for path,sha in actual.items():assert digest(P/"output"/Path(path).name)==sha
base=read(R/"output/reset42-current714-generated-project-manifest.json");assert sources(R)==base["source_sha256"]
changed={n for n,h in m["source_sha256"].items() if base["source_sha256"].get(n)!=h}
allowed={"scripts/system/map_biome.gd","scripts/system/map_draft.gd","scripts/system/map_project.gd","scripts/system/map_definition.gd","scripts/system/map_playtest.gd","scripts/world/voxel_world_manager.gd","scripts/world/voxel_generation_job.gd","scripts/world/voxel_chunk_mesher.gd","scripts/world/world_save_serializer.gd","scripts/ui/map_preview.gd","scripts/ui/map_editor_tools.gd","scripts/ui/terrain_editor_canvas.gd","scripts/ui/terrain_file_tool.gd","scripts/ui/map_project_browser.gd","tests/map_biome_project_test.gd","tests/map_biome_playtest_test.gd","tests/map_biome_playtest_render_test.gd","tests/map_generate_project_test.gd","tests/run_regression.ps1"}
assert changed==allowed and set(base["source_sha256"]).issubset(m["source_sha256"])
for tag,manifest in [("preliminary",first),("final",m)]:
 zpath=R/("output/reset42-biome-caps-"+tag+"-sources.zip");hashes=manifest["source_sha256"]|manifest["auxiliary_sha256"];root=Path(manifest["root"])
 with zipfile.ZipFile(zpath,"x",zipfile.ZIP_DEFLATED) as z:
  for n in hashes:z.write(root/n,n)
 with zipfile.ZipFile(zpath) as z:
  assert z.testzip() is None and set(z.namelist())==set(hashes)
  for n,sha in hashes.items():assert hashlib.sha256(z.read(n)).hexdigest()==sha
 files.append(zpath)
for n in changed:
 shutil.copy2(P/n,R/n)
 if (P/(n+".uid")).exists():shutil.copy2(P/(n+".uid"),R/(n+".uid"))
assert sources(R)==m["source_sha256"] and auxiliary(R)==m["auxiliary_sha256"];validate_uids(R)
m.update(root=str(R));cp=R/"output/reset42-current718-biome-caps-manifest.json";atomic_json(cp,m);files.append(cp)
sourcezip=R/"output/reset42-current718-biome-caps-sources.zip";shutil.copy2(R/"output/reset42-biome-caps-final-sources.zip",sourcezip)
i=read(R/"output/reset42-current714-native-inventory.json");i["headless_tests"] += ["map_biome_project_test.gd","map_biome_playtest_test.gd"];i["gpu_tests"].append("map_biome_playtest_render_test.gd");i.update(source_count=718,total=sum(len(i[k]) for k in ["headless_tests","gpu_tests","long_tests"]),scope="Inventory506 only351CPU150GPU5long; final6CPU3GPU accepted. Full frozen714503 remains separate.");assert i["total"]==506;ip=R/"output/reset42-current718-native-inventory.json";atomic_json(ip,i);files.append(ip)
ep=R/"output/reset42-biome-caps-evidence.zip";files=list(dict.fromkeys(files))
with zipfile.ZipFile(ep,"x",zipfile.ZIP_DEFLATED) as z:
 for p in files:z.write(p,p.relative_to(R).as_posix())
with zipfile.ZipFile(ep) as z:
 assert z.testzip() is None
 for p in files:assert hashlib.sha256(z.read(p.relative_to(R).as_posix())).hexdigest()==digest(p)
ap=R/"output/reset42-biome-caps-acceptance.json";atomic_json(ap,dict(completed=True,passed=True,source_count=718,auxiliary_count=667,cpu_suites=6,gpu_suites=3,preliminary_cpu_suites=11,preliminary_gpu_suites=3,rows=rows,preliminary_rows=first_rows,png_integrity_verified=len(images),new_images_directly_reviewed=24,source_archive_sha256=digest(sourcezip),evidence_sha256=digest(ep),whole_plan_completed=False,scope="Original Blockhold exposed Dirt cap palettes; unchanged default legacy envelopes and physics; strict projectv3/sourcev2, shared history, frozen export/import/browser, private3D exact terrain, real trials/return, ordinary save palette restore, corrupted restore preflight, maximum-height layer behavior. Not full biomes, measured reference pixels, vegetation variants, whole party or whole plan."))
s=read(R/"output/autonomous-resume-state.json");s.update(current_source_manifest=str(cp.relative_to(R)),current_source_archive=str(sourcezip.relative_to(R)),current_native_inventory=str(ip.relative_to(R)),last_acceptance_report=str(ap.relative_to(R)),main_source_count=718,main_auxiliary_count=667);s["candidate_biome_final42"].update(completed=True,main_integrated=True,passed=True,acceptance=str(ap.relative_to(R)));s["candidate_biome42"].update(completed=True,passed=True,main_integrated=False);atomic_json(R/"output/autonomous-resume-state.json",s)
with (R/s["resume_guide"]).open("a",encoding="utf-8") as f:f.write("\nMAIN718 surface palettes ACCEPTED6CPU3GPU24newactualimages; preliminary71811CPU3GPU separate. Canonical output/reset42-current718-biome-caps-manifest.json, inventory506 only. Windows718 still pending independent export acceptance. Frozen714503 preserved. No fullbiome/referencepixel/M10/wholeplan claim.\n")
print("Accepted MAIN7186CPU3GPU24actualimages; preliminary11CPU3GPU retained; inventory506 only.")

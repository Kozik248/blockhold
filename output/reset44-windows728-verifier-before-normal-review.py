from pathlib import Path
import sys,re,zipfile,hashlib,struct,zlib
R=Path(r"D:\GoDot\blockhold");sys.path.insert(0,str(R/"tools"))
from run_checkpointed_regression import read,atomic_json,digest,sources
from prepare_cpu_snapshot import auxiliary,validate_uids
B=R/"output/builds/windows/reset44-windows728-minimap-initial-v1";bp=B/"build-manifest.json";m=read(bp);canonical=read(R/"output/reset44-current728-minimap-initial-manifest.json");P=Path(m["source_root"])
assert m["state"]=="export_and_runtime_smoke_passed" and m["full_source_count"]==728 and sources(P)==m["full_source_sha256"]==canonical["source_sha256"] and auxiliary(P)==canonical["auxiliary_sha256"];validate_uids(P)
assert m["normal_and_instrumented_binaries_identical"] and m["normal_snapshot_still_matches_inputs"] and not m["normal_pack_contains_smoke_harness"] and m["installed_engine_and_templates_unchanged"]
hp=R/"output/reset42-camera-export-v2-harness.gd";old=hp;assert digest(hp)==m["smoke_harness_sha256"]==digest(R/"tools/release_smoke.gd")
prior_build=read(R/"output/builds/windows/reset42-windows722-authored-view-v2/build-manifest.json");assert prior_build["smoke_harness_sha256"]==m["smoke_harness_sha256"]
for name,v in m["normal_export_files"].items():assert digest(B/"game"/name)==v["sha256"]
assert digest(m["normal_bundle"]["path"])==m["normal_bundle"]["sha256"]
with zipfile.ZipFile(m["normal_bundle"]["path"]) as z:
 assert z.testzip() is None
 for name in z.namelist():
  if not name.endswith("/"):assert hashlib.sha256(z.read(name)).hexdigest()==digest(B/"game"/Path(name).relative_to("Blockhold"))
for group,count in [("headless",538),("gpu",576)]:
 v=m["smoke_"+group];d=read(v["report"]);assert digest(v["report"])==v["sha256"] and d["passed"] and d["failures"]==0 and d["checks"]==count and not d["facts"]["editor_feature"]
 assert d["facts"]["authored_start_view"]["scales"]==[0.75,1.0,1.25,1.5]
 f=d["facts"]["object_bounds_diagnostic"];assert f["has_bounds"] and f["model_top_y"]>23.8 and f["strict_enclosure"] and f["all_model_corners_in_camera"]
 for name in ["map_history_shortcuts","material_sampler","project_rules","generated_project","biome_project","authored_start_view"]:assert all(value for value in d["facts"][name].values() if isinstance(value,bool))
 for log in ["engine.log","process.log"]:assert not re.search(r"^ERROR:|SCRIPT ERROR",(Path(v["report"]).parent/log).read_text(encoding="utf-8-sig",errors="replace"),re.M)
a=read(B/"evidence/pack-audit.json");prior_a=read(R/"output/builds/windows/reset42-windows722-authored-view-v2/evidence/pack-audit.json");assert a["passed"] and not a["forbidden"] and a["entry_count"]==390 and set(a["entries"])==set(prior_a["entries"])
assert len(m["normal_boot_frames"])==12
for frame in m["normal_boot_frames"]:assert digest(frame["path"])==frame["sha256"]
assert digest(B/"game/CHANGELOG.md")==digest(P/"docs/project/CHANGELOG.md") and digest(B/"game/AUDIO_PROVENANCE.md")==digest(P/"audio/PROVENANCE.md")
review=read(R/"output/reset44-windows728-review-pending.json");assert review["reviewed"] and len(review["direct"])==15 and len(review["same"])==21
images=list((B/"evidence/smoke-gpu").glob("*.png"));assert len(images)==36 and {str(p):digest(p) for p in images}==review["direct"]|{n:v["sha256"] for n,v in review["same"].items()}
for n,v in review["same"].items():assert digest(n)==digest(v["previous"])==v["sha256"]
normal=B/"evidence/normal-boot/frame00000000.png";prior=read(R/"output/reset42-windows722-visual-review.json");old_normal=next(Path(k) for k in prior["images"] if Path(k).name==normal.name);assert digest(normal)==digest(old_normal)==prior["images"][str(old_normal)]
# Validate PNG chunk CRCs and actual decompressed RGB(A) scanline lengths.
def png(p):
 raw=p.read_bytes();assert raw[:8]==b"\x89PNG\r\n\x1a\n";offset=8;compressed=[];header=None;ended=False
 while offset<len(raw):
  size=struct.unpack_from(">I",raw,offset)[0];tag=raw[offset+4:offset+8];data=raw[offset+8:offset+8+size];crc=struct.unpack_from(">I",raw,offset+8+size)[0];assert zlib.crc32(tag+data)&0xffffffff==crc;offset+=size+12
  if tag==b"IHDR":header=struct.unpack(">IIBBBBB",data)
  if tag==b"IDAT":compressed.append(data)
  if tag==b"IEND":assert size==0 and offset==len(raw);ended=True
 assert ended and header is not None;w,h,depth,color,compression,filtering,interlace=header;assert depth==8 and color in [2,6] and compression==filtering==interlace==0;assert len(zlib.decompress(b"".join(compressed)))==h*(1+w*(3 if color==2 else 4))
for p in images+[Path(x["path"]) for x in m["normal_boot_frames"]]:png(p)
vp=R/"output/reset44-windows728-visual-review.json";atomic_json(vp,dict(reviewed=True,images={str(p):digest(p) for p in images+[normal]},directly_reviewed=review["direct"],identical_to_prior_review=review["same"]|{str(normal):{"previous":str(old_normal),"sha256":digest(normal)}},scope=review["scope"]+" Normal startup first image exact-byte previously accepted frame; all12normalframe PNGs decoded and CRC-verified."))
files=[R/"output/reset44-windows726-visual-review.json",R/"output/reset44-current728-minimap-initial-manifest.json",bp,vp,R/"output/reset44-windows728-review-pending.json",R/"output/reset42-windows722-visual-review.json",R/"output/reset44-windows728-started.json",old,hp,R/"output/reset42-authored-view-acceptance.json"]+[p for p in (B/"evidence").rglob("*") if p.is_file()]

ep=R/"output/reset44-windows728-release-evidence.zip"
files=list(dict.fromkeys(files))
with zipfile.ZipFile(ep,"x",zipfile.ZIP_DEFLATED) as z:
 for p in files:z.write(p,p.relative_to(R).as_posix())
with zipfile.ZipFile(ep) as z:
 assert z.testzip() is None and len(z.namelist())==len(set(z.namelist()))
 for p in files:assert hashlib.sha256(z.read(p.relative_to(R).as_posix())).hexdigest()==digest(p)
ap=R/"output/reset44-windows728-release-acceptance.json";atomic_json(ap,dict(completed=True,passed=True,source_count=728,cpu_checks=538,gpu_checks=576,pack_entries=390,normal_boot_frames=12,reviewed_images=37,visual_direct_review=15,visual_identical_previous=22,all_previous718_harness_preserved=True,normal_bundle=m["normal_bundle"],build_manifest=str(bp),evidence_sha256=digest(ep),clean_second_computer_tested=False,whole_plan_completed=False))
s=read(R/"output/autonomous-resume-state.json");s["candidate_windows728_44"].update(completed=True,passed=True,acceptance=str(ap.relative_to(R)));s["latest_windows_acceptance"]=str(ap.relative_to(R));atomic_json(R/"output/autonomous-resume-state.json",s)
with (R/s["resume_guide"]).open("a",encoding="utf-8") as f:f.write("\nWindows728 independently accepted538CPU576GPU390PCK12normalframes37images15direct22same726_or722. Entire722 harness unchanged, source/UID/ZIP/PCK/PNGCRC+decoded scanlines verified. 728 includes accepted minimap initialization; compiled harness is unchanged722, with first-slice native coverage separate. No wholeplan completion.\n")
print("Windows728 independently accepted538CPU576GPU390PCK37images; full515 matrix separate.")

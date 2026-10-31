"""Verify packed terrain UV coordinates as inert installed metadata, never shader pixels/runtime appearance."""
from __future__ import annotations
import argparse,hashlib,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
OWNER='.VoxelMeshInfo'
SIGNATURES={'get_type':'200008','get_variante':'200008','GetUv':'2002011011809908'}
SHAPES={'get_type': [('ldarg.0', None),
              ('ldfld', '.VoxelMeshInfo::typeVariante'),
              ('ldc.i4.4', None),
              ('shr', None),
              ('ldc.i4.s', 15),
              ('and', None),
              ('ret', None)],
 'get_variante': [('ldarg.0', None),
                  ('ldfld', '.VoxelMeshInfo::typeVariante'),
                  ('ldc.i4.s', 15),
                  ('and', None),
                  ('ret', None)],
 'GetUv': [('ldarg.2', None),
           ('brfalse', 3),
           ('br', 18),
           ('ldarg.1', None),
           ('ldarg.0', None),
           ('ldfld', '.VoxelMeshInfo::typeVariante'),
           ('ldc.i4.s', 15),
           ('and', None),
           ('conv.r4', None),
           ('stfld', 'UnityEngine.Vector2::x'),
           ('ldarg.1', None),
           ('ldarg.0', None),
           ('ldfld', '.VoxelMeshInfo::typeVariante'),
           ('ldc.i4.4', None),
           ('shr', None),
           ('conv.r4', None),
           ('stfld', 'UnityEngine.Vector2::y'),
           ('br', 49),
           ('ldarg.1', None),
           ('ldarg.0', None),
           ('ldfld', '.VoxelMeshInfo::typeVariante'),
           ('ldc.i4.3', None),
           ('and', None),
           ('ldarg.0', None),
           ('ldfld', '.VoxelMeshInfo::typeVariante'),
           ('ldc.i4.2', None),
           ('shr', None),
           ('ldc.i4.s', 12),
           ('and', None),
           ('or', None),
           ('conv.r4', None),
           ('stfld', 'UnityEngine.Vector2::x'),
           ('ldarg.1', None),
           ('ldarg.0', None),
           ('ldfld', '.VoxelMeshInfo::typeVariante'),
           ('ldc.i4.2', None),
           ('shr', None),
           ('ldc.i4.3', None),
           ('and', None),
           ('ldarg.0', None),
           ('ldfld', '.VoxelMeshInfo::typeVariante'),
           ('ldc.i4.4', None),
           ('shr', None),
           ('ldc.i4.s', 12),
           ('and', None),
           ('or', None),
           ('conv.r4', None),
           ('stfld', 'UnityEngine.Vector2::y'),
           ('br', 49),
           ('ret', None)]}

def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete packed UV flow')
 for index,(op,value) in enumerate(SHAPES[name]):
  if op.startswith('br'):value=rows[value]['offset']
  instruction(rows[index],op,value)
 return {'get_type':{'formula':'(typeVariante >> 4) & 15'},'get_variante':{'formula':'typeVariante & 15'},'GetUv':{'mode_zero':{'x':'typeVariante & 15','y':'typeVariante >> 4'},'mode_nonzero':{'x':'(typeVariante & 3) | ((typeVariante >> 2) & 12)','y':'((typeVariante >> 2) & 3) | ((typeVariante >> 4) & 12)'},'coordinate_space':'integer packed coordinates before shader/material transform','mode_semantic_name':None,'actual_runtime_mode':None,'enum_to_packed_type_mapping':None,'texture_pixel_layout':None}}[name]

def verify_storage(rows):
 if rows!=[{'owner':OWNER,'field':'typeVariante','signature':'0605'}]:raise ValueError('Packed UV storage is not the expected Byte field')
 return {'field':OWNER+'::typeVariante','cli_type':'Byte','minimum':0,'maximum':255}

def read(installation):
 installation=Path(installation);report=read_il(installation,checks={OWNER+'::'+name:(lambda rows,name=name:verify_flow(rows,name)) for name in SHAPES},selectors={OWNER+'::'+name:sig for name,sig in SIGNATURES.items()})
 source=report.pop('source');path=Path(source['path']);before=hashlib.sha256(path.read_bytes()).hexdigest()
 if before!=source['sha256']:raise ValueError('Assembly changed between method and storage reads')
 import dnfile
 pe=dnfile.dnPE(str(path));rows=[]
 for typ in pe.net.mdtables.TypeDef.rows:
  owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
  if owner==OWNER:
   for field in typ.FieldList:
    if str(field.row.Name)=='typeVariante':rows.append({'owner':owner,'field':str(field.row.Name),'signature':field.row.Signature.value.hex()})
 storage=verify_storage(rows)
 if hashlib.sha256(path.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during storage metadata read')
 report.pop('cooldown_seconds',None);report.pop('behavior_ticks_per_second',None)
 report.update(origin='installed_packed_terrain_uv_metadata',sources=[source],storage=storage,target_game_version_verified=False,shader_programs_exported=False,texture_pixels_exported=False,notes=['Three complete signature-selected method flows and packed Byte field verified; no game code executed.','Integer UV bit layout does not prove TerrainType-to-packed-type assignment, actual mode selection, normalized material transform or rendered biome appearance.','No reference textures, models, shader programs or user saves exported.'])
 return report

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);args=p.parse_args();report=read(args.installation);args.output.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8');print('Verified3 packed UV methods and Byte storage; runtime unobserved.')
if __name__=='__main__':main()

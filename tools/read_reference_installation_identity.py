"""Read selected local Steam identity fields without executing game code.

A loose version label, Steam build id and engine version are separate evidence.
This reader never treats an arbitrary label as confirmation of the target release.
"""
from __future__ import annotations
import argparse,hashlib,json,re
from pathlib import Path

TOKEN=re.compile(r'\s*("(?:[^"\\]|\\.)*"|[{}])')
SELECTED=('appid','name','installdir','buildid','LastUpdated')

def parse_keyvalues(text: str) -> dict:
    if not isinstance(text,str) or len(text)>1048576:raise ValueError('Invalid manifest size')
    tokens=[];offset=0
    while offset<len(text):
        match=TOKEN.match(text,offset)
        if match is None:
            if text[offset:].strip():raise ValueError('Unsupported manifest token')
            break
        tokens.append(match.group(1));offset=match.end()
    cursor=0
    def object_value(nested=False,depth=0):
        nonlocal cursor
        if depth>16:raise ValueError('Manifest nesting is too deep')
        result={};seen=set()
        while cursor<len(tokens):
            if tokens[cursor]=='}':
                if not nested:raise ValueError('Unexpected closing brace')
                cursor+=1;return result
            key_token=tokens[cursor];cursor+=1
            if not key_token.startswith('"'):raise ValueError('Expected quoted manifest key')
            key=json.loads(key_token)
            if key.casefold() in seen:raise ValueError('Duplicate manifest key')
            seen.add(key.casefold())
            if cursor>=len(tokens):raise ValueError('Missing manifest value')
            value=tokens[cursor];cursor+=1
            if value=='{':result[key]=object_value(True,depth+1)
            elif value.startswith('"'):result[key]=json.loads(value)
            else:raise ValueError('Expected quoted value or object')
        if nested:raise ValueError('Unterminated manifest object')
        return result
    result=object_value()
    if cursor!=len(tokens):raise ValueError('Trailing manifest tokens')
    return result

def selected_fields(text: str) -> dict:
    root=parse_keyvalues(text)
    if set(root)!={'AppState'} or not isinstance(root['AppState'],dict):raise ValueError('Expected AppState root')
    state=root['AppState']
    for key in ('appid','name','installdir','buildid'):
        if not isinstance(state.get(key),str):raise ValueError('Missing identity field: '+key)
    if state['appid']!='227860' or state['name']!='Castle Story' or state['installdir']!='Castle Story':raise ValueError('Manifest is not the named Castle Story installation')
    for key in ('appid','buildid','LastUpdated'):
        if key in state and (not isinstance(state[key],str) or re.fullmatch(r'[0-9]{1,20}',state[key]) is None):raise ValueError('Invalid numeric identity field')
    return {key:state[key] for key in SELECTED if key in state}

def read_identity(installation: Path, manifest: Path) -> dict:
    installation=Path(installation).resolve();manifest=Path(manifest).resolve()
    version=installation/'version'
    if version.is_symlink() or not version.is_file() or not manifest.is_file():raise ValueError('Expected ordinary version and manifest files')
    version_bytes=version.read_bytes();manifest_bytes=manifest.read_bytes()
    if not 0<len(version_bytes)<=128:raise ValueError('Invalid loose version label size')
    label=version_bytes.decode('utf-8-sig').strip()
    if re.fullmatch(r'v?[0-9]+(?:\.[0-9]+){1,3}[A-Za-z]?',label) is None:raise ValueError('Unsupported loose version label')
    fields=selected_fields(manifest_bytes.decode('utf-8-sig'))
    digest=lambda b:hashlib.sha256(b).hexdigest()
    return {'installation':str(installation),'target_release':'1.1.10a','target_release_directly_confirmed':False,
            'loose_version_label':{'path':str(version),'bytes':len(version_bytes),'sha256':digest(version_bytes),'value':label,'meaning':'Uninterpreted loose file label; not accepted as game or Unity version'},
            'steam_manifest':{'path':str(manifest),'bytes':len(manifest_bytes),'sha256':digest(manifest_bytes),'selected_fields':fields,'last_updated_meaning':'Local Steam metadata, not proof of release/build date'},
            'scope':'Read-only local identity metadata. No game code, assembly, saves, account owner fields or telemetry are exported.'}

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--installation',required=True,type=Path);parser.add_argument('--manifest',required=True,type=Path);parser.add_argument('--output',required=True,type=Path);args=parser.parse_args()
    report=read_identity(args.installation,args.manifest)
    if args.output.exists():raise ValueError('Identity report already exists; original evidence preserved')
    args.output.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'output':str(args.output),'steam_build_id':report['steam_manifest']['selected_fields']['buildid'],'loose_label':report['loose_version_label']['value'],'target_release_directly_confirmed':False}))
if __name__=='__main__':main()

"""Extract literal mode configuration and preset facts; never execute Lua."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
import re


def json_with_trailing_commas(text: str) -> dict:
    chars=[];quoted=False;escaped=False
    for i,char in enumerate(text):
        if quoted:
            chars.append(char)
            if escaped:escaped=False
            elif char=="\\":escaped=True
            elif char=='"':quoted=False
            continue
        if char=='"':quoted=True
        if char==',':
            j=i+1
            while j<len(text) and text[j].isspace():j+=1
            if j<len(text) and text[j] in '}]':continue
        chars.append(char)
    def unique(pairs):
        result={}
        for key,value in pairs:
            if key in result:raise ValueError("Duplicate preset key")
            result[key]=value
        return result
    def reject_constant(value):raise ValueError("Non-finite JSON constant: "+value)
    result=json.loads(''.join(chars),object_pairs_hook=unique,parse_constant=reject_constant)
    if not isinstance(result,dict):raise ValueError("Preset must be an object")
    return result


def literal_settings(text: str) -> dict:
    clean='\n'.join(line.split('--',1)[0] for line in text.splitlines())
    matches=re.findall(r"\bsv_Settings\s*=\s*\{([^{}]*)\}",clean,re.S)
    if len(matches)!=1:raise ValueError("Expected one literal settings table")
    result={}
    for line in matches[0].splitlines():
        line=line.strip()
        if not line:continue
        match=re.fullmatch(r"(\w+)\s*=\s*(true|false|nil|[-+]?\d+(?:\.\d+)?)\s*,?",line)
        if match is None:raise ValueError("Dynamic or unsupported Lua setting")
        key,value=match.groups()
        if key in result:raise ValueError("Duplicate Lua setting")
        result[key]={'true':True,'false':False,'nil':None}.get(value,value)
        if value not in ('true','false','nil'):result[key]=float(value) if '.' in value else int(value)
    if not result:raise ValueError("Empty settings table")
    return result


def preset_settings(text: str,mode: str) -> tuple[dict,dict]:
    data=json_with_trailing_commas(text)
    if data.get('__PRESET_GAMEMODE')!=mode or type(data.get('__ASSETVERSION')) is not int or data['__ASSETVERSION']!=1:
        raise ValueError("Unknown preset mode or schema")
    values={key:value for key,value in data.items() if not key.startswith('__')}
    for value in values.values():
        if type(value) not in (int,float,bool,type(None)) or isinstance(value,float) and not math.isfinite(value):
            raise ValueError("Unsupported or non-finite preset setting")
    metadata={key:data.get(key) for key in ('__CODENAME','__DISPLAYNAME','__PRESET_ORDER','__PRESET_ISDEFAULT','__PLAYABLECONTEXT')}
    return values,metadata


def character_costs(text: str) -> list[dict]:
    matches=re.findall(r"\bCharacters\s*=\s*\{(.*?)\n\}",text,re.S)
    if len(matches)!=1:raise ValueError("Expected literal character costs")
    rows=[]
    for name,body in re.findall(r"(\w+)\s*=\s*\{([^{}]*)\}",matches[0]):
        costs=re.findall(r"\bCost\s*=\s*(\d+(?:\.\d+)?)",body)
        refs=re.findall(r"\bRef\s*=\s*(fy_\w+)",body)
        if len(costs)!=1 or len(refs)!=1:raise ValueError("Unknown character cost")
        cost=float(costs[0])
        if cost<=0:raise ValueError("Nonpositive character cost")
        rows.append({"character":name,"factory":refs[0],"raid_budget_cost":cost})
    if not rows or len(rows)!=len(re.findall(r"\bRef\s*=",matches[0])):raise ValueError("Incomplete character table")
    return rows


def read_reference(installation: Path) -> dict:
    result={"schema_version":1,"origin":"installed_literal_mode_configuration","runtime_observed":False,"modes":[]}
    for mode in ('invasion','conquest'):
        folder=installation/'Info'/'Lua'/'Gamemodes'/mode
        config=folder/'config.lua'
        text=config.read_text(encoding='utf-8-sig')
        defaults=literal_settings(text)
        presets=[]
        for path in sorted((folder/'Presets').glob('*.json')):
            values,metadata=preset_settings(path.read_text(encoding='utf-8-sig'),mode)
            presets.append({"source":{"path":str(path),"sha256":hashlib.sha256(path.read_bytes()).hexdigest()},"metadata":metadata,
                            "overrides":values,"configuration_if_selected":{**defaults,**values}})
        if not presets:raise ValueError("No installed mode presets")
        result['modes'].append({"mode":mode,"base_source":{"path":str(config),"sha256":hashlib.sha256(config.read_bytes()).hexdigest()},
                                "base_configuration":defaults,"character_costs":character_costs(text),"presets":presets})
    result['notes']=["Presets override base configuration when selected; selected runtime preset was not observed.",
                     "Only literal facts were read. Runtime overrides, raid selection and character statistics are not inferred.",
                     "Character raid budget cost is not damage, health or crafting price."]
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--installation',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    result=read_reference(args.installation)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({m['mode']:len(m['presets']) for m in result['modes']}))

if __name__=='__main__':main()

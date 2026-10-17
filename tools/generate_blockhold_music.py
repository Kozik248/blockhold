"""Render original Blockhold scores offline; no third-party samples or copied melodies.
Requires NumPy for authoring only. Godot ships the rendered PCM, never this generator.
"""
from __future__ import annotations
import argparse,hashlib,json,math,wave
from pathlib import Path
import numpy as np
RATE=22050
BEAT=.75
CHORDS=((50,53,57),(46,50,53),(53,57,60),(48,52,55),(50,53,57),(43,46,50),(46,50,53),(45,49,52))
MELODY=(74,69,65,67,70,65,62,65,72,69,65,69,67,64,60,64,74,77,76,69,70,67,62,65,70,74,72,65,73,69,64,61)

def add_note(signal,start,midi,duration,gain,pan=0.,kind='pluck'):
    count=max(1,round(duration*RATE));t=np.arange(count,dtype=np.float64)/RATE
    frequency=440.*2.**((midi-69)/12.)
    attack=np.minimum(t/.015,1.)
    release=np.minimum(np.maximum(duration-t,0.)/.09,1.)
    if kind=='pad':
        envelope=np.sin(np.pi*np.minimum(t/duration,1.))**2
        tone=np.sin(2*np.pi*frequency*t)+.18*np.sin(2*np.pi*frequency*2*t)
    else:
        envelope=attack*release*np.exp(-t*3.2/max(duration,.1))
        tone=sum((1./h**1.65)*np.sin(2*np.pi*frequency*h*t)*np.exp(-t*h*.65) for h in range(1,6))
    data=tone*envelope*gain
    weights=np.array([math.sqrt((1-pan)/2),math.sqrt((1+pan)/2)])
    indices=(round(start*RATE)+np.arange(count))%len(signal)
    np.add.at(signal,indices,data[:,None]*weights)

def render(name):
    looping=name in ('menu','settlement','invasion');seconds=24. if looping else 6.
    signal=np.zeros((round(seconds*RATE),2),dtype=np.float64)
    chords=CHORDS if looping else (((50,54,57),(53,57,60)) if name=='victory' else ((50,53,57),(43,46,50)))
    notes=0
    for bar,chord in enumerate(chords):
        start=bar*4*BEAT
        for index,note in enumerate(chord):
            add_note(signal,start,note,3.,.12,(-.25,0.,.25)[index],'pad');notes+=1
        add_note(signal,start,chord[0]-12,2.5,.16,0.);notes+=1
        pattern=(0,1,2,1,0,2,1,2)
        for eighth,slot in enumerate(pattern):
            add_note(signal,start+eighth*BEAT/2,chord[slot]+12,.7,.07 if name!='invasion' else .1,(-.4,.4)[eighth%2]);notes+=1
        if looping and name!='settlement':
            for beat in range(4):
                add_note(signal,start+beat*BEAT,MELODY[bar*4+beat],.65,.075 if name=='menu' else .055,.18);notes+=1
        if name=='invasion':
            for beat in range(4):
                add_note(signal,start+beat*BEAT,26,.18,.28 if beat%2==0 else .16,-.12);notes+=1
    signal-=signal.mean(axis=0)
    signal*=.48/max(float(np.abs(signal).max()),1e-9)
    if not looping:
        fade=np.minimum(np.arange(len(signal))/int(RATE*.03),1.)*np.minimum(np.arange(len(signal))[::-1]/int(RATE*.8),1.)
        signal*=fade[:,None]
    pcm=np.rint(signal*32767).astype('<i2')
    return pcm,{'duration_seconds':seconds,'sample_rate':RATE,'channels':2,'sample_width':2,'loop':looping,'frames':len(pcm),'note_events':notes,'peak':float(np.abs(pcm.astype(np.float64)).max()/32768.),'dc':pcm.mean(axis=0).tolist(),'rms':float(np.sqrt(np.mean((pcm.astype(np.float64)/32768.)**2))),'seam_delta':np.abs(pcm[0].astype(np.int32)-pcm[-1].astype(np.int32)).tolist()}

def generate(output):
    output.mkdir(parents=True,exist_ok=True)
    records=[]
    for name in ('menu','settlement','invasion','victory','defeat'):
        pcm,record=render(name);path=output/(name+'.wav')
        with wave.open(str(path),'wb') as file:
            file.setnchannels(2);file.setsampwidth(2);file.setframerate(RATE);file.writeframes(pcm.tobytes())
        record.update(name=name,file=path.name,bytes=path.stat().st_size,sha256=hashlib.sha256(path.read_bytes()).hexdigest());records.append(record)
    manifest={'version':1,'origin':'original_blockhold_offline_score','generator_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'reference_audio_used':False,'third_party_samples_used':False,'tracks':records}
    (output/'music_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8')
    return manifest

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args();result=generate(args.output)
    print('Rendered',len(result['tracks']),'original stereo PCM tracks;',sum(t['bytes'] for t in result['tracks']),'bytes.')
if __name__=='__main__':main()

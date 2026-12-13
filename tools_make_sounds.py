import math, random, struct, wave, os
random.seed(666)
SR=22050
OUT=os.path.join(os.path.dirname(__file__),"assets")
def save(name, samples):
    samples=[max(-1,min(1,s)) for s in samples]
    with wave.open(os.path.join(OUT,name),"wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h",int(s*32767)) for s in samples))
    print(name, round(len(samples)/SR,2),"s")
def env(n,a=0.01,d=None):
    d=d or n
    return [min(1,i/(a*SR))*math.exp(-i/(d)) for i in range(n)]

# shotgun: noise burst + low thump
n=int(0.45*SR); s=[]; lp=0
for i in range(n):
    t=i/SR; noise=random.uniform(-1,1)
    lp=lp*0.55+noise*0.45
    s.append((lp*1.4+math.sin(2*math.pi*55*t)*0.9)*math.exp(-t*14))
save("shotgun.wav",s)
# reload clicks
n=int(0.5*SR); s=[0]*n
for start in (0,0.18,0.34):
    for i in range(int(0.05*SR)):
        s[int(start*SR)+i]+=random.uniform(-1,1)*math.exp(-i/(0.008*SR))*0.7
save("reload.wav",s)
# emf beep
n=int(0.09*SR); save("emf.wav",[math.sin(2*math.pi*1560*i/SR)*0.35*min(1,i/200)*min(1,(n-i)/400) for i in range(n)])
# ghost shriek / hit
n=int(0.7*SR); s=[]
for i in range(n):
    t=i/SR; f=900+700*math.sin(2*math.pi*7*t)-500*t
    s.append((math.sin(2*math.pi*f*t)+0.4*math.sin(2*math.pi*f*2.7*t))*0.35*math.sin(math.pi*t/0.7))
save("ghost.wav",s)
# exorcism choir pad
n=int(2.4*SR); s=[]
for i in range(n):
    t=i/SR; v=0
    for f in (110,164.8,220,261.6,329.6):
        v+=math.sin(2*math.pi*f*t+math.sin(2*math.pi*0.7*t)*0.6)
    s.append(v*0.11*math.sin(math.pi*t/2.4)**0.5)
save("exorcism.wav",s)
# engine loop 2s
n=int(2*SR); s=[]
for i in range(n):
    t=i/SR; ph=(t*38)%1
    s.append((math.sin(2*math.pi*76*t)*0.5+math.sin(2*math.pi*114*t)*0.3+(ph*2-1)*0.18)*0.5)
# crossfade ends for loop
for i in range(2000):
    a=i/2000; s[i]=s[i]*a+s[-2000+i]*(1-a)
save("engine.wav",s)
# wind/ambient loop 6s filtered noise swells
n=int(6*SR); s=[]; lp=0
for i in range(n):
    t=i/SR; lp=lp*0.985+random.uniform(-1,1)*0.015
    s.append(lp*6*(0.55+0.45*math.sin(2*math.pi*t/6)))
save("wind.wav",s)
# rock riff loop: E minor power chords, 8s, distorted saw + drums-ish
chords=[82.4,82.4,98.0,73.4,82.4,82.4,110.0,98.0]  # E E G D ...
n=int(8*SR); s=[0.0]*n
for bar,f in enumerate(chords):
    for step in range(8):
        start=int((bar+step/8)*SR)
        dur=int(0.11*SR)
        for i in range(dur):
            t=i/SR; v=0
            for mult in (1,1.5,2):
                ph=(f*mult*t)%1; v+=(ph*2-1)
            v=math.tanh(v*1.6)*0.30*math.exp(-t*9)
            if start+i<n: s[start+i]+=v
    # kick on beats
    for beat in range(4):
        start=int((bar+beat*0.25)*SR)
        for i in range(int(0.14*SR)):
            t=i/SR
            if start+i<n: s[start+i]+=math.sin(2*math.pi*(90-160*t)*t)*0.55*math.exp(-t*16)
    # snare 2+4
    for beat in (0.25,0.75):
        start=int((bar+beat)*SR)
        for i in range(int(0.12*SR)):
            t=i/SR
            if start+i<n: s[start+i]+=random.uniform(-1,1)*0.28*math.exp(-t*22)
save("rock.wav",s)
# thunder
n=int(2.2*SR); s=[]; lp=0
for i in range(n):
    t=i/SR; lp=lp*0.92+random.uniform(-1,1)*0.08
    s.append(lp*3.2*math.exp(-t*1.8)*(1 if t>0.05 else t/0.05))
save("thunder.wav",s)
# hurt thud
n=int(0.25*SR); save("hurt.wav",[math.sin(2*math.pi*70*i/SR)*0.8*math.exp(-i/SR*12) for i in range(n)])
# holy water splash
n=int(0.5*SR); s=[]; lp=0
for i in range(n):
    t=i/SR; lp=lp*0.6+random.uniform(-1,1)*0.4
    s.append(lp*0.8*math.sin(math.pi*t/0.5))
save("splash.wav",s)
print("fertig")

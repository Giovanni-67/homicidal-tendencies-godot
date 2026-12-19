"""Build original non-musical room textures/cues with the existing FFmpeg.
No samples, speech models, third-party Python modules or runtime synthesis.
"""
import argparse, array, hashlib, json, math, random, subprocess, tempfile, wave
from pathlib import Path
RATE = 24000
TAU = math.tau

def render(kind, duration):
    rng = random.Random(800 + len(kind))
    samples = array.array("h")
    smooth = 0.0
    for i in range(int(duration * RATE)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        smooth = smooth * .985 + noise * .015
        if kind in ("metro_air", "apartment_air", "lab_motor"):
            strength = {"metro_air":.32, "apartment_air":.20, "lab_motor":.25}[kind]
            # Integer cycle frequencies and a short edge taper make a quiet loop.
            value = smooth * strength + .012 * math.sin(TAU * 60 * t)
            if kind == "lab_motor": value += .012 * math.sin(TAU * 120 * t)
        elif kind == "street":
            # A passing engine behind the closed apartment windows.
            envelope = math.sin(math.pi*t/duration)**3
            value = envelope * (smooth*.32 + .036*math.sin(TAU*(107*t-1.8*t*t)))
        elif kind == "telephone":
            phase = t % 1.5
            env = min(1, phase/.015) * max(0, min(1, (.65-phase)/.03))
            value = env * .12 * (math.sin(TAU*440*t)+math.sin(TAU*480*t))
        elif kind == "typing":
            phase = t % .137
            value = noise * .20 * math.exp(-phase*180) + .03*math.sin(TAU*1100*t)*math.exp(-phase*160)
        elif kind == "tension":
            # Original slow, non-thematic texture; no borrowed melody or composition.
            env = math.sin(math.pi*t/duration)**2
            value = env * (.035*math.sin(TAU*55*t)+.022*math.sin(TAU*82.5*t)+smooth*.12)
        else: raise ValueError(kind)
        edge = min(1, t/.025, (duration-t)/.025)
        samples.append(round(max(-1,min(1,value*edge))*32767))
    return samples

def main():
    parser=argparse.ArgumentParser();parser.add_argument("--ffmpeg",default="ffmpeg");parser.add_argument("--only");args=parser.parse_args()
    target=Path(__file__).resolve().parents[1]/"assets/audio"
    records=json.loads((target/"sources.json").read_text())
    records=[r for r in records if r.get("creator")!="Homicidal Tendencies project" or (args.only and r["file"]!=args.only+".ogg")]
    with tempfile.TemporaryDirectory(prefix="ht-audio-") as temp:
        for name,duration in [("metro_air",8),("apartment_air",8),("street",7),("lab_motor",8),("telephone",3),("typing",1.8),("tension",18)]:
            if args.only and name!=args.only:continue
            wav=Path(temp)/(name+".wav");out=target/(name+".ogg")
            with wave.open(str(wav),"wb") as stream:
                stream.setnchannels(1);stream.setsampwidth(2);stream.setframerate(RATE);stream.writeframes(render(name,duration).tobytes())
            subprocess.run([args.ffmpeg,"-v","error","-y","-i",str(wav),"-c:a","libvorbis","-q:a","2",str(out)],check=True)
            records.append(dict(file=out.name,creator="Homicidal Tendencies project",license="CC0-1.0",source="tools/build_immersion_audio.py",sha256=hashlib.sha256(out.read_bytes()).hexdigest()))
    (target/"sources.json").write_text(json.dumps(records,indent=2)+"\n")
if __name__=="__main__":main()

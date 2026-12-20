"""Use actual Godot physics ticks and sprite indices from check.gd."""
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageSequence
import json
from pathlib import Path

sheet=Image.open('body.png')
def sprite(i):
    x,y=i%8*272,i//8*248
    return ImageOps.mirror(sheet.crop((x,y,x+272,y+248)))
rows=[r for r in json.loads(Path('timing.json').read_text()) if r[0]==90]
assert len(set(r[2] for r in rows if r[-1]))==4
def shot(i):return Image.open(f'capture/{i:03}.png').convert('RGB')
def solo(i):
    frame=Image.new('RGB',(416,264),'#132138')
    d=ImageDraw.Draw(frame)
    d.line((18,245,398,245),'#3c526e')
    x=124+round(rows[max(0,i)][5]-400)
    d.ellipse((x-57,241,x+61,248),'#081328')
    hero=sprite(rows[i][4] if i>=0 else 48)
    frame.paste(hero,(x-105,10),hero)
    return frame.resize((832,528),0)

def save(name,frames,rate):
    ends=[round(100*(i+1)/rate)*10 for i in range(len(frames))]
    durations=[b-a for a,b in zip([0]+ends,ends)]
    durations[0]+=280
    durations[-1]+=450
    frames[0].save(name+'.gif',save_all=True,append_images=frames[1:],loop=0,duration=durations,disposal=1)
    with Image.open(name+'.gif') as gif:
        assert sum(p.info['duration'] for p in ImageSequence.Iterator(gif))==sum(durations)
        print(name,gif.size,gif.n_frames,ends[-1])

real=[shot(i) for i in range(rows[-1][1]+1)]
assert all(im.getbbox() and im.getextrema()[0][1]>130 for im in real)
# Limit palette flicker on the arena backdrop.
palette=Image.new('RGB',(480,312*5))
for i,n in enumerate([0,10,26,44,64]):palette.paste(real[n],(0,i*312))
palette=palette.quantize(256)
save('01_Arena',[p.quantize(palette=palette,dither=0) for p in real[::2]],30)
save('02_Solo',[solo(-1)]+[solo(i) for i in range(0,len(rows),2)],30)
save('03_Slow',[solo(-1)]+[solo(i) for i in range(len(rows))],20)
board=Image.new('RGB',(2384,672),'#0a1325')
d=ImageDraw.Draw(board)
def label(x,y,s,size,color='#e3ebfe',font='malgunbd'):
    d.text((x,y),s,font=ImageFont.truetype('C:/Windows/Fonts/'+font+'.ttf',size),fill=color)
label(40,24,'PLYIN    /    BO',54,font='bahnschrift')
label(1930,38,'STAR    /    MOTION STUDY',28,'#8fb6e0','consola')
for i,(f,s) in enumerate(zip([1,3,14,25,38],['낮은 준비','짧은 올려베기','정면 내려베기','허리 사선베기','올려 띄우기'])):
    x=32+i*464
    d.rectangle((x,115,x+451,625),'#132138')
    d.line((x+18,545,x+432,545),'#455779',2)
    im=sprite(f).crop((35,0,261,248)).resize((452,496),0)
    board.paste(im,(x,75),im)
    label(x+22,565,'%02d'%i,30,'#87e1ff','consolab')
    label(x+86,560,s,27)
board.save('04_Poses.png')

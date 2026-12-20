from plan import *
import json,contextlib,io
from PIL import ImageOps
from joint_preview import S,turned,outer_sleeve
B=K.B
B.QUICK=True
base=json.loads(B.CFG_PATH.read_text(encoding='utf8'))
ops=json.loads((B.ROOT/'characters/plyin_bz_anim_v1.json').read_text(encoding='utf8'))['pixel']['STARTUP']['pass2']
blade=Image.open(S.SWORD).convert('RGBA')
hand=Image.new('RGBA',(19,19))
for y,row in enumerate(S.HAND):
    for x,c in enumerate(row):
        if c!='.':hand.putpixel((3+x,2+y),S.COLOURS[c])
off=(54,40)
def at(p):
    return round(off[0]+p[0]),round(off[1]+p[1])

def draw(k,lag=13,reach=1,lift=(0,0),release=0):
    joints,tip=pose(k)
    for side,height in zip(('far','near'),lift):
        for n in ('ankle','toe'):
            p=joints[side+'_'+n]
            joints[side+'_'+n]=(p[0],p[1]-height)
    if release:
        for n in ('hand','elbow','wrist'):
            a=joints['far_'+n]
            b=B.IDLE['far_'+n]
            joints['far_'+n]=tuple(x+(y-x)*release for x,y in zip(a,b))
    B.E=joints
    B.CFG=json.loads(json.dumps(base))
    for l in B.CFG['assembly']:
        n=l['layer']
        if n.startswith('COAT'):
            l['transform'].update(extra_deg=-lag,bend=[.52,5,60])
        if n.startswith('SHOE'):
            side='far' if n=='SHOE_R' else 'near'
            l['parts']=['far_shoe']
            l['transform']={'pivot':'I:far_ankle','to':'E:'+side+'_ankle','align':['far_ankle','far_toe'],
                            'align_to':[side+'_ankle',side+'_toe'],'mirror':side=='near'}
    B.CFG['pass2']=[o for o in ops if o['layer'] in K.LIMBS]
    for side,tag in [('far','R'),('near','L')]:
        for name,a,b,width,ramp in [('ARM_'+tag,'shoulder','elbow',[16,12],[1,3,2,5,9,15] if tag=='L' else [2,5,9,15,20]),
                                   ('HAND_'+tag,'elbow','hand',[11,7],[13,17,16,14,18])]:
            B.CFG['pass2'].append(dict(layer=name,op='sleeve',replace=True,path=['E:'+side+'_'+a,'E:'+side+'_'+b],width=width,ramp=ramp,outline=10,outline_light=15,noise=1.1,ramp_span=1.9))
    B.CFG['pass3']['ops']=[]
    B.OUT=here
    B.save=lambda *args: None
    with contextlib.redirect_stdout(io.StringIO()):r=B.build()
    layers=r['L3']
    im=Image.new('RGBA',(272,248))
    def paint(n):
        for p,c in layers[n].items(): im.putpixel(at(p),c)
    pen=ImageDraw.Draw(im)
    def sleeve(side):
        a,b,c=[joints[side+'_'+n] for n in ('shoulder','elbow','hand')]
        def band(start,end,ramp,length):
            _,u,v=S.axis(start,end)
            for i,key in enumerate(ramp):
                t=i-len(ramp)/2
                p=(start[0]-v*t,start[1]+u*t)
                pen.line([at(p),at((p[0]+u*length,p[1]+v*length))],S.COLOURS[key],2)
        band(b,c,'BTUbbbbUUTTEB',10)
        x,y=at((b[0]+(c[0]-b[0])*.21,b[1]+(c[1]-b[1])*.21))
        pen.line((x-1,y,x+1,y),S.COLOURS['K'])
        pen.line((x,y-2,x,y+2),S.COLOURS['K'])
        if side=='near':
            band(a,b,'QGHOKKKKKKOOHGDQ',math.dist(a,b)*.85)
    for n in ('ARM_R','HAND_R'):paint(n)
    sleeve('far')
    for n in r['order3']:
        if n not in ('FOREARM_L','HAND_L','ARM_L','SHOULDER','FINAL_POLISH','ARM_R','HAND_R'):paint(n)
    paint('ARM_L')
    paint('HAND_L')
    sleeve('near')
    shoulder=joints['near_shoulder']
    el=joints['near_elbow']
    cloth,_=outer_sleeve(r['parts'])
    pivot=(135,71)
    for p,c in turned({(x,y):v for (x,y),v in cloth.items() if 63<=y<=88},pivot,shoulder,B.ang(shoulder,el)-94).items():
        im.putpixel(at(p),c)
    paint('SHOULDER')
    if not release:pen.line([at(joints['far_hand']),at(joints['near_hand'])],fill='#9adfff',width=4)
    x,y=at(joints['near_hand' if release else 'far_hand'])
    angle=math.radians(k[-1])
    u,v=-math.cos(angle)/S.SCALE,-math.sin(angle)/S.SCALE
    mat=(v,-u,64.5-v*x+u*y,-u/reach,-v/reach,105.5+(u*x+v*y)/reach)
    im.alpha_composite(blade.transform(im.size,Image.Transform.AFFINE,mat,Image.Resampling.BICUBIC))
    for side in ['far','near']:
        x,y=at(joints[side+'_hand'])
        im.alpha_composite(hand.rotate(-33-k[-1]),(x-9,y-9))
    return im

def grid(frames,n):
    im=Image.new('RGB',(272*n,248*((len(frames)+n-1)//n)),'#172239')
    for i,f in enumerate(frames):
        im.paste(f,(272*(i%n),248*(i//n)),f)
    return im
if __name__=='__main__':
    frames=[draw(k) for k in keys]
    grid(frames,5).save('study.png')

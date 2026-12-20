"""Build a separate 30 Hz SheetClip candidate. Run in this directory."""
from art import *
from configparser import ConfigParser
from functools import lru_cache
cfg=ConfigParser()
cfg.read('../../actors/player/player_tuning.cfg',encoding='utf8')
idle=Image.new('RGBA',(272,248))
idle.paste(Image.open(S.OUT).crop((0,0,168,168)),(82,70))
def mix(i,j,q):
    return tuple(a+q*(b-a) for a,b in zip(keys[i],keys[j]))

@lru_cache(None)
def cell(p,lag,reach=1,lift=(0,0),release=0):
    im=draw(p,lag,reach,lift,release)
    # Bolt the lowest sole to the same baseline as the idle.
    foot=im.crop((99,207,225,248)).getbbox()
    dy=idle.getbbox()[3]-207-foot[3]
    assert abs(dy)<=6,dy
    grounded=Image.new('RGBA',im.size)
    grounded.paste(im,(0,dy))
    assert grounded.getbbox()[0]>0 and grounded.getbbox()[1]>0
    return grounded

def trace(im,k,past,reach,kind):
    # Small, tapered blade edge. Keep the two hands clear.
    s=3
    ink=Image.new('RGBA',(im.width*s,im.height*s))
    d=ImageDraw.Draw(ink)
    def point(q,r):
        x,y,angle=(k[i]+q*(past[i]-k[i]) for i in (-3,-2,-1))
        a=math.radians(angle)
        return (s*(x+off[0]-r*math.cos(a)),s*(y+off[1]-r*math.sin(a)))
    R=88*reach
    if kind==2:
        for i in (-1,1):
            x,y=point(0,R)
            d.polygon([(x,y+i*2*s),(x+46*s,y+i*6*s),(x+22*s,y+i*2*s)],(89,209,255,164))
    else:
        for i in range(40):
            q=i/40
            r=R-14*q*q
            d.polygon([point(q,17+q*(r-17)),point(q,r),point(q+.025,r),point(q+.025,17+q*(r-17))],(46,158,248,int(112*(1-q))))
            d.line([point(q,r),point(q+.025,r)],(139,225,255,int(235*(1-q))),4)
        for r in (.68,.87):
            d.line([point(i/80,r*R) for i in range(32)],(162,235,255,130),2)
    return Image.alpha_composite(ink.resize(im.size,Image.Resampling.LANCZOS),im)

def export():
    c=cell
    ready=c((113,109,3,15,101,132,106,114,-37),2,1,(3,0),.78)
    guard=c(keys[0],3,.97,(4,0))
    a=c(keys[1],12,.92)
    b=c(keys[3],23,.90)
    h=c(keys[5],23,.92)
    rise=c(keys[7],26,.97)
    back=c(keys[9],5,.9)
    rest=c((112,108,3,13,98,132,98,108,-24),3,.95,(4,0),.38)
    # Phase breaks also serve as exit points if no following input was buffered.
    clips=[
     ([ready,guard,c(mix(0,1,.46),4,.84,(2,0))],
      trace(a,keys[1],mix(0,1,.22),.92,1),
      [c(mix(1,2,.23),17,.84),c(keys[2],12,.9),c(mix(2,9,.56),9,.92,(4,0)),back,rest,ready,idle]),
     ([c(mix(1,2,.44),17,.83),c(keys[2],13,.85),c(mix(2,3,.42),10,.89,(4,0))],
      trace(b,keys[3],keys[2],.90,2),
      [c(mix(3,2,.12),30,.92),c(mix(3,2,.43),25,.91,(4,0)),c(keys[2],18,.86),back,rest,ready,idle]),
     ([c(mix(3,4,.45),28,.91,(0,4)),c(keys[4],17,.95),c(mix(4,5,.32),9,.95)],
      trace(h,keys[5],mix(4,5,.30),.92,3),
      [c(mix(5,6,.32),27,.94),c(keys[6],18,.92),c(mix(6,0,.38),12,.91,(4,0)),guard,rest,ready,idle,idle]),
     ([c(mix(5,6,.45),26,.93,(5,0)),c(keys[6],20,.95),c(mix(6,7,.22),12,.92,(0,3)),c(mix(6,7,.54),10,.83,(2,0))],
      trace(rise,keys[7],mix(6,7,.37),.97,4),
      [c(mix(7,8,.75),29,.96),c(keys[8],22),c(mix(8,9,.18),17),c(mix(8,9,.37),11,.98,(4,0)),
       c(mix(8,9,.64),8,.94,(6,0)),back,rest,ready,idle,idle])]
    frames=[]
    segments=[]
    for n,(wind,strike,end) in enumerate(clips,1):
        section='Combat/BO'+(str(n) if n>1 else '')
        assert len(wind)==math.ceil(cfg.getint(section,'startup')/2)
        assert len(end)==math.ceil(cfg.getint(section,'recovery')/2)
        for name,items in [('ready',wind),('hit',[strike]),('exit',end)]:
            segments.append(dict(id=name+str(n),start=len(frames),end=len(frames)+len(items)))
            frames.extend(items)
    cols=8
    rows=math.ceil(len(frames)/cols)
    sheet=Image.new('RGBA',(272*cols,248*rows))
    for i,f in enumerate(frames):sheet.paste(f,(272*(i%cols),248*(i//cols)))
    sheet.save('body.png')
    data=dict(schema=1,kind='body',effect_id='plyin.bo.riposte',revision='01',effect=dict(fps=30,frames=len(frames),
              grid=[cols,rows],cell=[272,248],pivot=[167,236],faces='left',segments=segments,
              layers=[dict(id='body',pages=['body.png'])]))
    Path('release.json').write_text(json.dumps(data,indent=2)+'\n',encoding='utf8')
    grid(frames,cols).resize((1360,155*rows),0).save('review.png')
    print('OK',len(frames))
if __name__=='__main__':export()

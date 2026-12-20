from pathlib import Path
import math,sys
from PIL import Image,ImageDraw
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[2]/'STAR_VS_Anim_Lab/STAR_Animation_Lab/scripts'))
import keypose as K

# pelvis x,y, lean, half shoulder width, lead ankle, back ankle, front grip x,y, sword elevation
keys=[
 (115,112,6,14,92,134,90,113,-41),
 (107,116,12,8,80,146,67,98,31),
 (106,112,6,9,89,145,69,69,72),
 (102,117,12,8,76,147,59,92,-17),
 (106,116,7,13,84,132,79,85,32),
 (102,121,14,10,87,138,61,105,-41),
 (105,125,12,11,80,134,83,119,-51),
 (102,110,7,8,76,144,58,68,62),
 (103,111,3,7,80,147,73,64,84),
 (110,111,3,13,87,137,88,96,0)]
def ik(a,b,r,bend=1):
    dx,dy=b[0]-a[0],b[1]-a[1]
    d=math.hypot(dx,dy)
    h=math.sqrt(max(0,r*r-d*d/4))*bend/d
    return a[0]+dx/2-dy*h,a[1]+dy/2+dx*h

def pose(params):
    x,y,tilt,w,lead,back,gx,gy,theta=params
    t=math.radians(tilt)
    j={k:(x-d*math.sin(t),y-d*math.cos(t)) for k,d in zip(('pelvis','waist','chest','neck'),(0,12,34,47))}
    nx,ny=j['neck']
    j.update(head=(nx,ny-15),head_top=(nx,ny-26))
    u,v=-math.cos(math.radians(theta)),-math.sin(math.radians(theta))
    for side,s in [('far',-1),('near',1)]:
        a=(nx+w*s+1,ny+8+s*2)
        b=(gx,gy) if s<0 else (gx-12*u,gy-12*v)
        h=(x+s*7,y)
        f=(lead,177) if s<0 else (back,176)
        elbow=ik(a,b,26,(-.65 if s<0 else -.96)*min(1,(gx-31)/22))
        elbow=tuple(.86*e+.14*q for e,q in zip(elbow,a))
        wrist=tuple(elbow[i]*.3+b[i]*.7 for i in range(2))
        foot=(f[0]-17,189) if s<0 else (f[0]+5,191)
        for k,p in zip(('shoulder','elbow','wrist','hand','hip','knee','ankle','toe'),
                       (a,elbow,wrist,b,h,ik(h,f,38,1 if s<0 else .52),f,foot)):
            j[side+'_'+k]=p
    return j,(gx+90*u,gy+90*v)

if __name__=='__main__':
    board=Image.new('RGB',(5*256,2*240),'#152238')
    for i,k in enumerate(keys):
        j,tip=pose(k)
        print(i,K.long_bones(j))
        d=ImageDraw.Draw(board)
        def p(a):return a[0]+256*(i%5)+50,a[1]+240*(i//5)+31
        for a,b in K.BONES:
            d.line([p(j[a]),p(j[b])],fill='#92a8ce' if a.startswith('far') else '#ffebc6',width=5)
        x,y=p(j['head'])
        d.ellipse((x-12,y-15,x+12,y+15),outline='#eeeef7',width=3)
        d.line([p(j['near_hand']),p(tip)],fill='#63ebff',width=3)
    board.save('plan.png')

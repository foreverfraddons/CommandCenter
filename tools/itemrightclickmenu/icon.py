import cairocffi as c, math, numpy as np
from PIL import Image
N=128; s=c.ImageSurface(c.FORMAT_ARGB32,N,N); x=c.Context(s)
def rr(a,b,w,h,r):
    x.new_sub_path(); x.arc(a+w-r,b+r,r,-math.pi/2,0); x.arc(a+w-r,b+h-r,r,0,math.pi/2); x.arc(a+r,b+h-r,r,math.pi/2,math.pi); x.arc(a+r,b+r,r,math.pi,1.5*math.pi); x.close_path()
def f(h,a=1): x.set_source_rgba(*[int(h[i:i+2],16)/255 for i in(0,2,4)],a)
rr(3,3,122,122,22); f('241a3a'); x.fill_preserve(); f('4fd1c5'); x.set_line_width(4); x.stroke()
rr(26,20,66,82,9); f('e0b04a'); x.fill()
rr(32,26,54,70,5); f('2a1f14'); x.fill()
for i,(y,w) in enumerate(((36,34),(53,26),(70,30))):
    if i==1: rr(35,y-7,48,15,3); f('4fd1c5'); x.fill()
    col='241a3a' if i==1 else 'f3dfae'
    f(col); x.arc(41,y,3,0,7); x.fill(); rr(48,y-2.5,w,5,2.5); x.fill()
pts=[(66,60),(66,105),(77,95),(85,112),(94,108),(86,91),(101,90)]
x.move_to(*pts[0]); [x.line_to(*p) for p in pts[1:]]; x.close_path(); x.set_line_join(c.LINE_JOIN_ROUND)
f('241a3a'); x.set_line_width(7); x.stroke_preserve(); f('ffffff'); x.fill()
a=np.frombuffer(bytes(s.get_data()),np.uint8).reshape(N,N,4).astype(float); al=a[...,3:]; rgb=np.where(al>0,a[...,:3]*255/np.maximum(al,1),0)[...,::-1]
im=Image.fromarray(np.concatenate([rgb.clip(0,255),al],2).round().astype('uint8'),'RGBA'); im.save('icon.tga')
p=Image.new('RGBA',(300,128),(70,70,70,255)); p.alpha_composite(im); p.alpha_composite(im.resize((20,20),Image.LANCZOS),(150,50)); p.alpha_composite(im.resize((40,40),Image.LANCZOS),(200,44)); p.save('t/icon.png')

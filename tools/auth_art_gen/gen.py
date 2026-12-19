import math, random
# ───────── الألوان المعتمدة ─────────
DARK=dict(bg='#0B050A',w0='#32010C',w1='#460113',w2='#6D0120',w3='#8A0A2C',c0='#A20032',c1='#B3063E',c2='#E3144F',hot='#FF4D73',pink='#FF8DA8',glow='#FFE3B0',
  endc='#FF7A9C', pearl='#FFB3C4',
  g0='#FFF1BE',g1='#E9B964',g2='#B9792F',g3='#E3AE58',g4='#6E4413',
  bag0='#FF4D73',bag1='#E3144F',bag2='#8A0A2C',bagside='#6D0120',cart0='#FF8DA8',cart1='#E3144F',cart2='#A20032')
LIGHT=dict(bg='#EAF5FC',w0='#063E70',w1='#07518A',w2='#087DB8',w3='#168BCB',c0='#168BCB',c1='#36A9E1',c2='#8ED7F5',hot='#A5E3FC',pink='#8ED7F5',glow='#FFFFFF',
  endc='#A5E3FC', pearl='#DFF3FD',
  g0='#F3D58A',g1='#E8B058',g2='#D6A32A',g3='#E8B058',g4='#8A6212',
  bag0='#A5E3FC',bag1='#36A9E1',bag2='#087DB8',bagside='#07518A',cart0='#A5E3FC',cart1='#36A9E1',cart2='#087DB8')

class Svg:
    def __init__(s,p,w,h):
        s.p=p; s.w=w; s.h=h; s.defs=[]; s.body=[]; s.n=0
        s.defs.append('<filter id="b1" x="-20%" y="-50%" width="140%" height="200%"><feGaussianBlur stdDeviation="1"/></filter>'
          '<filter id="b2" x="-20%" y="-50%" width="140%" height="200%"><feGaussianBlur stdDeviation="2.2"/></filter>'
          '<filter id="b4" x="-30%" y="-60%" width="160%" height="220%"><feGaussianBlur stdDeviation="4.5"/></filter>'
          '<filter id="b9" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="9"/></filter>')
    def c(s,t): return s.p.get(t,t)
    def _stops(s,lst): return ''.join(f'<stop offset="{o}" stop-color="{s.c(t)}" stop-opacity="{a}"/>' for o,t,a in lst)
    def lin(s,x0,y0,x1,y1,lst):
        s.n+=1; i=f'g{s.n}'; s.defs.append(f'<linearGradient id="{i}" gradientUnits="userSpaceOnUse" x1="{x0}" y1="{y0}" x2="{x1}" y2="{y1}">{s._stops(lst)}</linearGradient>'); return f'url(#{i})'
    def rad(s,cx,cy,r,lst):
        s.n+=1; i=f'g{s.n}'; s.defs.append(f'<radialGradient id="{i}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r}">{s._stops(lst)}</radialGradient>'); return f'url(#{i})'
    def add(s,x): s.body.append(x)
    def path(s,d,fill,extra=''): s.add(f'<path d="{d}" fill="{fill}" {extra}/>')
    def stroke(s,d,col,w,op=1,blur=None,extra=''):
        f=f'filter="url(#{blur})"' if blur else ''
        s.add(f'<path d="{d}" fill="none" stroke="{s.c(col)}" stroke-opacity="{op}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {f} {extra}/>')
    def star(s,x,y,r,op=1,col='glow'):
        # لمعة: هالة ناعمة + نجمة رباعية رفيعة + نقطة مركزية
        g=s.rad(x,y,r*1.6,[(0,col,.95*op),(.25,col,.45*op),(1,col,0)])
        s.add(f'<circle cx="{x}" cy="{y}" r="{r*1.6}" fill="{g}"/>')
        k=r*.14
        s.add(f'<path d="M{x} {y-r*1.9} Q{x+k} {y-k} {x+r*1.9} {y} Q{x+k} {y+k} {x} {y+r*1.9} Q{x-k} {y+k} {x-r*1.9} {y} Q{x-k} {y-k} {x} {y-r*1.9} Z" fill="#FFFFFF" fill-opacity="{.95*op}"/>')
        s.add(f'<circle cx="{x}" cy="{y}" r="{r*.22}" fill="#FFFFFF" fill-opacity="{op}"/>')
    def svg(s):
        return f'<svg xmlns="http://www.w3.org/2000/svg" width="{s.w}" height="{s.h}" viewBox="0 0 {s.w} {s.h}"><defs>{"".join(s.defs)}</defs>{"".join(s.body)}</svg>'

def bez(p0,p1,p2,p3,n=90):
    pts=[]
    for i in range(n+1):
        t=i/n; u=1-t
        x=u**3*p0[0]+3*u*u*t*p1[0]+3*u*t*t*p2[0]+t**3*p3[0]
        y=u**3*p0[1]+3*u*u*t*p1[1]+3*u*t*t*p2[1]+t**3*p3[1]
        pts.append((x,y))
    return pts
def normals(pts):
    out=[]
    for i,(x,y) in enumerate(pts):
        a=pts[max(0,i-1)]; b=pts[min(len(pts)-1,i+1)]
        dx,dy=b[0]-a[0],b[1]-a[1]; L=math.hypot(dx,dy) or 1
        out.append((-dy/L,dx/L))
    return out
def poly(pts): return 'M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in pts)

def ribbon(S,P,wmax,power=.9,shadow=True,endtok='endc',endfrac=.28,flip=False,hi=True,tilt=0):
    """شريط ذهبي معدني مدبّب الطرفين؛ آخر endfrac منه يتدرّج من الذهبي إلى لون الثيم."""
    pts=bez(*P); nr=normals(pts); n=len(pts)-1
    L=[];R=[]
    for i,((x,y),(nx,ny)) in enumerate(zip(pts,nr)):
        t=i/n; w=wmax*(math.sin(math.pi*t)**power)/2
        L.append((x+nx*w,y+ny*w)); R.append((x-nx*w,y-ny*w))
    body=poly(L)+' L'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in reversed(R))+' Z'
    x0,y0=P[0]; x3,y3=P[3]
    stops=[(0,'g0',1),(.14,'g1',1),(.38,'g2',1),(.6,'g3',1),(1-endfrac,'g1',1),(1,endtok,.0)] if not flip else None
    fill=S.lin(x0,y0,x3,y3,[(0,'g0',1),(.12,'g1',1),(.34,'g2',1),(.55,'g3',1),(.72,'g1',1),(1,endtok,0.15)])
    # الطرف الأخير بلون الثيم (طبقة فوقية تتدرّج شفافةً → لون الثيم)
    endf=S.lin(x0,y0,x3,y3,[(0,endtok,0),(1-endfrac,endtok,0),(1,endtok,.95)])
    if shadow: S.add(f'<path d="{body}" transform="translate(0 7)" fill="#000" fill-opacity=".38" filter="url(#b4)"/>')
    S.add(f'<path d="{body}" fill="{fill}"/>')
    S.add(f'<path d="{body}" fill="{endf}"/>')
    S.add(f'<path d="{body}" fill="none" stroke="#5A320A" stroke-opacity=".45" stroke-width="1"/>')
    if hi:
        up=[(x+nx*(wmax*(math.sin(math.pi*i/n)**power)/2)*.45, y+ny*(wmax*(math.sin(math.pi*i/n)**power)/2)*.45) for i,((x,y),(nx,ny)) in enumerate(zip(pts,nr))]
        lo=[(x-nx*(wmax*(math.sin(math.pi*i/n)**power)/2)*.5, y-ny*(wmax*(math.sin(math.pi*i/n)**power)/2)*.5) for i,((x,y),(nx,ny)) in enumerate(zip(pts,nr))]
        S.stroke(poly(up[6:-14]),'#FFFFFF',max(1.2,wmax*.07),.8,'b1')
        S.stroke(poly(lo[10:-18]),'#FFF6D2',max(.8,wmax*.04),.45,'b1')
    return pts

def header(p,light):
    S=Svg(p,841,700)
    # قاعدة + ضوء
    S.path('M0 0 L841 0 L841 700 L0 700 Z',S.lin(0,0,0,700,[(0,'w0' if light else 'w1',1),(.38,'w1' if light else 'w2',1),(.7,'w0',1),(.8,'bg',1),(1,'bg',1)]))
    S.path('M0 0 L841 0 L841 700 L0 700 Z',S.rad(780,120,560,[(0,'hot',.7 if light else .55),(.22,'c1',.95),(.58,'w3',.55),(1,'w2',0)]))
    if light: S.path('M0 0 L841 0 L841 700 L0 700 Z',S.rad(120,60,380,[(0,'w0',.8),(1,'w0',0)]))   # عمق نيلي أعلى اليسار
    S.path('M0 0 L841 0 L841 700 L0 700 Z',S.rad(420,170,330,[(0,'hot',.30),(1,'hot',0)]))
    # طبقات الحرير
    L=[('M0 292 C150 276 290 338 470 316 C610 298 740 232 841 176 L841 292 C730 340 560 392 380 388 C220 384 90 372 0 352 Z',(0,320,841,200,[(0,'c1',.85),(.4,'c0',.6),(.75,'hot',.4),(1,'c1',.55)])),
       ('M841 70 C760 80 680 130 610 190 C560 232 520 290 460 330 C540 270 600 200 680 150 C740 112 800 100 841 104 Z',(460,330,841,80,[(0,'c1',0),(.5,'c2',.75),(1,'hot',.95)])),
       ('M0 352 C90 374 220 392 380 390 C560 394 730 342 841 294 L841 440 C720 430 560 470 380 470 C220 470 90 452 0 420 Z',(0,360,0,470,[(0,'w0',.8),(1,'w1',0)])),
       ('M0 420 C110 446 240 466 390 458 C560 450 700 392 841 352 L841 470 C700 500 540 540 380 536 C220 532 90 500 0 470 Z',(0,440,841,420,[(0,'c0',.85),(.5,'w3',.7),(1,'c1',.85)])),
       ('M841 396 C760 430 650 492 520 520 C620 548 740 524 841 470 Z',(520,520,841,400,[(0,'w3',0),(.5,'c1',.85),(1,'hot',.9)])),
       ('M0 150 C140 220 230 290 340 318 C220 300 110 270 0 236 Z',(0,150,340,318,[(0,'w3',0),(.6,'c1',.6),(1,'w3',0)])),
       ('M0 60 C120 90 210 150 300 230 C200 170 100 130 0 118 Z',(0,60,300,230,[(0,'c2',0),(.5,'c2',.45),(1,'c2',0)]))]
    for d,g in L: S.path(d,S.lin(*g))
    # لمعان لؤلؤي على قمم الحرير
    for d,col,w,op in [('M0 296 C150 280 290 342 470 320 C610 302 740 236 841 180','glow',2.4,.6),('M0 352 C90 374 220 392 380 388 C560 392 730 340 841 292','pearl',2.2,.55),
                       ('M0 420 C110 446 240 466 390 458 C560 450 700 392 841 352','glow',1.6,.4),('M520 520 C640 548 760 520 841 468','glow',2,.5),('M0 170 C120 215 230 275 340 318','pearl',1.6,.45)]:
        S.stroke(d,col,w,op,'b1')
    if light:
        S.path('M0 330 C140 350 280 395 430 372 C600 346 720 290 841 250 L841 268 C720 312 600 366 430 392 C280 414 130 372 0 350 Z',S.lin(0,350,841,260,[(0,'pearl',0),(.5,'pearl',.35),(1,'pearl',.0)]))
    # ── الأشرطة الذهبية المتعددة ──
    # (D) خيط علوي أيسر
    ribbon(S,[(-20,168),(120,200),(250,270),(360,338)],7,1.0,hi=False,endtok='endc',endfrac=.3)
    # (B) منحنى تحت الحقيبة: يبدأ من حافة اليسار ويمتد تحت الحقيبة نحو الوسط
    ribbon(S,[(-30,372),(110,408),(290,410),(470,368)],22,.9,endtok='endc',endfrac=.35)
    ribbon(S,[(-20,340),(150,392),(300,372),(450,330)],5,1.0,hi=False,endtok='endc',endfrac=.4,shadow=False)
    # (A) الشريط الرئيسي اليميني العريض + خيوط موازية
    ribbon(S,[(880,150),(740,140),(640,232),(462,342)],40,.85,endtok='endc',endfrac=.3)
    ribbon(S,[(880,206),(770,196),(660,268),(520,350)],9,1.0,hi=False,endtok='endc',endfrac=.4)
    ribbon(S,[(880,100),(760,100),(680,160),(590,235)],5,1.0,hi=False,endtok='endc',endfrac=.5,shadow=False)
    # (C) تحت العربة يميناً
    ribbon(S,[(900,478),(770,548),(630,552),(480,506)],18,.9,endtok='endc',endfrac=.35)
    ribbon(S,[(880,452),(760,520),(640,520),(540,486)],4,1.0,hi=False,endtok='endc',endfrac=.5,shadow=False)
    # (E) خيط يسار أسفل
    ribbon(S,[(-20,470),(120,505),(260,500),(380,468)],8,1.0,hi=False,endtok='endc',endfrac=.4,shadow=False)
    # لمعات متعددة
    for x,y,r,o in [(462,342,13,1),(205,404,8,.95),(640,230,7,.9),(120,118,9,.9),(318,70,6,.8),(560,64,7,.85),(770,40,10,.9),(60,300,6,.8),(830,330,8,.85),(520,512,8,.9),(95,455,6,.8),(700,548,7,.85),(380,180,5,.7),(250,470,5,.7),(800,420,6,.75)]:
        S.star(x,y,r,o)
    rnd=random.Random(5 if light else 3)
    for _ in range(70):
        x=rnd.uniform(0,841); y=rnd.uniform(15,560); r=rnd.uniform(.7,2.4)
        S.add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{p["glow"]}" fill-opacity="{rnd.uniform(.25,.8):.2f}"/>')
    return S.svg()

def footer(p,light,H=240):
    S=Svg(p,841,H)
    S.path(f'M0 52 C190 80 380 168 560 150 C700 136 790 80 841 70 L841 {H} L0 {H} Z',S.lin(0,50,0,H,[(0,'w3',1),(.45,'w1',1),(1,'w0',1)]))
    S.path(f'M0 70 C210 96 400 190 580 168 C700 154 780 118 841 110 L841 {H} L0 {H} Z',S.lin(0,90,841,130,[(0,'c0',.9),(.5,'w3',.75),(1,'c1',.95)]))
    S.path('M520 128 C640 108 760 78 841 62 L841 140 C760 138 640 162 520 160 Z',S.lin(520,140,841,70,[(0,'w3',0),(.5,'c2',.85),(1,'hot',.95)]))
    S.path(f'M0 140 C200 152 400 204 560 192 C700 182 780 154 841 148 L841 {H} L0 {H} Z',S.lin(0,150,841,160,[(0,'w3',.85),(.6,'c0',.85),(1,'c1',.95)]))
    S.path(f'M0 190 L841 190 L841 {H} L0 {H} Z',S.lin(0,190,0,H,[(0,'w0',0),(1,'w0',1)]))
    for d,col,w,op in [('M0 100 C210 122 400 196 580 174 C700 160 780 126 841 118','pearl',1.8,.5),('M470 170 C600 176 740 134 841 100','glow',1.6,.5)]:
        S.stroke(d,col,w,op,'b1')
    ribbon(S,[(-30,20),(150,30),(350,150),(560,176)],30,.9,endtok='endc',endfrac=.32)
    ribbon(S,[(-20,70),(160,84),(330,160),(470,176)],6,1.0,hi=False,endtok='endc',endfrac=.4,shadow=False)
    ribbon(S,[(880,70),(720,64),(600,130),(430,196)],20,.9,endtok='endc',endfrac=.35)
    ribbon(S,[(880,108),(730,104),(620,160),(500,206)],4,1.0,hi=False,endtok='endc',endfrac=.5,shadow=False)
    for x,y,r,o in [(560,176,10,1),(60,120,6,.8),(300,150,6,.85),(700,100,7,.85),(430,196,8,.9),(780,170,6,.8),(180,205,5,.75),(620,215,5,.7)]:
        S.star(x,y,r,o)
    rnd=random.Random(11 if light else 9)
    for _ in range(50):
        x=rnd.uniform(0,841); y=rnd.uniform(70,H-8); r=rnd.uniform(.7,2.2)
        S.add(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{p["glow"]}" fill-opacity="{rnd.uniform(.25,.8):.2f}"/>')
    return S.svg()

def underline(p):
    # هلال ذهبي سميك لامع تحت العبارة التعريفية: سميك بالوسط ومدبّب الطرفين
    S=Svg(p,260,34)
    P=[(6,26),(80,2),(180,2),(254,26)]
    pts=bez(*P,n=100); nr=normals(pts); n=100
    Lp=[];Rp=[]
    for i,((x,y),(nx,ny)) in enumerate(zip(pts,nr)):
        w=11*(math.sin(math.pi*i/n)**1.1)/2
        Lp.append((x+nx*w,y+ny*w)); Rp.append((x-nx*w,y-ny*w))
    body=poly(Lp)+' L'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in reversed(Rp))+' Z'
    S.add(f'<path d="{body}" transform="translate(0 3)" fill="#000" fill-opacity=".4" filter="url(#b2)"/>')
    S.add(f'<path d="{body}" fill="{S.lin(6,0,254,0,[(0,"g2",0),(.1,"g2",1),(.28,"g1",1),(.5,"g0",1),(.72,"g1",1),(.9,"g2",1),(1,"g2",0)])}"/>')
    up=[(x+nx*1.6,y+ny*1.6) for (x,y),(nx,ny) in zip(pts,nr)]
    S.stroke(poly(up[18:-18]),'#FFFFFF',1.3,.6,'b1')
    S.star(150,9,3.2,.8)
    return S.svg()

# ── حقيبة وعربة (ألوان الثيم) ──
def bag(p):
    S=Svg(p,260,300)
    S.add('<ellipse cx="130" cy="272" rx="92" ry="9" fill="#000" fill-opacity=".38" filter="url(#b4)"/>')
    front=S.lin(70,100,218,262,[(0,'bag0',1),(.5,'bag1',1),(1,'bag2',1)])
    side=S.lin(34,116,74,262,[(0,'bag2',1),(1,'bagside',1)])
    sheen=S.lin(80,100,190,262,[(0,'#FFFFFF',.45),(.4,'#FFFFFF',0),(1,'#000000',.2)])
    gold=S.lin(90,30,160,110,[(0,'g0',1),(.4,'g1',1),(.75,'g2',1),(1,'g3',1)])
    S.path('M34 116 L74 104 L68 262 L30 254 Z',side)
    S.path('M74 104 L186 100 L218 262 L68 262 Z',front)
    S.path('M74 104 L186 100 L218 262 L68 262 Z',sheen)
    S.stroke('M74 104 L186 100','#FFFFFF',2,.6)
    S.stroke('M98 106 C90 52 108 36 130 36 C156 36 160 70 150 102','#3A1F05',9,.45,extra='transform="translate(1.5 2)"')
    S.stroke('M98 106 C90 52 108 36 130 36 C156 36 160 70 150 102',gold,7)
    S.stroke('M124 104 C118 70 130 54 144 54',gold,3.6)
    S.add(f'<circle cx="142" cy="187" r="22" fill="none" stroke="{gold}" stroke-width="3"/>')
    S.add(f'<path d="M142 172 L146 183 L158 183 L148 190 L152 201 L142 194 L132 201 L136 190 L126 183 L138 183 Z" fill="{gold}"/>')
    S.star(190,126,7,.9)
    return S.svg()
def cart(p):
    S=Svg(p,160,160)
    main=S.lin(0,0,140,130,[(0,'cart0',1),(.5,'cart1',1),(1,'cart2',1)])
    gl=S.lin(0,0,140,0,[(0,'g0',1),(.5,'g1',1),(1,'g2',1)])
    def st(d,w,col=None,extra=''): S.stroke(d,col or main,w,extra=extra)
    S.add('<g transform="translate(6 8)" opacity=".4" filter="url(#b2)">'); st('M139 4 L112 12 L94 98 L22 98',7,'#000'); st('M6 40 L120 30 L98 94 L24 94 Z',6,'#000'); S.add('</g>')
    st('M139 4 L112 12 L94 98 L22 98',7); st('M22 98 L16 114 L96 114',7); st('M6 40 L120 30 L98 94 L24 94 Z',6)
    for g in ['M36 38 L44 92','M64 36 L70 93','M92 33 L94 93','M10 60 L112 52','M16 78 L106 72']: st(g,3.6)
    for g in ['M36 38 L44 92','M64 36 L70 93','M92 33 L94 93','M10 60 L112 52','M16 78 L106 72']: st(g,1.2,'#FFFFFF',extra='stroke-opacity=".5"')
    st('M139 4 L112 12 L94 98 L22 98',2,'#FFFFFF',extra='stroke-opacity=".55"')
    for x,y in [(36,128),(88,128)]:
        S.add(f'<circle cx="{x}" cy="{y}" r="10" fill="none" stroke="{gl}" stroke-width="5"/><circle cx="{x}" cy="{y}" r="3" fill="{p["g1"]}"/>')
    S.star(118,14,5,.9)
    return S.svg()

for name,p,light in [('dark',DARK,False),('light',LIGHT,True)]:
    open(f'header_{name}.svg','w').write(header(p,light))
    open(f'footer_{name}.svg','w').write(footer(p,light))
    open(f'bag_{name}.svg','w').write(bag(p))
    open(f'cart_{name}.svg','w').write(cart(p))
    open(f'underline_{name}.svg','w').write(underline(p))

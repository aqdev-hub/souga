import json,sys
# ── ألوان كل ثيم ──
DARK=dict(bg='#0B050A',w0='#32010C',w1='#460113',w2='#6D0120',w3='#8A0A2C',c0='#A20032',c1='#B3063E',c2='#E3144F',hot='#FF4D73',pink='#FF8DA8',glow='#FFD9A0',
          deep='#12030A', mid='#7A0A2E', accent='#E3144F')
LIGHT=dict(bg='#E8F3FF',w0='#06194A',w1='#0A2A78',w2='#0F4CB8',w3='#1F7FE8',c0='#1565D8',c1='#2C8CFF',c2='#5CB6FF',hot='#A6DCFF',pink='#D3EEFF',glow='#FFFFFF',
          deep='#06194A', mid='#1F7FE8', accent='#5CB6FF')
GOLD=['#FFF1BE','#E9B964','#B9792F','#E3AE58','#6E4413']

W,H=841,700
def stops(p,lst):
    return ''.join(f'<stop offset="{o}" stop-color="{p.get(t,t)}" stop-opacity="{a}"/>' for o,t,a in lst)
class Defs:
    def __init__(s,p): s.p=p; s.items=[]; s.n=0
    def lin(s,x0,y0,x1,y1,lst):
        s.n+=1; i=f'g{s.n}'
        s.items.append(f'<linearGradient id="{i}" gradientUnits="userSpaceOnUse" x1="{x0}" y1="{y0}" x2="{x1}" y2="{y1}">{stops(s.p,lst)}</linearGradient>'); return f'url(#{i})'
    def rad(s,cx,cy,r,lst):
        s.n+=1; i=f'g{s.n}'
        s.items.append(f'<radialGradient id="{i}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{r}">{stops(s.p,lst)}</radialGradient>'); return f'url(#{i})'
FULL='M0 0 L841 0 L841 700 L0 700 Z'
def header(p,light):
    d=Defs(p); body=[]
    def L(path,fill): body.append(f'<path d="{path}" fill="{fill}"/>')
    # القاعدة: أعمق في الأعلى ثم أفتح ثم تتلاشى للخلفية — نفس بنية الداكن
    L(FULL,d.lin(0,0,0,700,[(0,'w1',1),(0.45,'w2',1),(0.70,'w0',1),(0.80,'bg',1),(1,'bg',1)]))
    L(FULL,d.rad(840,130,520,[(0,'hot',0.55),(0.25,'c1',0.95),(0.6,'w3',0.5),(1,'w2',0)]))
    L('M0 292 C150 276 290 338 470 316 C610 298 740 232 841 176 L841 292 C730 340 560 392 380 388 C220 384 90 372 0 352 Z',d.lin(0,320,841,200,[(0,'c1',.8),(.4,'c0',.55),(.75,'hot',.35),(1,'c1',.5)]))
    L('M841 70 C760 80 680 130 610 190 C560 232 520 290 460 330 C540 270 600 200 680 150 C740 112 800 100 841 104 Z',d.lin(460,330,841,80,[(0,'c1',0),(.5,'c2',.7),(1,'hot',.9)]))
    L('M0 352 C90 374 220 392 380 390 C560 394 730 342 841 294 L841 440 C720 430 560 470 380 470 C220 470 90 452 0 420 Z',d.lin(0,360,0,470,[(0,'w0',.75),(1,'w1',0)]))
    L('M0 420 C110 446 240 466 390 458 C560 450 700 392 841 352 L841 470 C700 500 540 540 380 536 C220 532 90 500 0 470 Z',d.lin(0,440,841,420,[(0,'c0',.8),(.5,'w3',.7),(1,'c1',.8)]))
    L('M841 396 C760 430 650 492 520 520 C620 548 740 524 841 470 Z',d.lin(520,520,841,400,[(0,'w3',0),(.5,'c1',.8),(1,'hot',.85)]))
    L('M0 150 C140 220 230 290 340 318 C220 300 110 270 0 236 Z',d.lin(0,150,340,318,[(0,'w3',0),(.6,'c1',.55),(1,'w3',0)]))
    # إضاءة ناعمة وجزيئات لامعة
    L('M0 0 L841 0 L841 700 L0 700 Z',d.rad(420,170,330,[(0,'hot',0.28 if not light else 0.30),(1,'hot',0)]))
    strokes=[('M0 296 C150 280 290 342 470 320 C610 302 740 236 841 180',2.2,1.5,'glow',.55),
             ('M0 352 C90 374 220 392 380 388 C560 392 730 340 841 292',2.0,1.5,'pink',.5),
             ('M0 346 C130 372 270 392 400 372',2.4,1.2,'#F3CC83',.85),
             ('M520 520 C640 548 760 520 841 468',2.0,1.2,'glow',.45)]
    for pa,w,b,t,a in strokes:
        c=p.get(t,t); body.append(f'<path d="{pa}" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="{w}" stroke-linecap="round" filter="url(#b{int(b*10)})"/>')
    gb='M841 186 C770 184 700 190 650 222 C610 250 585 288 540 312 C515 326 492 332 468 335 C540 324 580 306 604 285 C640 252 700 228 760 226 C800 225 825 227 841 229 Z'
    gh='M841 188 C770 186 702 192 652 224 C612 252 587 289 542 313 C518 326 495 332 472 335'
    gf=d.lin(841,206,470,335,[(0,GOLD[0],1),(.18,GOLD[1],1),(.45,GOLD[2],1),(.75,GOLD[3],1),(1,GOLD[4],.8)])
    body.append(f'<path d="{gb}" transform="translate(0 8)" fill="#000" fill-opacity=".45" filter="url(#sh)"/>')
    body.append(f'<path d="{gb}" fill="{gf}" stroke="#5A320A" stroke-opacity=".7" stroke-width="1.2"/>')
    body.append(f'<path d="{gh}" fill="none" stroke="#FFF6D2" stroke-opacity=".9" stroke-width="2.2" stroke-linecap="round"/>')
    # نجوم/لمعات صغيرة
    import random; r=random.Random(7 if light else 3)
    for _ in range(46):
        x=r.uniform(0,841); y=r.uniform(20,520); rr=r.uniform(.8,2.4)
        body.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{rr:.1f}" fill="{p["glow"]}" fill-opacity="{r.uniform(.25,.75):.2f}"/>')
    return wrap(d,body,W,H)
def footer(p,light):
    d=Defs(p); body=[]
    def L(path,fill): body.append(f'<path d="{path}" fill="{fill}"/>')
    base=p['w0']
    L('M0 36 C190 62 380 150 560 134 C700 120 790 62 841 52 L841 200 L0 200 Z',d.lin(0,40,0,200,[(0,'w3',1),(.5,'w1',1),(1,'w0',1)]))
    L('M0 78 C210 104 400 176 580 154 C700 140 780 104 841 96 L841 200 L0 200 Z',d.lin(0,90,841,120,[(0,'c0',.85),(.5,'w3',.7),(1,'c1',.9)]))
    L('M520 118 C640 100 760 70 841 56 L841 130 C760 128 640 150 520 150 Z',d.lin(520,130,841,60,[(0,'w3',0),(.5,'c2',.85),(1,'hot',.95)]))
    L('M0 128 C200 140 400 190 560 178 C700 168 780 140 841 134 L841 200 L0 200 Z',d.lin(0,140,841,150,[(0,'w3',.8),(.6,'c0',.8),(1,'c1',.9)]))
    L('M0 150 L841 150 L841 200 L0 200 Z',d.lin(0,150,0,200,[(0,'w0',0),(1,'w0',1)]))
    for pa,w,b,t,a in [('M470 156 C600 162 740 120 841 88',2.0,1.0,'#F3CC83',.85),('M0 90 C210 112 400 182 580 160 C700 148 780 112 841 104',1.8,1.2,'pink',.45)]:
        c=p.get(t,t); body.append(f'<path d="{pa}" fill="none" stroke="{c}" stroke-opacity="{a}" stroke-width="{w}" stroke-linecap="round" filter="url(#b{int(b*10)})"/>')
    gb='M0 20 C110 16 230 58 330 100 C400 128 450 140 504 142 C440 142 380 126 320 108 C220 76 120 52 0 54 Z'
    gh='M0 24 C112 20 230 60 330 102 C400 130 452 142 506 143'
    gf=d.lin(0,36,506,142,[(0,GOLD[0],1),(.25,GOLD[1],1),(.55,GOLD[2],1),(.85,GOLD[3],1),(1,GOLD[4],.6)])
    body.append(f'<path d="{gb}" transform="translate(0 8)" fill="#000" fill-opacity=".4" filter="url(#sh)"/>')
    body.append(f'<path d="{gb}" fill="{gf}" stroke="#5A320A" stroke-opacity=".7" stroke-width="1.2"/>')
    body.append(f'<path d="{gh}" fill="none" stroke="#FFF6D2" stroke-opacity=".9" stroke-width="2.2" stroke-linecap="round"/>')
    return wrap(d,body,841,200)
def wrap(d,body,w,h):
    filt='<filter id="b15" x="-5%" y="-50%" width="110%" height="200%"><feGaussianBlur stdDeviation="0.8"/></filter><filter id="b12" x="-5%" y="-50%" width="110%" height="200%"><feGaussianBlur stdDeviation="0.6"/></filter><filter id="b10" x="-5%" y="-50%" width="110%" height="200%"><feGaussianBlur stdDeviation="0.5"/></filter><filter id="sh" x="-10%" y="-30%" width="120%" height="160%"><feGaussianBlur stdDeviation="5"/></filter>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs>{filt}{"".join(d.items)}</defs>{"".join(body)}</svg>'

# ── حقيبة وعربة (عنصران مستقلان لكل ثيم) ──
def bag(p,light):
    d=Defs(p)
    front=d.lin(80,200,228,360,[(0,'c2',1),(.55,'c1',1),(1,'w2',1)])
    side=d.lin(44,214,84,360,[(0,'w3',1),(1,'w1',1)])
    sheen=d.lin(90,200,200,360,[(0,'#FFFFFF',.38),(.35,'#FFFFFF',0),(1,'#000000',.18)])
    goldh=d.lin(100,130,170,210,[(0,GOLD[0],1),(.4,GOLD[1],1),(.7,GOLD[2],1),(1,GOLD[3],1)])
    b=[ '<ellipse cx="140" cy="372" rx="100" ry="10" fill="#000" fill-opacity=".35" filter="url(#sh)"/>',
        f'<path d="M44 214 L84 202 L78 360 L40 352 Z" fill="{side}"/>',
        f'<path d="M84 202 L196 198 L228 360 L78 360 Z" fill="{front}"/>',
        f'<path d="M84 202 L196 198 L228 360 L78 360 Z" fill="{sheen}"/>',
        '<path d="M84 202 L196 198" stroke="#FFFFFF" stroke-opacity=".55" stroke-width="2" fill="none"/>',
        f'<path d="M108 204 C100 150 118 134 140 134 C166 134 170 168 160 200" fill="none" stroke="#5A320A" stroke-opacity=".55" stroke-width="9" stroke-linecap="round" transform="translate(1.5 2)"/>',
        f'<path d="M108 204 C100 150 118 134 140 134 C166 134 170 168 160 200" fill="none" stroke="{goldh}" stroke-width="7" stroke-linecap="round"/>',
        f'<path d="M134 202 C128 168 140 152 154 152" fill="none" stroke="{goldh}" stroke-width="3.6" stroke-linecap="round"/>',
        # شعار نجمة صغير على الحقيبة
        f'<circle cx="152" cy="285" r="22" fill="none" stroke="{goldh}" stroke-width="3"/><path d="M152 270 L156 281 L168 281 L158 288 L162 299 L152 292 L142 299 L146 288 L136 281 L148 281 Z" fill="{goldh}"/>']
    return wrap(d,b,260,390).replace('width="260" height="390" viewBox="0 0 260 390"','width="260" height="390" viewBox="10 110 260 290"')
def cart(p,light):
    d=Defs(p)
    main=d.lin(0,0,140,130,[(0,'hot',1),(.45,'c2',1),(1,'c1',1)])
    gl=d.lin(0,0,140,0,[(0,GOLD[0],1),(.5,GOLD[1],1),(1,GOLD[2],1)])
    def st(path,w,col=main,extra=''): return f'<path d="{path}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'
    b=['<g transform="translate(6 8)" opacity=".4" filter="url(#sh)">'+st('M139 4 L112 12 L94 98 L22 98',7,'#000')+st('M6 40 L120 30 L98 94 L24 94 Z',6,'#000')+'</g>',
       st('M139 4 L112 12 L94 98 L22 98',7), st('M22 98 L16 114 L96 114',7), st('M6 40 L120 30 L98 94 L24 94 Z',6)]
    for g in ['M36 38 L44 92','M64 36 L70 93','M92 33 L94 93','M10 60 L112 52','M16 78 L106 72']: b.append(st(g,3.6))
    for g in ['M36 38 L44 92','M64 36 L70 93','M92 33 L94 93','M10 60 L112 52','M16 78 L106 72']: b.append(st(g,1.2,'#FFFFFF','stroke-opacity=".45"'))
    b.append(st('M139 4 L112 12 L94 98 L22 98',2,'#FFFFFF','stroke-opacity=".5"'))
    for x,y in [(36,128),(88,128)]: b.append(f'<circle cx="{x}" cy="{y}" r="10" fill="none" stroke="{gl}" stroke-width="5"/><circle cx="{x}" cy="{y}" r="3" fill="{GOLD[1]}"/>')
    return wrap(d,b,170,160).replace('width="170" height="160" viewBox="0 0 170 160"','width="170" height="160" viewBox="-5 -5 160 160"')
out={}
for name,p,light in [('dark',DARK,False),('light',LIGHT,True)]:
    open(f'header_{name}.svg','w').write(header(p,light))
    open(f'footer_{name}.svg','w').write(footer(p,light))
    open(f'bag_{name}.svg','w').write(bag(p,light))
    open(f'cart_{name}.svg','w').write(cart(p,light))

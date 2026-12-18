import asyncio,sys,re
from playwright.async_api import async_playwright
jobs=[(f'{k}_{t}',sc) for t in ('dark','light') for k,sc in (('header',1.5),('footer',1.5),('bag',2.5),('cart',2.5))]
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch()
        for n,sc in jobs:
            svg=open(n+'.svg').read()
            w,h=map(float,re.search(r'viewBox="[-\d.]+ [-\d.]+ ([\d.]+) ([\d.]+)"',svg).groups())
            pg=await b.new_page(viewport={'width':int(w),'height':int(h)},device_scale_factor=sc)
            await pg.set_content(f'<body style="margin:0;background:transparent">{svg.replace("width=\"%d\""%int(float(re.search(r"width=.(\d+)",svg).group(1))),"width=\"%d\""%w,1)}</body>')
            await pg.screenshot(path=n+'.png',omit_background=True)
        await b.close()
asyncio.run(main())

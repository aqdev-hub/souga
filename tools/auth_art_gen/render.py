import asyncio,re
from playwright.async_api import async_playwright
jobs=[(f'{k}_{t}',sc) for t in ('dark','light') for k,sc in (('header',1.5),('footer',1.5),('bag',2.5),('cart',2.5),('underline',4))]
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch()
        for n,sc in jobs:
            svg=open(n+'.svg').read()
            w,h=map(int,re.search(r'width="(\d+)" height="(\d+)"',svg).groups())
            pg=await b.new_page(viewport={'width':w,'height':h},device_scale_factor=sc)
            await pg.set_content(f'<body style="margin:0;background:transparent">{svg}</body>')
            await pg.screenshot(path=n+'.png',omit_background=True)
        await b.close()
asyncio.run(main())

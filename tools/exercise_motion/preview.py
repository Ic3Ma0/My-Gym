"""Offline multi-angle contact sheet taken from the same Three.js scene."""
from catalog import ROOT, ROWS
from playwright.sync_api import sync_playwright
from PIL import Image
from io import BytesIO
import sys

with sync_playwright() as p:
    browser = p.chromium.launch(args=['--enable-unsafe-swiftshader'])
    page = browser.new_page(viewport={'width': 320, 'height': 350}, offline=True)
    page.on('pageerror', lambda err: print(err))
    page.goto((ROOT/'design/exercise-motion/index.html').as_uri())
    page.evaluate('play=false; window.requestAnimationFrame=()=>0')
    sheet = Image.new('RGB',(320*5,280*len(ROWS)))
    for i, (name,*_) in enumerate(ROWS):
        if i:
            page.evaluate('i=>choose(i)', i)
        for j,(t,yaw) in enumerate([(0,.55),(.5,1.57),(1,.55),(1,1.57),(.75,3.55)]):
            if ROWS[i][1]=='pull' and yaw==.55:
                yaw=2.28
            data = page.evaluate('([t,a])=>{paint(t,a);return document.querySelector("canvas").toDataURL()}',[t,yaw])
            import base64
            im=Image.open(BytesIO(base64.b64decode(data.split(',')[1]))).convert('RGBA')
            tile=Image.new('RGB',im.size,'#191a1e')
            tile.paste(im,mask=im.getchannel('A'))
            sheet.paste(tile,(320*j,280*i))
    sheet.save(sys.argv[1])
    browser.close()

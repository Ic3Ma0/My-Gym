"""Exercise file:// with network disabled and real WebGL in Chromium."""
import sys
from pathlib import Path
from playwright.sync_api import sync_playwright

root=Path(__file__).resolve().parent
with sync_playwright() as runtime:
    browser=runtime.chromium.launch(args=['--enable-unsafe-swiftshader'])
    errors=[]
    for w,h in [(320,568),(390,844),(1200,800)]:
        p=browser.new_page(offline=True,viewport=dict(width=w,height=h),
                           has_touch=w<500,reduced_motion='reduce')
        p.on('pageerror',lambda e:errors.append(e.message))
        p.on('request',lambda r:errors.append(r.url) if not r.url.startswith('file:') else None)
        p.goto((root/'index.html').as_uri())
        p.wait_for_function('model && !state.playing && !pending')
        def click(selector):
            (p.tap if w<500 else p.click)(selector)
            p.wait_for_function('!pending')
        click('#contour')
        still=p.evaluate('[state.yaw,state.pitch,state.zoom,state.phase]')
        click('#before')
        assert p.evaluate('state.previous && state.detail && !state.playing')
        click('#after')
        assert p.evaluate('!state.previous && state.detail')
        assert p.evaluate('[state.yaw,state.pitch,state.zoom,state.phase]')==still
        for n in range(3):
            click(f'#moves button:nth-child({n+1})')
            assert p.evaluate('state.action')==n
            assert p.evaluate('document.documentElement.scrollWidth<=innerWidth')
            for view in range(3):
                click(f'#shots button:nth-child({view+1})')
                assert p.evaluate('state.view')==view
                if view==1:
                    area=p.locator('canvas').bounding_box()
                    x,y=area['x']+area['width']/2,area['y']+area['height']/2
                    p.mouse.move(x,y)
                    p.mouse.down()
                    p.mouse.move(x+40,y+5,steps=3)
                    p.mouse.up()
                    p.mouse.wheel(0,-80)
                    p.wait_for_function('state.zoom>1 && !pending')
                    before=p.evaluate('[state.yaw,state.pitch,state.zoom,state.phase]')
                    click('#versions button:first-child')
                    assert not p.evaluate('state.detail')
                    click('#versions button:last-child')
                    assert p.evaluate('[state.yaw,state.pitch,state.zoom,state.phase]')==before
                    click('#reset')
                    assert p.evaluate('state.zoom')==1
                if len(sys.argv)>1:
                    p.screenshot(path=str(Path(sys.argv[1])/f'{w}-{n}-{view}.png'))
            click('#gold')
            assert p.evaluate('!state.active')
            click('#gold')
            click('#theme')
        p.locator('#time').fill('375')
        assert p.evaluate('state.phase')==.375
        click('#speed')
        assert p.evaluate('state.slow')
        p.click('#play')
        p.wait_for_function('state.phase>.4')
        click('#play')
        assert not p.evaluate('state.playing')
        assert not errors,errors
        print(w,h,'OK')
        p.close()
    browser.close()

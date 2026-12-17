"""Exercise the packaged offline page, not a test copy of the shader."""
from pathlib import Path

from playwright.sync_api import sync_playwright

asset = Path(__file__).resolve().parents[2]/'assets/muscle-orbit/index.html'
with sync_playwright() as pw:
    browser = pw.chromium.launch(args=['--enable-unsafe-swiftshader'])
    page = browser.new_page(viewport={'width':420,'height':800},offline=True)
    page.add_init_script('window.Orbit={postMessage:value=>window.reply=value}')
    page.goto(asset.as_uri())
    page.wait_for_function('window.reply==="ready"', timeout=8000)
    page.evaluate('start([0,1,2,3,1,2,3,1,2,3,1],0,true)')
    for back, points in [
        (False,[(1,.044,.75),(1,.025,.725),(1,.081,.759),(None,.081,.714),(3,.117,.78),(4,.132,.69),(6,.025,.65),(7,.056,.4)]),
        (True,[(2,.044,.75),(3,.117,.78),(5,.132,.69),(8,.056,.4),(9,.054,.51),(10,.074,.18)]),
    ]:
        page.evaluate('b=>view(b?Math.PI:0,0,1,0,0)',back)
        for muscle,x,y in points:
            for side in (-1,1):
                hit=page.evaluate('''([x,y])=>{
                    window.reply=null;
                    pick(.5+x*.92*800/420,.5-(y-.5)*.92);
                    return window.reply;
                }''',[x*side,y])
                assert hit==(str(muscle) if muscle else None),(back,muscle,side,hit)
        page.evaluate('appearance(false)')
        assert page.evaluate('gl.getError()')==0
    page.evaluate('view(.8,.18,2.5,.1,.12)')
    page.evaluate('new Promise(resolve=>requestAnimationFrame(()=>resolve()))')
    assert page.evaluate('gl.getError()')==0
    print('Offline front/back picking, 28 bilateral points, theme and zoom OK')
    browser.close()

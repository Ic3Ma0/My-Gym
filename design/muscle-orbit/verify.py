from playwright.sync_api import sync_playwright
from pathlib import Path
import base64,sys
with sync_playwright() as pw:
    browser=pw.chromium.launch(args=['--enable-unsafe-swiftshader'])
    page=browser.new_page(viewport={'width':390,'height':844},has_touch=True,is_mobile=True)
    page.set_default_timeout(3500)
    page.on('pageerror',lambda e:print('ERROR',e))
    page.goto(Path(__file__).resolve().with_name('index.html').as_uri())
    def see():
        if '--show' in sys.argv:
            print('SCREEN'+base64.b64encode(page.screenshot()).decode())
    see()
    page.tap('#source')
    page.wait_for_selector('canvas')
    see()
    page.tap('[data-y="90"]')
    see()
    page.tap('[data-y="180"]')
    see()
    page.touchscreen.tap(118,270)
    assert '肱三头肌' in page.inner_text('dialog') and '协同' in page.inner_text('dialog')
    page.tap('#close')
    page.tap('[data-y="0"]')
    page.touchscreen.tap(169,237)
    assert '胸 · 6 / 6 组' in page.inner_text('dialog') and '主练' in page.inner_text('dialog')
    page.tap('#close')
    session=page.context.new_cdp_session(page)
    def drag(x,y,dx,dy):
        for phase,pts in [('touchStart',[dict(x=x,y=y)]),('touchMove',[dict(x=x+dx,y=y+dy)]),('touchEnd',[])]:
            session.send('Input.dispatchTouchEvent',dict(type=phase,touchPoints=pts))
        page.wait_for_timeout(150)
        assert not page.locator('dialog').is_visible()
        print(page.inner_text('#angle'))
    drag(135,450,90,-120)
    see()
    drag(240,270,-110,260)
    see()
    assert page.inner_text('#angle')=='346° / -48°'
    page.tap('[data-y="0"]')
    for i in range(4):
        drag(75,380,126,0)
    assert page.inner_text('#angle')=='0° / 0°'
    page.tap('#toggle')
    assert page.inner_text('#toggle')=='看覆盖'
    page.tap('#back')
    page.wait_for_selector('#home')
    print('PASS · front, side, rear, pitch, 360°, records, toggle, back')
    browser.close()

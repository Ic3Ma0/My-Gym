"""Offline Chromium checks."""
import math
from pathlib import Path
from playwright.sync_api import sync_playwright

url = Path(__file__).resolve().with_name("index.html").as_uri()


def setup(browser, width=390, height=844):
    p = browser.new_page(viewport=dict(width=width, height=height), has_touch=True, offline=True)
    p.set_default_timeout(4500)
    errors = []
    p.on("pageerror", lambda e: errors.append(str(e)))
    p.on("request", lambda req: errors.append(req.url) if not req.url.startswith("file:") else None)
    p.goto(url)
    assert not errors, errors
    return p, errors


def check(browser, touch):
    p, errors = setup(browser, 340 if touch else 430, 760 if touch else 880)
    cdp = p.context.new_cdp_session(p)
    wheels = p.locator(".wheel")

    def swipe(index, ticks, expected):
        el = wheels.nth(index)
        box = el.bounding_box()
        w = box["width"]
        x = box["x"] + w * (.85 if ticks > 0 else .15)
        y = box["y"] + 27

        def event(kind, x):
            if touch:
                cdp.send("Input.dispatchTouchEvent", dict(type="touch" + kind,
                         touchPoints=[] if kind == "End" else [dict(x=x, y=y)]))
            else:
                p.mouse.move(x, y)
                if kind == "Start":
                    p.mouse.down()
                elif kind == "End":
                    p.mouse.up()

        event("Start", x)
        p.wait_for_timeout(265)
        assert el.locator(".glass").bounding_box()["width"] > 1.45 * w
        for step in range(1, 7):
            event("Move", x - .34 * ticks * w * step / 6)
        event("End", x - .34 * ticks * w)
        p.wait_for_timeout(330)
        assert el.get_attribute("aria-valuenow") == str(expected), el.get_attribute("aria-valuenow")
        assert abs(el.locator(".glass").bounding_box()["width"] - w) < 1
        if index == 3:
            p.wait_for_function("a => incline===a && target===a", arg=expected)

    assert p.evaluate("document.body.scrollWidth<=innerWidth")
    for i, value in enumerate([4, 11, 21]):
        swipe(i, 1.22, value)
    swipe(3, -2, 5)
    swipe(3, -2, 0)
    # Capture the actual rendered body buffers and grip centers for contact checks.
    p.evaluate("""() => {
      const Real = T.Scene;
      T.Scene = class extends Real {constructor(){super();window.testScene=this;}};
      window.probe=createPress(document.createElement('canvas'));
    }""")
    data = p.evaluate("""() => {
      const results=[];
      for (let a=0;a<=45;a+=5) for (const t of [0,.5,1]) {
        probe.pose(a,t);
        const body=testScene.children.find(o=>o.geometry?.attributes.color);
        const grips=testScene.children.filter(o=>o.isGroup).slice(-2);
        const pts=body.geometry.attributes.position;
        let floor=1,back=1,wrist=[1,1],hip=1,clearance=1;
        const rad=a*Math.PI/180, c=Math.cos(rad),s=Math.sin(rad);
        for(let i=0;i<pts.count;i++){
          const v=new T.Vector3().fromBufferAttribute(pts,i);
          if(!v.lengthSq())continue;
          const {x,y,z}=v;
          floor=Math.min(floor,y);
          const height=(y-.215)*c+z*s, along=(y-.215)*s-z*c;
          if(Math.abs(x)<.074 && along>.19 && along<.325)back=Math.min(height,back);
          if(Math.abs(x)<.07 && z>.012 && z<.15)hip=Math.min(hip,y-.223);
          grips.forEach(({position:g},k)=>{
            wrist[k]=Math.min(wrist[k],v.distanceTo(g));
            const dx=Math.abs(g.x-x);
            if(dx>.041 && dx<.089)clearance=Math.min(clearance,Math.hypot(y-g.y,z-g.z)-.056);
          });
        }
        results.push([floor,back,hip,...wrist,clearance,grips[1].position.x*2-.19]);
      }
      return results;
    }""")
    ranges = [(round(min(row), 5), round(max(row), 5)) for row in zip(*data)]
    print("floor, back, seat, wrists, plate clearance, between bells", ranges)
    assert all(abs(f)<.001 and abs(b)<.004 and abs(h)<.004 and max(l,r)<.03
               and gap>0 and sep>0 for f,b,h,l,r,gap,sep in data)
    p.evaluate("window.samples=[]; function sample(){samples.push(phase);requestAnimationFrame(sample)};sample()")
    for ticks, value in [(4,20),(5,45),(-2,35),(-2,25),(-2,15),(-2,5),(-2,0)]:
        swipe(3, ticks, value)
    phases = p.evaluate("samples")
    assert len(phases)>12 and all(0 < (b-a) % math.tau < .21 for a,b in zip(phases,phases[1:]))
    p.click("#pause")
    phase = p.evaluate("phase")
    swipe(3, 4, 20)
    assert p.evaluate("phase") == phase
    p.click("#pause")
    p.wait_for_function("v => phase!==v",arg=phase)
    assert not errors, errors
    print("PASS", "touch" if touch else "mouse", len(phases), "continuous frames")
    p.close()


with sync_playwright() as pw:
    browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader"])
    for touch in (True, False):
        check(browser, touch)
    browser.close()

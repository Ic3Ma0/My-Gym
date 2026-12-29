"""Check actual offline HTML entry, WebGL, speed, failure and disposal."""
from catalog import ROOT, selected
import sys
from playwright.sync_api import sync_playwright

items=selected(sys.argv[1:])
mesh = (ROOT/'assets/muscle-orbit/mesh.js').read_text()
with sync_playwright() as runtime:
    browser = runtime.chromium.launch(args=['--enable-unsafe-swiftshader'])
    page = browser.new_page(offline=True, viewport={'width': 400, 'height': 250})
    page.add_init_script("""
        window.messages=[];
        window.Bench={postMessage:m=>messages.push(m)};
        window.requestAnimationFrame=fn=>{window.step=fn;return 1};
    """)
    for _,(name,family,gear,angle) in items:
        page.goto((ROOT/'assets/bench-motion/index.html').as_uri())
        page.evaluate('()=>{'+mesh+f"""
            startBench(vertices,indices,{angle or 0},false,true,'{family}','{gear}');
            step(1);
        }}""")
        assert page.evaluate('messages') == ['load','ready'], name
        result = page.evaluate("""()=>{
          const run=(t,play,slow)=>{
            updateBench(play,2,.2,1.8,false,slow);
            step(t);
            return phase;
          };
          run(10,true,false);
          const fast=run(50,true,false);
          const slow=run(90,true,true)-fast;
          const stopped=run(130,false,true);
          const paused=run(170,false,false);
          canvas.dispatchEvent(new Event('webglcontextlost'));
          closeBench();
          return [fast,slow,stopped,paused,zoom,incline,closed,model,messages.at(-1)];
        }""")
        fast,slow,stopped,paused,*tail = result
        assert fast>0 and abs(fast-2*slow)<1e-8 and stopped==paused
        assert tail==[1.8,angle or 0,True,None,'failed'],name
        print(name, 'OK')
    browser.close()

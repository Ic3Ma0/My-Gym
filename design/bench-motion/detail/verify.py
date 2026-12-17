"""Apply the original offline interaction and geometry checks to this entry point."""
from pathlib import Path
from playwright.sync_api import sync_playwright

folder = Path(__file__).resolve().parent
# Run the unchanged script with its relative index.html anchored at this version.
original = folder.parent / "verify.py"
exec(compile(original.read_text(), str(original), "exec"), {"__file__": __file__})

with sync_playwright() as pw:
    browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader"])
    page = browser.new_page(offline=True, viewport={"width":390,"height":844})
    errors = []
    page.on("console",lambda msg: errors.append(msg.text) if msg.type == "error" else None)
    page.goto((folder / "index.html").as_uri())
    page.wait_for_timeout(500)
    checks = page.evaluate("""() => {
      const hand = new T.Group();
      wrapGrip(hand,1,new T.MeshBasicMaterial());
      return hand.children.map(({geometry:g})=>{
        const p=g.attributes.position;
        let radius=Infinity, width=0;
        for(let i=0;i<p.count;i++){
          width=Math.max(width,Math.abs(p.getX(i)));
          radius=Math.min(radius,Math.hypot(p.getY(i),p.getZ(i)));
        }
        return [p.count,radius,width];
      });
    }""")
    print("palm, four fingers, thumb", checks)
    assert not errors, errors
    assert len(checks)==6 and all(n>400 and w<.041 for n,r,w in checks)
    assert all(abs(r-.009)<1e-6 for n,r,w in checks)
    browser.close()

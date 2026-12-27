// Run at the repository root with Playwright available in NODE_PATH.
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const url = pathToFileURL('assets/motion-b/index.html').href;
(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.CHROME,
    args: ['--enable-unsafe-swiftshader'],
  });
  try {
    const p = await browser.newPage({offline:true, viewport:{width:320,height:205}});
    await p.addInitScript(() => {
      window.Bench = { postMessage: value => window.statusMessage = value };
    });
    await p.goto(url);
    const ids = await p.evaluate(() => Object.keys(clips));
    const fs=require('node:fs');
    const legacy=Object.keys(JSON.parse(fs.readFileSync('assets/motion-b/catalog.js','utf8').split('=')[1]));
    const extra=Object.keys(JSON.parse(fs.readFileSync('assets/motion-b/extra-index.js','utf8').slice(20,-2)));
    assert.equal(legacy.length,108);
    assert(extra.length > 0);
    assert.deepEqual(ids,[...legacy,...extra]);
    const known=new Set(legacy);
    for (const key of ids) {
      if(process.argv.includes("--legacy")&&!known.has(key))continue;
      await p.goto(url);
      await p.evaluate(key => {
        const sep = key.lastIndexOf('-');
        const id = key.slice(0,sep);
        startMotion(id, key.slice(sep+1), id.includes('incline') ? 30 : 0, false, 0xd6bb87);
      }, key);
      await p.waitForFunction(() => statusMessage !== 'load', null, {timeout:8000});
      const result = await p.evaluate(() => {
        if (statusMessage !== 'ready') return statusMessage;
        const {skin, body} = player.loaded;
        const paint = body.attributes.paint.array;
        if (!paint.some(v => v > .5) || player.accent.getHex() !== 0xd6bb87) return 'paint';
        for (let i=0; i<player.frames; ++i) {
          player.seek(i);
          for (const a of [skin.points,skin.normals,skin.bar.toArray(),skin.ends,skin.places]) {
            if (!a.every(Number.isFinite)) return 'geometry';
          }
        }
        return current+'-'+sex;
      });
      assert.equal(result,key);
      console.log(key);
      await p.evaluate(() => closeBench());
    }
    for (const kind of ['barbell','dumbbell']) {
      for (const sex of ['male','female']) {
        await p.goto(url);
        await p.evaluate(([kind,sex]) =>
          startMotion(kind+'-incline-bench-press',sex,30,false,0xd6bb87),[kind,sex]);
        await p.waitForFunction(() => ready);
        for (const degrees of [0,5,10,15,20,25,30,35,40,45]) {
          await p.evaluate(d => updateBench(d,false,.4,-.15,1.5,false,true),degrees);
          await p.waitForFunction(() => !loading);
          assert.equal(await p.evaluate(() => current),kind+(degrees===0?'-bench-press':
            degrees===30?'-incline-bench-press':'-press-'+degrees));
        }
        await p.evaluate(() => {
          for (const d of [15,0,35,5,30]) updateBench(d,false,0,0,1,true,false);
        });
        await p.waitForFunction(() => !loading);
        assert.equal(await p.evaluate(() => current),kind+'-incline-bench-press');
        await p.evaluate(() => canvas.dispatchEvent(new Event('webglcontextlost')));
        assert.equal(await p.evaluate(() => statusMessage),'failed');
      }
    }
    await p.goto(url);
    await p.evaluate(() => startMotion('dumbbell-curl','female',0,false,0xd6bb87));
    await p.waitForFunction(() => ready);
    await p.evaluate(() => updateBench(0,false,.9,.22,2,true,true));
    await p.setViewportSize({width:320,height:568});
    await p.waitForFunction(() => player.camera.aspect < 1);
    const [frame, distance, home, speed] = await p.evaluate(() => [
      player.frame, player.camera.position.distanceTo(player.home.target),
      player.home.distance, player.speed,
    ]);
    assert.equal(frame,0);
    assert.equal(speed,.5);
    assert(Math.abs(distance*2*1.06-home)<.001);
    await p.evaluate(() => updateBench(0,true,0,0,1,false,false));
    await p.waitForFunction(() => player.frame > 5);
    await p.evaluate(() => closeBench());
    await p.goto(url);
    await p.evaluate(() => {
      clips['barbell-squat-male'][1].push('missing-equipment');
      startMotion('barbell-squat','male',0,true,0xd6bb87);
    });
    await p.waitForFunction(() => statusMessage === 'failed' && closed);
    console.log('PASS:',process.argv.includes('--legacy')?legacy.length:ids.length,'clips, 40 stops, rapid changes, context loss');
  } finally {
    await browser.close();
  }
})();

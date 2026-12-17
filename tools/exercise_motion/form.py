"""Offline same-camera form comparison. Pass an archived tree as --base."""
import base64
import math
import argparse
from io import BytesIO
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright
from catalog import ROOT, selected

SETUP = """() => {
  play=false;
  window.requestAnimationFrame=()=>0;
  T.WebGLRenderer=class extends T.WebGLRenderer {
    constructor(options){
      super(options);
      const render=this.render;
      this.render=function(scene,camera){
        if(window.joint){
          const {elbow}=model.arms[1];
          const {origin,kneePt}=model.motion;
          const focus={elbow,hip:origin,knee:kneePt,shoulder:model.arms[1].shoulder,
            grip:model.arms[1].grip.position}[window.joint];
          const view=camera.getWorldDirection(new T.Vector3());
          camera.position.copy(focus).addScaledVector(view,-2);
          camera.lookAt(focus);
        }
        render.call(this,scene,camera);
      };
    }
  };
}"""
POSE = """([index,close])=>{
  window.joint=close;
  if(index>=0){choose(index); return}
  // Neutral reference only. Same skin and standing legs, empty relaxed hands.
  model.dispose();
  const node=canvas.cloneNode();
  document.querySelector('canvas').replaceWith(node);
  model=createPress(node,vertices,indices,'neutral','free');
  for(const v of model.rig)v.pec=v.tri=v.delt=0;
  model.theme(false);
  model.motion.arm=b=>{
    const {shoulder,elbow,upper,lower,side,grip}=b;
    shoulder.set(side*.11,model.motion.origin.y+.307,.012);
    const {upper:u,fore:f}=maleFit;
    const down=new T.Vector3(side*.20,-1,.03).normalize();
    elbow.copy(shoulder).addScaledVector(down,u);
    grip.position.copy(elbow).addScaledVector(down,f);
    const bind=new T.Quaternion().setFromAxisAngle(new T.Vector3(1,0,0),Math.PI/2);
    upper.setFromUnitVectors(new T.Vector3(side*.039,-.157,.01).normalize(),down).multiply(bind);
    lower.setFromUnitVectors(new T.Vector3(side*.022,-.11,.006).normalize(),down).multiply(bind);
    grip.rotation.set(Math.PI,0,side*.197,'ZXY');
  }
}"""
FRAME = """([t,views,zoom])=>{
  model.pose(+angle.value,t);
  return views.map(([yaw,pitch])=>{
    model.render(yaw,pitch,zoom);
    return document.querySelector('canvas').toDataURL();
  });
}"""


def frame(page, t, views, zoom, size, background):
    strip = Image.new('RGB',(size*len(views),size),background)
    for i,url in enumerate(page.evaluate(FRAME,[t,views,zoom])):
        tile = Image.open(BytesIO(base64.b64decode(url.split(',')[1]))).convert('RGBA')
        strip.paste(tile,(size*i,0),tile)
    return strip


def open_scene(browser, root, size):
    page = browser.new_page(viewport={'width':size,'height':size*5//4},offline=True)
    page.goto((root/'design/exercise-motion/index.html').resolve().as_uri())
    page.evaluate(SETUP)
    return page


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    parser.add_argument('--base',type=Path)
    parser.add_argument('--size',type=int,default=360)
    parser.add_argument('--motion',default='neutral')
    parser.add_argument('--close',nargs='?',const='elbow',
                        choices=['elbow','hip','knee','shoulder','grip'])
    parser.add_argument('--light',action='store_true')
    parser.add_argument('--frames',type=int,default=1)
    args=parser.parse_args()
    index=-1 if args.motion=='neutral' else selected([args.motion])[0][0]
    views=[(0,.03),(1.57,.03),(math.pi,.03) if index<0 else (.56,.30)]
    if args.close:
        views=[(.62,.12),(1.57,.045),(2.25,.15)]
    args.output.mkdir(exist_ok=True,parents=True)
    with sync_playwright() as pw:
        browser=pw.chromium.launch(args=['--enable-unsafe-swiftshader'])
        pages=[open_scene(browser,r,args.size) for r in ([args.base,ROOT] if args.base else [ROOT])]
        for page in pages:
            page.evaluate(POSE,[index,args.close])
            page.evaluate('v=>model.theme(v)',args.light)
        background='#f4f5f7' if args.light else '#191a1e'
        zoom=(4.8 if args.close=='elbow' else 2.55) if args.close else 1
        for n in range(args.frames):
            t=.5-.5*math.cos(n*math.tau/args.frames) if args.frames>1 else 1
            composed=Image.new('RGB',(3*args.size,len(pages)*args.size))
            for i,page in enumerate(pages):
                composed.paste(frame(page,t,views,zoom,args.size,background),(0,i*args.size))
            composed.save(args.output/f'{n:03d}.png')
        browser.close()


if __name__=='__main__':
    main()

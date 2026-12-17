"""Offline Chromium render and UI checks for the local comparison."""
import argparse
import subprocess
import base64
from io import BytesIO
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from playwright.sync_api import sync_playwright

HERE=Path(__file__).resolve().parent
names=['curl','press','row']


def capture(page,action,view,detail,phase,light=True,gold=True,yaw=None,pitch=None):
    uri=page.evaluate("""([action,view,detail,phase,light,active,yaw,pitch])=>{
      Object.assign(state,{action,view,detail,phase,light,active,playing:false});
      reset();
      if(yaw!==null)state.yaw=yaw;
      if(pitch!==null)state.pitch=pitch;
      draw();
      return canvas.toDataURL();
    }""",[action,view,detail,phase,light,gold,yaw,pitch])
    pix=Image.open(BytesIO(base64.b64decode(uri.split(',')[1])))
    assert pix.getchannel('A').getbbox(), 'empty render'
    out=Image.new('RGB',pix.size,'white' if light else '#1b1d21')
    out.paste(pix,mask=pix.getchannel('A'))
    return out


def grid(page,out,size):
    for i,name in enumerate(names):
        sheet=Image.new('RGB',(4*size,3*size))
        for j in range(3):
            for k,t in enumerate([0,.25,.5,.75]):
                im=capture(page,i,j,True,t,k!=3,k!=3)
                sheet.paste(im,(k*size,j*size))
        sheet.save(out/(name+'-grid.png'))


def setup(pw,size):
    browser=pw.chromium.launch(args=['--enable-unsafe-swiftshader'])
    page=browser.new_page(viewport={'width':size,'height':size},offline=True,reduced_motion='reduce')
    page.goto((HERE/'index.html').as_uri())
    page.add_style_tag(content='canvas{position:fixed;top:0;left:0;width:100vw;height:100vh}')
    page.wait_for_function('renderer && model && canvas.width===innerWidth')
    page.evaluate('window.requestAnimationFrame=()=>0')
    return page


def export(page,out,size):
    font=ImageFont.truetype('/System/Library/Fonts/STHeiti Medium.ttc',size//20)
    for i,name in enumerate(names):
        with subprocess.Popen([
            'ffmpeg','-v','error','-n','-f','rawvideo','-s',f'{2*size}x{size+64}',
            '-pix_fmt','rgb24','-r','20','-i','-','-an','-vcodec','libx264',
            '-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',out/(name+'.mp4')
        ],stdin=subprocess.PIPE) as encoder:
            for view,title in enumerate(['全身','肌肉','握持']):
                light=view!=2
                for j in range(64):
                    sheet=Image.new('RGB',(size*2,size+64),'white' if light else '#1b1d21')
                    pen=ImageDraw.Draw(sheet)
                    for column,label in enumerate(['现版','精细版']):
                        frame=capture(page,i,view,bool(column),j/64,light)
                        sheet.paste(frame,(column*size,64))
                        pen.text((column*size+size//2,32),label,font=font,anchor='mm',
                                 fill='#282a2e' if light else '#ededed')
                    pen.line((size,0,size,size+64),fill='#e4e5e7' if light else '#33363b',width=2)
                    if j==32:
                        sheet.save(out/f'{name}-{view}.png')
                    data=sheet.tobytes()
                    encoder.stdin.write(data)
                    if view==1:
                        encoder.stdin.write(data)
            encoder.stdin.close()
            if encoder.wait():
                raise RuntimeError('ffmpeg failed')
        print(name,flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('output',type=Path)
    parser.add_argument('--size',type=int,default=320)
    parser.add_argument('--export',action='store_true')
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    with sync_playwright() as pw:
        page=setup(pw,args.size)
        (export if args.export else grid)(page,args.output,args.size)

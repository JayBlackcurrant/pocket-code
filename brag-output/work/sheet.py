import sys
from PIL import Image, ImageDraw
out,*f=sys.argv[1:]
W,H=960,540; c=2; r=-(-len(f)//c)
s=Image.new('RGB',(W*c,H*r))
for i,n in enumerate(f):
    im=Image.open(f'stills/{n}.png').convert('RGB').resize((W,H)); ImageDraw.Draw(im).text((8,8),n,fill=(255,255,0)); s.paste(im,(i%c*W,i//c*H))
s.save(out)

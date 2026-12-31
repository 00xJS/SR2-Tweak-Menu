"""Bake the supplied Helvetica Neue Heavy Italic font and ABR brush into unused native texture cells."""
from pathlib import Path
import struct
import sys
from PIL import Image, ImageDraw, ImageFont, ImageChops, ImageFilter

WORK = Path(__file__).resolve().parent
BASE = Path(r'C:\Users\User\Documents\SR-ModWork')
OUT = Path(sys.argv[1]) if len(sys.argv)>1 else BASE / 'stage/SRTweakMenu'
sys.dont_write_bytecode=True
decoder=(BASE/'extract_heads.py').read_text().split('peg = read_pack')[0]
decoder=decoder.replace('os.makedirs(OUT, exist_ok=True)','')
ns={'__file__':str(BASE/'extract_heads.py')}
exec(compile(decoder,str(BASE/'extract_heads.py'),'exec'),ns)

def brushes():
    data = Path(r'D:\Graphic Design\GFX Packs\Brushes\paint brush strokes.abr').read_bytes()
    assert struct.unpack_from('>HH', data) == (6, 2)
    assert data[4:12] == b'8BIMsamp'
    end = 16 + struct.unpack_from('>I', data, 12)[0]
    at = 16
    masks = []
    while at + 4 <= end:
        length = struct.unpack_from('>I', data, at)[0]
        start = at + 4
        top, left, bottom, right, depth, compression = struct.unpack_from('>iiiiHB', data, start + 301)
        w, h = right-left, bottom-top
        assert 0 < w <= 10000 and 0 < h <= 10000 and depth == 8
        p = start + 320
        if compression == 0:
            pixels = data[p:p+w*h]
        else:
            assert compression == 1
            lengths = struct.unpack_from('>' + 'H'*h, data, p)
            p += h*2
            rows = []
            for size in lengths:
                stop, row = p+size, bytearray()
                while p < stop:
                    n = data[p]; p += 1
                    if n <= 127:
                        row.extend(data[p:p+n+1]); p += n+1
                    elif n >= 129:
                        row.extend(bytes([data[p]])*(257-n)); p += 1
                assert len(row) == w and p == stop
                rows.append(row)
            pixels = b''.join(rows)
        mask = Image.frombytes('L', (w, h), pixels)
        masks.append(mask)
        at = start + ((length+3)//4)*4
    return masks

def encode_block(pixels):
    # DXT3 white/black endpoints preserve the font fill and its black shadow.
    alpha = sum(((p[3]*15+127)//255) << (4*i) for i,p in enumerate(pixels))
    visible = [p for p in pixels if p[3]] or pixels
    rgb565 = lambda p: ((p[0]*31+127)//255)<<11 | ((p[1]*63+127)//255)<<5 | ((p[2]*31+127)//255)
    lum = lambda p: p[0]*3+p[1]*6+p[2]
    c0, c1 = rgb565(max(visible,key=lum)), rgb565(min(visible,key=lum))
    if c0 < c1: c0,c1 = c1,c0
    a,b = ns['c565'](c0), ns['c565'](c1)
    pal = [a,b,tuple((2*x+y)//3 for x,y in zip(a,b)),tuple((x+2*y)//3 for x,y in zip(a,b))]
    indices = sum(min(range(4),key=lambda k: sum((p[j]-pal[k][j])**2 for j in range(3)))<<(2*i) for i,p in enumerate(pixels))
    raw = bytearray(alpha.to_bytes(8,'little') + struct.pack('<HHI',c0,c1,indices))
    for i in range(0,16,2): raw[i],raw[i+1] = raw[i+1],raw[i]
    return bytes(raw)

masks = brushes()
contact = Image.new('RGB',(600,len(masks)*100),(64,60,68))
for i, mask in enumerate(masks):
    thumb = mask.copy(); thumb.thumbnail((540,85))
    contact.paste(Image.new('RGB',thumb.size,'white'),(50,i*100+8),thumb)
    ImageDraw.Draw(contact).text((5,i*100+10),str(i),fill='white')
contact.save(WORK/'abr-brushes.png')
# Two actual ABR strokes overlap to cover the panel vertically. Their alpha
# silhouettes, bristle breaks and uneven ends remain; no rectangle is added.
mask=Image.new('L',(128,64))
for index,size,offset,flip in [(0,(124,45),(2,2),False),(11,(123,44),(3,17),True)]:
    stroke=masks[index].crop(masks[index].getbbox()).resize(size,Image.Resampling.LANCZOS)
    if flip:stroke=stroke.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    layer=Image.new('L',(128,64));layer.paste(stroke,offset)
    mask=ImageChops.lighter(mask,layer)
brush=Image.new('RGBA',(128,64),(255,255,255,0));brush.putalpha(mask)

# Ten 24x32 cells, with two transparent pixels of padding per glyph.
atlas = Image.new('RGBA',(128,64))
for i in range(10):
    x,y = (i%5)*24,(i//5)*32
    cell = Image.new('RGBA',(96,128))
    f = ImageFont.truetype(r'D:\Graphic Design\Fonts\Helvetica LT\HelveticaNeueLTProHvIt.otf',116)
    d = ImageDraw.Draw(cell)
    bounds=d.textbbox((0,0),str(i),font=f)
    px=(96-(bounds[2]-bounds[0]))/2-bounds[0]-2
    py=12-bounds[1]
    d.text((px+6,py+7),str(i),font=f,fill=(0,0,0,255),stroke_width=2,stroke_fill=(0,0,0,255))
    d.text((px,py),str(i),font=f,fill='white')
    atlas.alpha_composite(cell.resize((24,32),Image.Resampling.LANCZOS),(x,y))
atlas.save(WORK/'slate-glyphs.png')
metrics=[]
for i in range(10):
    cell=atlas.crop(((i%5)*24,(i//5)*32,(i%5+1)*24,(i//5+1)*32))
    ink=Image.new('L',cell.size)
    ink.putdata([255 if p[0]>170 and p[3]>120 else 0 for p in cell.getdata()])
    bounds=ink.getbbox();assert bounds
    metrics.append('  [%d]={%s},'%(i,','.join(map(str,bounds))))
(OUT/'hud_font.lua').write_text('-- Helvetica Neue Heavy Italic white-ink bounds in each 24x32 glyph cell; excludes drop shadow.\nreturn {\n'+'\n'.join(metrics)+'\n}\n',encoding='utf-8')
# Ten 24x32 cells, with two transparent pixels of padding per glyph.
regular = Image.new('RGBA',(128,64))
for i in range(10):
    x,y = (i%5)*24,(i//5)*32
    cell = Image.new('RGBA',(96,128))
    f = ImageFont.truetype(r'D:\Graphic Design\Fonts\Helvetica LT\HelveticaNeueLTProBd.otf',116)
    d = ImageDraw.Draw(cell)
    bounds=d.textbbox((0,0),str(i),font=f)
    px=(96-(bounds[2]-bounds[0]))/2-bounds[0]-2
    py=12-bounds[1]
    d.text((px+6,py+7),str(i),font=f,fill=(0,0,0,255),stroke_width=2,stroke_fill=(0,0,0,255))
    d.text((px,py),str(i),font=f,fill='white')
    regular.alpha_composite(cell.resize((24,32),Image.Resampling.LANCZOS),(x,y))
regular.save(WORK/'reserve-glyphs.png')
metrics=[]
for i in range(10):
    cell=regular.crop(((i%5)*24,(i//5)*32,(i%5+1)*24,(i//5+1)*32))
    ink=Image.new('L',cell.size)
    ink.putdata([255 if p[0]>170 and p[3]>120 else 0 for p in cell.getdata()])
    bounds=ink.getbbox();assert bounds
    metrics.append('  [%d]={%s},'%(i,','.join(map(str,bounds))))
(OUT/'hud_font_reserve.lua').write_text('-- Helvetica Neue Bold white-ink bounds in each 24x32 glyph cell; excludes drop shadow.\nreturn {\n'+'\n'.join(metrics)+'\n}\n',encoding='utf-8')
brush.save(WORK/'supplied-brush.png')
# Separate ordinary-reserve sprites: respect and special totals retain
# their accepted shadow. White ink position/metrics are exactly the same.
soft_reserve=[]
for i in range(10):
    f=ImageFont.truetype(r'D:\Graphic Design\Fonts\Helvetica LT\HelveticaNeueLTProBd.otf',116)
    face=Image.new('RGBA',(96,128));d=ImageDraw.Draw(face)
    bounds=d.textbbox((0,0),str(i),font=f)
    px=(96-(bounds[2]-bounds[0]))/2-bounds[0]-2;py=12-bounds[1]
    d.text((px,py),str(i),font=f,fill='white')
    shadow=Image.new('L',(96,128));sd=ImageDraw.Draw(shadow)
    sd.text((px+6,py+8),str(i),font=f,fill=220)
    shadow=shadow.filter(ImageFilter.GaussianBlur(4.4))
    cell=Image.new('RGBA',(96,128),(0,0,0,0));cell.putalpha(shadow)
    cell.alpha_composite(face)
    soft_reserve.append(cell.resize((24,32),Image.Resampling.LANCZOS))
soft_cells=[(192, 224), (192, 256), (132, 360), (156, 360), (180, 360), (204, 360), (228, 360), (96, 364), (224, 392), (224, 424)]
# Pack the generated artwork without changing its material or alpha.
# 4px true-neighbour gutters preserve filtering across quadrant boundaries.
symbol=Image.open(WORK/'respect-chrome-source.png').convert('RGBA')
assert symbol.getchannel('A').getextrema()[0]==0,'chrome source must have transparency'
symbol=symbol.crop(symbol.getchannel('A').getbbox())
symbol.thumbnail((60,60),Image.Resampling.LANCZOS)
chrome=Image.new('RGBA',(64,64))
chrome.alpha_composite(symbol,((64-symbol.width)//2,(64-symbol.height)//2))
chrome.save(WORK/'respect-chrome-sprite.png')
pictures = {
            'hud_sheet_08':[(chrome.crop(((n%2)*32-4,(n//2)*32-4,(n%2+1)*32+4,(n//2+1)*32+4)),452,212+n*40) for n in range(4)] + [(brush.crop((0,0,64,64)),320,384)] + [(regular.crop(((i%5)*24,(i//5)*32,(i%5+1)*24,(i//5+1)*32)),x,y) for i,(x,y) in enumerate([(452,0),(452,32),(452,64),(476,84),(452,96),(476,116),(452,128),(476,148),(452,160),(476,180)])],
            'hud_sheet_10':[(brush.crop((64,0,128,64)),448,384),(atlas,384,448)]+[(im,x,y) for im,(x,y) in zip(soft_reserve,soft_cells)]}
peg = ns['read_pack'](ns['PACK'],'interface-backend.peg_xbox2')
sections=[]
for name, imgs in pictures.items():
    entry=None
    for j in range(struct.unpack_from('>H',peg,16)[0]):
        e=24+j*72
        n=peg[e+22:e+70].lstrip(bytes(range(1,32))).split(b'\0')[0].decode('latin-1').lower().split('.')[0]
        if n==name: entry=struct.unpack_from('>IHHH',peg,e); break
    assert entry
    off,w,h,fmt=entry
    assert fmt==0x191
    decoded=Image.frombytes('RGBA',(w,h),bytes(ns['decode'](peg[off:],w,h,fmt)))
    block_records={}
    for im,x,y in imgs:
        assert decoded.crop((x,y,x+im.width,y+im.height)).getchannel('A').getbbox() is None, 'native texture overlap'
        for by in range(0,im.height,4):
            for bx in range(0,im.width,4):
                rel=ns['tiled']((x+bx)//4,(y+by)//4,w//4,4)*16
                block_records[rel]=encode_block(list(im.crop((bx,by,bx+4,by+4)).getdata()))
    sections.append(name.encode().ljust(16,b'\0')+struct.pack('>HHI',w,h,len(block_records))+b''.join(struct.pack('>I',k)+v for k,v in sorted(block_records.items())))
(OUT/'hud_polish.bin').write_bytes(b'SRT2'+struct.pack('>I',len(sections))+b''.join(sections))
print('Extracted',len(masks),'ABR samples; layered strokes 0/11 with transparent edges; Helvetica Neue Heavy Italic ink metrics;', (OUT/'hud_polish.bin').stat().st_size,'bytes')

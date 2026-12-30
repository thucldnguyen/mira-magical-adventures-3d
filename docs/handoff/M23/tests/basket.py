"""Compact the embedded base-color texture of Poly by Google's CC BY 3.0 Picnic Basket.
Input build/m23/basket.glb from https://poly.pizza/m/aWBGhxXig8y . Run from repo root on Mac.
"""
import json,struct,subprocess
from pathlib import Path
p=Path('build/m23')
raw=(p/'basket.glb').read_bytes()
n=struct.unpack_from('<I',raw,12)[0]
doc=json.loads(raw[20:20+n])
data=raw[28+n:]
v=doc['bufferViews'][doc['images'][0]['bufferView']]
i=v['byteOffset']
assert len(data)-i-v['byteLength'] in range(4)
(p/'basket.png').write_bytes(data[i:i+v['byteLength']])
subprocess.run(['sips','-Z','512','-s','format','jpeg','-s','formatOptions','88',str(p/'basket.png'),'--out',str(p/'basket.jpg')],check=True)
jpg=(p/'basket.jpg').read_bytes()
doc['images'][0]['mimeType']='image/jpeg'
v['byteLength']=len(jpg)
data=data[:i]+jpg
doc['buffers'][0]['byteLength']=len(data)
data+=b'\0'*(-len(data)%4)
s=json.dumps(doc,separators=(',',':')).encode()
s+=b' '*(-len(s)%4)
Path('docs/handoff/M23/models/basket.glb').write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(s)+len(data),len(s),b'JSON')+s+struct.pack('<I4s',len(data),b'BIN\0')+data)

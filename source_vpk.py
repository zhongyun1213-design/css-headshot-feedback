"""Read selected entries from native multi-volume Source VPK archives."""
from pathlib import Path
import struct,zlib

class VPK:
 def __init__(self,path):
  self.path=Path(path);b=self.path.read_bytes();sig,version,size=struct.unpack_from('<III',b)
  assert sig==0x55aa1234 and version in (1,2)
  start=12 if version==1 else 28;pos=start;self.data=b;self.payload=start+size;self.files={}
  def string():
   nonlocal pos
   end=b.index(0,pos);s=b[pos:end].decode();pos=end+1;return s
  while ext:=string():
   while folder:=string():
    while name:=string():
     crc,preload,archive,offset,length,term=struct.unpack_from('<IHHIIH',b,pos);pos+=18
     assert term==65535
     pre=b[pos:pos+preload];pos+=preload
     self.files[((folder+'/' if folder!=' ' else '')+name+'.'+ext).lower()]=(crc,archive,offset,length,pre)
 def read(self,name):
  crc,archive,offset,length,pre=self.files[name.lower()]
  if archive==0x7fff: data=self.data[self.payload+offset:self.payload+offset+length]
  else:
   path=self.path.with_name(self.path.name.removesuffix('_dir.vpk')+f'_{archive:03}.vpk')
   with path.open('rb') as f:f.seek(offset);data=f.read(length)
  result=pre+data;assert zlib.crc32(result)==crc,name
  return result

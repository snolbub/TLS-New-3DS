#!/usr/bin/env python3
"""Generate disposable homebrew metadata and inspect a single-content test CIA.

This is a structural check, not signature verification or hardware certification.
No game data, keys, or system artwork is used.
"""
import argparse
import hashlib
from pathlib import Path
import struct
import wave
import zlib

TITLE_ID = 0x000400000FF2A100

def png(path, width, height):
    # Original geometric test pattern, with a transparent-free RGB background.
    rows = bytearray()
    for y in range(height):
        rows.append(0)
        for x in range(width):
            rows.extend((54, 175, 168) if abs(x*height-y*width)<width*height//12
                        else (24, 40, 66))
    def chunk(kind, data):
        return (struct.pack(">I",len(data))+kind+data
                +struct.pack(">I",zlib.crc32(kind+data)))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"
                     +chunk(b"IHDR",struct.pack(">IIBBBBB",width,height,8,2,0,0,0))
                     +chunk(b"IDAT",zlib.compress(rows))+chunk(b"IEND",b""))

def generate(out):
    out.mkdir(parents=True, exist_ok=False)
    png(out/"icon.png",48,48)
    png(out/"banner.png",256,128)
    with wave.open(str(out/"silence.wav"),"wb") as w:
        w.setparams((2,2,44100,0,"NONE","not compressed"))
        w.writeframes(bytes(44100*4))
    (out/"smoke.rsf").write_text("""BasicInfo:
  Title: "RGSS3TEST"
  ProductCode: "CTR-H-RG3T"
  Logo: Homebrew
TitleInfo:
  Category: Application
  UniqueId: 0xFF2A1
Option:
  UseOnSD: true
  FreeProductCode: true
  EnableCrypt: false
  EnableCompress: true
SystemControlInfo:
  SaveDataSize: 0KB
  StackSize: 0x40000
  RemasterVersion: 0
""")

def inspect(path):
    data=path.read_bytes()
    def require(condition, message):
        if not condition:
            raise ValueError(message)
    def align(n):
        return (n+63)&~63
    require(len(data)>=0x2020,"truncated CIA header")
    header,kind,version,cert,ticket,tmd,meta,content=struct.unpack_from("<IHHIIIIQ",data)
    require(header==0x2020 and kind==version==0,"unexpected CIA header")
    require(min(cert,ticket,tmd)>0 and content>=0x200,"missing section")
    require(data[32]==0x80 and not any(data[33:header]),"expected only content index zero")
    start=align(align(align(align(header)+cert)+ticket)+tmd)
    end=start+content
    require(end<=len(data),"truncated content")
    if meta:
        require(align(end)+meta<=len(data),"truncated metadata")
    require(data[start+0x100:start+0x104]==b"NCCH","missing unencrypted NCCH")
    require(struct.unpack_from("<Q",data,start+0x118)[0]==TITLE_ID,"unexpected program ID")
    return {"size":len(data),"content_size":content,"title_id":f"{TITLE_ID:016x}",
            "sha256":hashlib.sha256(data).hexdigest()}

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("action",choices=("generate","inspect"))
    p.add_argument("path",type=Path)
    a=p.parse_args()
    if a.action=="generate":
        generate(a.path)
    else:
        print("CIA_STRUCTURE PASS",inspect(a.path))

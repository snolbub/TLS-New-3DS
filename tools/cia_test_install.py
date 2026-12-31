"""Integrity and isolated Azahar install helpers for the makerom CI test CIA.

Only the single-content, unencrypted test package is supported. The checks
validate data consistency, NOT trusted signatures or real console safety.
"""
import hashlib
from pathlib import Path
import struct
import subprocess

TITLE_ID = 0x000400000FF2A100
DEVICE_TEST_TITLE_ID = 0x000400000FF2A200
DEVICE_SERVICES = {"APT:U","cfg:u","dsp::DSP","fs:USER","gsp::Gpu","hid:USER","ir:rst","mcu::HWC","ptm:sysm","ptm:u","soc:U"}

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
    tmd_start=align(align(align(header)+cert)+ticket)
    start=align(tmd_start+tmd)
    end=start+content
    require(end<=len(data),"truncated content")
    if meta:
        require(align(end)+meta<=len(data),"truncated metadata")
    require(data[start+0x100:start+0x104]==b"NCCH","missing NCCH")
    title=struct.unpack_from("<Q",data,start+0x118)[0]
    require(title in (TITLE_ID,DEVICE_TEST_TITLE_ID),"unexpected program ID")
    if title==DEVICE_TEST_TITLE_ID:
        # NCCH + 0x200 extended header + 0x200 ARM11 local capabilities.
        local=start+0x400
        require(content>=0xa00,"truncated device exheader")
        require(data[local+0x0c]&3==3 and data[local+0x0d]&15==1,
                "device profile lacks 804MHz/L2/124MB flags")
        require(struct.unpack_from("<Q",data,local)[0]==title,"exheader title mismatch")
        require(int.from_bytes(data[local+0x48:local+0x4f],"little")==0x8080,
                "unexpected device filesystem access flags")
        services={data[i:i+8].rstrip(b"\0").decode("ascii") for i in range(local+0x50,local+0x160,8)}
        require(services-{""}==DEVICE_SERVICES,"unexpected device service access list")
        require(struct.unpack_from("<I",data,local+0x1f0)[0]==0x300,
                "unexpected ARM9 access flags (only SD application/direct SD allowed)")
    # Layout from pinned Project_CTR makerom-v0.19.0 tmd.h / tmd.c.
    # That writer uses RSA2048-SHA256, a 0xc4-byte header, 64 0x24-byte
    # info records and one 0x30-byte content chunk. No signature trust implied.
    require(tmd==0x140+0xc4+64*0x24+0x30,"unexpected test TMD size")
    require(struct.unpack_from(">I",data,tmd_start)[0]==0x10004,"unexpected test TMD signature type")
    body=tmd_start+0x140
    require(struct.unpack_from(">Q",data,body+0x4c)[0]==title,"TMD title mismatch")
    require(struct.unpack_from(">H",data,body+0x9e)[0]==1,"TMD content count mismatch")
    records=body+0xc4
    chunk=records+64*0x24
    require(hashlib.sha256(data[records:chunk]).digest()==data[body+0xa4:body+0xc4],
            "TMD info record hash mismatch")
    require(struct.unpack_from(">HH",data,records)==(0,1),"TMD record range mismatch")
    require(hashlib.sha256(data[chunk:chunk+0x30]).digest()==data[records+4:records+0x24],
            "TMD content chunk hash mismatch")
    cid,index,flags,size=struct.unpack_from(">IHHQ",data,chunk)
    require(index==0 and not flags&1 and size==content,"TMD content metadata mismatch")
    digest=hashlib.sha256(data[start:end]).digest()
    require(digest==data[chunk+0x10:chunk+0x30],"TMD content data hash mismatch")
    return {"size":len(data),"content_size":content,"title_id":f"{title:016x}",
            "content_id":f"{cid:08x}","content_sha256":digest.hex(),
            "sha256":hashlib.sha256(data).hexdigest()}

def install_test_cia(azahar, runtime, home, out, env):
    """Install a validated test archive into the caller's fresh profile."""
    info=inspect(runtime)
    root=home/".local/share/azahar-emu"
    if Path(env["HOME"])!=home or Path(env["XDG_DATA_HOME"])!=home/".local/share":
        raise ValueError("CIA install requires the caller's isolated home and data root")
    pattern=f"**/title/00040000/{info['title_id'][-8:]}/content/*.app"
    if list(root.glob(pattern)):
        raise ValueError("test title already installed in profile")
    with (out/"cia-install.log").open("w") as log:
        completed=subprocess.run([str(azahar.resolve()),"--install",str(runtime)],
                                 env=env,stdout=log,stderr=subprocess.STDOUT,timeout=90)
    print((out/"cia-install.log").read_text(errors="replace"),end="")
    installed=list(root.glob(pattern))
    if completed.returncode or len(installed)!=1:
        raise RuntimeError("CIA_INSTALL FAIL: expected one installed test title")
    actual=hashlib.sha256(installed[0].read_bytes()).hexdigest()
    if installed[0].stat().st_size!=info["content_size"] or actual!=info["content_sha256"]:
        raise RuntimeError("CIA_INSTALL FAIL: installed content differs from verified archive")
    print("CIA_INSTALL PASS content_sha256="+actual,flush=True)
    return installed[0]

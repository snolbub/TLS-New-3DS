// SPDX-License-Identifier: GPL-2.0-or-later
#include "streamdecoder.h"
#include <cstdio>
#include <vector>
#include <cassert>
#include <cstdlib>
struct FileSource : TLSAudio::Source {
    FILE *file;
    uint64_t length;
    explicit FileSource(const char *path):file(std::fopen(path,"rb")),length(0){
        assert(file);assert(std::fseek(file,0,SEEK_END)==0);
        long end=std::ftell(file);assert(end>=0);length=end;
        assert(std::fseek(file,0,SEEK_SET)==0);
    }
    ~FileSource()override{std::fclose(file);}
    size_t read(void *d,size_t n)override{return std::fread(d,1,n,file);}
    bool seek(uint64_t p)override{return p<=length && p<=LONG_MAX && !std::fseek(file,static_cast<long>(p),SEEK_SET);}
    uint64_t size()const override{return length;}
};
int main(int argc,char **argv){
    assert(argc>=2);
    unsigned accepted=0,rejected=0,verified=0,nonzero=0,failed=0;
    const bool scan=std::getenv("TLS_SCAN") != nullptr;
    for(int i=1;i<argc;++i){
        FileSource f(argv[i]);TLSAudio::StreamDecoder decoder;
        if(!decoder.open(f)){++rejected; if(!scan){std::fprintf(stderr,"decode rejected %s\n",argv[i]);return 1;}continue;}
        ++accepted;
        const uint64_t frames=decoder.totalFrames();
        bool ok=frames>0 && (decoder.channels()==1 || decoder.channels()==2);
        if(!ok){++failed;continue;}
        const size_t count=static_cast<size_t>(std::min<uint64_t>(frames,1024));
        std::vector<int16_t> buf(count*decoder.channels());
        ok=decoder.read(buf.data(),count,false)==count && decoder.position()>=count;
        bool signal=std::any_of(buf.begin(),buf.end(),[](int16_t x){return x!=0;});
        ok=ok && decoder.seek(frames/2);
        if(ok){
            const auto n=decoder.read(buf.data(),std::min<uint64_t>(count,frames-frames/2),false);
            ok=n>0;
            signal=signal || std::any_of(buf.begin(),buf.begin()+n*decoder.channels(),[](int16_t x){return x!=0;});
        }
        if(ok && frames>=2){
            ok=decoder.seek(frames-1) && decoder.read(buf.data(),count,false)==1 &&
                decoder.read(buf.data(),count,false)==0 && decoder.seek(frames-1) &&
                decoder.read(buf.data(),count,true)==count;
        }
        if(ok){++verified;if(signal)++nonzero;}
        else {++failed;if(!scan)std::fprintf(stderr,"stream check failed %s\n",argv[i]);}
    }
    std::printf("Audio stream check accepted=%u rejected=%u verified=%u nonzero=%u failed=%u\n",accepted,rejected,verified,nonzero,failed);
    return scan?0:rejected!=0 || failed!=0 || nonzero!=accepted;
}

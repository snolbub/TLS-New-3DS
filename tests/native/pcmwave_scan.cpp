// SPDX-License-Identifier: GPL-2.0-or-later
// Local-only compatibility scan; emits aggregate counts, never audio samples.
#include "pcmwave.h"
#include <fstream>
#include <iostream>
#include <vector>
struct FileSource : TLSAudio::Source {
    std::ifstream stream;
    uint64_t length=0;
    explicit FileSource(const char *path):stream(path,std::ios::binary){
        if(stream){stream.seekg(0,std::ios::end);auto n=stream.tellg();if(n>=0)length=uint64_t(n);stream.seekg(0);}
    }
    size_t read(void *d,size_t n)override{stream.read(static_cast<char*>(d),n);return static_cast<size_t>(stream.gcount());}
    bool seek(uint64_t p)override{if(p>length)return false;stream.clear();stream.seekg(static_cast<std::streamoff>(p));return bool(stream);}
    uint64_t size()const override{return length;}
};
int main(int argc,char**argv){
    unsigned supported=0,decoded=0,rejected=0,nonzero=0;
    for(int i=1;i<argc;++i){
        FileSource s(argv[i]);TLSAudio::Wave w;
        if(!w.open(s)){++rejected;continue;}
        ++supported;std::vector<int16_t> buf(2048*w.channels());
        auto n=w.read(buf.data(),2048,false);
        if(n && w.seek(w.totalFrames()/2) && w.read(buf.data(),2048,false)){
            ++decoded;
            for(auto sample:buf)if(sample){++nonzero;break;}
        }
    }
    std::cout<<"WAV files="<<argc-1<<" supported="<<supported<<" decoded_and_seeked="<<decoded<<" nonzero_sample_window="<<nonzero<<" rejected="<<rejected<<"\n";
    return decoded==supported?0:1;
}

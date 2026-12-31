// SPDX-License-Identifier: GPL-2.0-or-later
#include "pcmwave.h"
#include <vector>
#include <iostream>
#include <cassert>
using namespace TLSAudio;
struct Memory : Source {
    std::vector<unsigned char> bytes;
    size_t pos=0;
    size_t read(void*d,size_t n) override {n=std::min(n,bytes.size()-pos);std::memcpy(d,bytes.data()+pos,n);pos+=n;return n;}
    bool seek(uint64_t p) override {if(p>bytes.size())return false;pos=p;return true;}
    uint64_t size()const override{return bytes.size();}
    void tag(const char*s){for(int i=0;i<4;++i)bytes.push_back(s[i]);}
    void w16(unsigned x){bytes.push_back(x&255);bytes.push_back((x>>8)&255);}
    void w32(unsigned x){w16(x&65535);w16(x>>16);}
};
Memory make(unsigned chans,unsigned bits=16){
    Memory s;s.tag("RIFF");s.w32(0);s.tag("WAVE");
    // Odd-sized ancillary chunk and padding.
    s.tag("JUNK");s.w32(1);s.bytes.push_back(3);s.bytes.push_back(0);
    s.tag("fmt ");s.w32(16);s.w16(1);s.w16(chans);s.w32(22050);s.w32(22050*chans*(bits/8));s.w16(chans*(bits/8));s.w16(bits);
    s.tag("data");s.w32(4*chans*(bits/8));
    for(unsigned i=0;i<4*chans;++i) {if(bits==16)s.w16(100+i);else s.bytes.push_back(128+i);}
    unsigned len=s.bytes.size()-8;
    for(int i=0;i<4;++i)s.bytes[4+i]=(len>>(i*8))&255;
    return s;
}
int main(){
    for(unsigned channels=1;channels<=2;++channels){
        auto s=make(channels);Wave w;int16_t out[32]={};
        assert(w.open(s));assert(w.channels()==channels && w.rate()==22050 && w.totalFrames()==4);
        assert(w.read(out,2,false)==2 && out[0]==100 && w.position()==2);
        assert(w.read(out,10,false)==2 && out[0]==int(100+2*channels));
        assert(w.read(out,1,false)==0);
        assert(w.seek(3));assert(w.read(out,5,true)==5 && out[0]==int(100+3*channels) && out[channels]==100);
        assert(w.position()==4 && !w.seek(5));
        auto malformed=s;malformed.bytes.pop_back();assert(!w.open(malformed));
        auto bad=s;bad.bytes[10]='X';assert(!w.open(bad));
        for(size_t end=0;end<s.bytes.size();++end){
            Memory cut=s;cut.bytes.resize(end);assert(!w.open(cut));
        }
    }
    for(unsigned channels=1;channels<=2;++channels){
        auto s=make(channels,8);Wave w;int16_t out[32]={};
        assert(w.open(s));assert(w.read(out,4,false)==4);
        for(unsigned i=0;i<4*channels;++i)assert(out[i]==int(i*256));
        assert(w.seek(3));assert(w.read(out,5,true)==5);
        assert(out[0]==int(3*channels*256) && out[channels]==0);
    }
    std::cout<<"PCM8/PCM16 streaming tests PASS (mono, stereo, seek, loop, truncation, ancillary padding)\n";
}

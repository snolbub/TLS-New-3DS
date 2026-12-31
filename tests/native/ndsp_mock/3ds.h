// SPDX-License-Identifier: GPL-2.0-or-later
// Deterministic host double of the narrow NDSP interface used by audio3ds.
// Does not generate audio or simulate real asynchronous DSP timing.
#pragma once
#include <cstdint>
#include <cstdlib>
#include <vector>
using u64=uint64_t;
using u16=uint16_t;
using Thread=void*;
struct LightLock{};
inline void LightLock_Init(LightLock*){}
inline void LightLock_Lock(LightLock*){}
inline void LightLock_Unlock(LightLock*){}
inline Thread threadCreate(void(*)(void*),void*,int,int,int,bool){return reinterpret_cast<void*>(1);}
inline void threadJoin(Thread,u64){}
inline void threadFree(Thread){}
inline void svcSleepThread(u64){}
inline int ndspInit(){return 0;}
inline void ndspExit(){}
#define R_FAILED(x) ((x)<0)
enum {NDSP_OUTPUT_STEREO, NDSP_FORMAT_MONO_PCM16, NDSP_FORMAT_STEREO_PCM16,
      NDSP_INTERP_LINEAR, NDSP_WBUF_FREE, NDSP_WBUF_QUEUED, NDSP_WBUF_PLAYING, NDSP_WBUF_DONE};
struct ndspWaveBuf {
    void *data_vaddr=nullptr;
    unsigned nsamples=0;
    bool looping=false;
    int status=NDSP_WBUF_FREE;
    u16 sequence_id=0;
};
struct MockChannel {
    bool paused=false;
    unsigned sample=0;
    u16 next=0;
    std::vector<ndspWaveBuf*> queue;
};
static MockChannel mock_channels[24];
static u64 mock_time=0;
inline u64 osGetTime(){return mock_time;}
inline void ndspSetOutputMode(int){}
inline void* linearAlloc(size_t n){return std::malloc(n);}
inline void linearFree(void*p){std::free(p);}
inline void ndspChnSetMix(int,float*){}
inline void ndspChnSetFormat(int,int){}
inline void ndspChnSetInterp(int,int){}
inline void ndspChnSetRate(int,float){}
inline void ndspChnSetPaused(int i,bool v){mock_channels[i].paused=v;}
inline void ndspChnWaveBufClear(int i){
    for(auto *b:mock_channels[i].queue)b->status=NDSP_WBUF_DONE;
    mock_channels[i].queue.clear();
    mock_channels[i].sample=0;
}
inline void ndspChnReset(int i){ndspChnWaveBufClear(i);mock_channels[i]=MockChannel{};}
inline void DSP_FlushDataCache(void*,size_t){}
inline void ndspChnWaveBufAdd(int i,ndspWaveBuf *b){
    auto &c=mock_channels[i]; b->sequence_id=++c.next;
    b->status=c.queue.empty()?NDSP_WBUF_PLAYING:NDSP_WBUF_QUEUED;
    c.queue.push_back(b);
}
inline u16 ndspChnGetWaveBufSeq(int i){auto &c=mock_channels[i];return c.queue.empty()?0:c.queue.front()->sequence_id;}
inline unsigned ndspChnGetSamplePos(int i){return mock_channels[i].sample;}
inline void mock_advance(int i,unsigned n){
    auto &c=mock_channels[i];
    if(c.paused)return;
    while(n && !c.queue.empty()){
        auto *b=c.queue.front();unsigned left=b->nsamples-c.sample;
        if(n<left){c.sample+=n;return;}
        n-=left;b->status=NDSP_WBUF_DONE;
        c.queue.erase(c.queue.begin());c.sample=0;
        if(!c.queue.empty())c.queue.front()->status=NDSP_WBUF_PLAYING;
    }
}

// SPDX-License-Identifier: GPL-2.0-or-later
// Compile the actual candidate against a controlled mock NDSP. This verifies
// queue/position state transitions, not audible playback or device behavior.
// GCC warns about anonymous-namespace implementation members only because
// this test includes the implementation directly, rather than linking it.
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wsubobject-linkage"
#endif
#include "audio3ds.cpp"
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC diagnostic pop
#endif
#include <cassert>
#include <cmath>
static void tick(AudioPrivate &a,int i,unsigned samples){
    mock_advance(i,samples);a.pump(i);
}
static bool near(double a,double b){return std::abs(a-b)<0.0001;}
int main(int argc,char **argv){
    assert(argc==4);
    AudioPrivate a;
    assert(a.ready);
    a.play(0,argv[1],80,100,0.4,true);
    a.play(1,argv[1],30,100,0,true);
    tick(a,0,300);tick(a,1,300);
    auto start=a.pos(0),ambient=a.pos(1);
    a.play(2,argv[2],70,100,0,false);
    assert(mock_channels[0].paused && a.voices[0].pausedByMe);
    tick(a,0,400);tick(a,1,400);
    assert(near(a.pos(0),start) && a.pos(1)>ambient);
    // Replacing ME or failing to open ME cannot release background early.
    a.play(2,argv[2],70,100,0,false);
    a.play(2,"nonexistent.wav",70,100,0,false);
    a.play(2,argv[3],70,100,0,false);
    assert(mock_channels[0].paused);
    // Natural completion resumes the same queued BGM position.
    for(int i=0;i<30 && a.voices[2].active;++i)tick(a,2,2048);
    assert(!a.voices[2].active && !mock_channels[0].paused && near(a.pos(0),start));
    tick(a,0,600);assert(a.pos(0)>start);
    // A new background requested during ME must await ME completion.
    a.play(2,argv[2],70,100,0,false);
    a.play(0,argv[1],80,100,1.2,true);
    assert(a.voices[0].pausedByMe && near(a.pos(0),1.2));
    a.fade(2,120);mock_time+=120;a.pump(2);
    assert(!mock_channels[0].paused && near(a.pos(0),1.2));
    // Explicit stop resumes, but a stopped BGM is never resurrected.
    a.play(2,argv[2],70,100,0,false);
    a.stop(2);assert(!mock_channels[0].paused);
    a.play(2,argv[2],70,100,0,false);
    a.stop(0);a.stop(2);assert(!a.voices[0].active && a.pos(0)==0);
    // Background fade while paused may stop it; ME cleanup cannot revive it.
    a.play(0,argv[1],80,100,0,true);
    a.play(2,argv[2],70,100,0,false);
    a.fade(0,100);mock_time+=100;a.pump(0);a.stop(2);
    assert(!a.voices[0].active && a.pos(0)==0);
    // Failed ME with no current ME must not pause a playing BGM.
    a.play(0,argv[1],80,100,0,true);
    a.play(2,"nonexistent.wav",70,100,0,false);
    a.play(2,argv[3],70,100,0,false);
    assert(!mock_channels[0].paused);
    std::puts("NDSP mock ME state transitions PASS");
}

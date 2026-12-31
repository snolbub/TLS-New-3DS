// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
struct AudioPrivate;
struct RGSSThreadData{};
class Audio {
    AudioPrivate *p;
public:
    Audio(RGSSThreadData&);
    ~Audio();
    void bgmPlay(const char*,int,int,double,int);
    void bgmStop(int);
    void bgmFade(int,int);
    int bgmGetVolume(int);
    void bgmSetVolume(int,int);
    void bgsPlay(const char*,int,int,double);
    void bgsStop();
    void bgsFade(int);
    void mePlay(const char*,int,int);
    void meStop();
    void meFade(int);
    void sePlay(const char*,int,int);
    void seStop();
    void setupMidi();
    double bgmPos(int);
    double bgsPos();
    void reset();
};

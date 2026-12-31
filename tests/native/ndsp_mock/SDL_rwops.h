// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <cstdio>
#include <cstdint>
using Sint64=int64_t;
struct SDL_RWops{std::FILE* file=nullptr;};
constexpr int RW_SEEK_SET=SEEK_SET;
inline size_t SDL_RWread(SDL_RWops*o,void*d,size_t n,size_t count){return std::fread(d,n,count,o->file);}
inline Sint64 SDL_RWseek(SDL_RWops*o,Sint64 offset,int whence){return std::fseek(o->file,offset,whence)?-1:std::ftell(o->file);}
inline Sint64 SDL_RWsize(SDL_RWops*o){
    auto old=std::ftell(o->file);if(std::fseek(o->file,0,SEEK_END))return -1;
    auto n=std::ftell(o->file);std::fseek(o->file,old,SEEK_SET);return n;
}
inline int SDL_RWclose(SDL_RWops*o){return std::fclose(o->file);}

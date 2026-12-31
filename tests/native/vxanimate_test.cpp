// SPDX-License-Identifier: GPL-2.0-or-later
#include "vxanimate3ds.h"
#include <cassert>
#include <cstdio>
int main(){
  float x=16,y=16;
  VXAnimate3DS::apply(x,y,64,32); assert(x==80 && y==16);
  x=400;y=64; VXAnimate3DS::apply(x,y,64,32); assert(x==400 && y==96);
  x=560;y=40; VXAnimate3DS::apply(x,y,64,32); assert(x==560 && y==40);
  x=20;y=420; VXAnimate3DS::apply(x,y,64,32); assert(x==20 && y==420);
  std::puts("VX shader animation predicates PASS");
}

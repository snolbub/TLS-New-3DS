// SPDX-License-Identifier: GPL-2.0-or-later
#include "vxatlaspage.h"
#include <cassert>
#include <iostream>
int main() {
    using namespace VXAtlasPage;
    // All atlas source bands in the upstream implementation.
    const int bands[][2]={{0,384},{416,384},{800,256},{1056,480},{1536,512},{0,512},{512,512},{1024,512},{1536,512},{1536,192}};
    for (auto& band : bands) {
        const int y=band[0],h=band[1]; int total=0;
        for (int p=0;p<Count;++p) {
            Slice s=clip(0,y,h,p);
            if (!s.height) continue;
            assert(s.sourceY>=0 && s.sourceY+s.height<=h);
            assert(s.destinationY>=0 && s.destinationY+s.height<=Height);
            assert(s.sourceY+y==s.destinationY+p*Height);
            total+=s.height;
        }
        assert(total==h);
    }
    auto top=clip(0,800,256,1),bottom=clip(0,800,256,2);
    assert(top.height==224 && bottom.sourceY==224 && bottom.height==32);
    for (int y=0;y<2048;y+=16) {
        int page=pageFor(y+0.5f,15.f);
        assert(page==y/Height);
    }
    std::cout<<"VX atlas page geometry PASS\n";
}

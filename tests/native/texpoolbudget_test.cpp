#include <cassert>
#include "texpoolbudget.h"
int main() {
    using namespace TexPoolBudget;
    assert(paddedBytes(1,1) == 256);
    assert(paddedBytes(512,256) == 524288);
    assert(paddedBytes(513,256) == 1048576);
    assert(paddedBytes(544,416) == 2097152);
    assert(paddedBytes(1024,1024) == 4194304);
    assert(paddedBytes(65535,65535) == 17179869184ULL);
}

#include "frameskipbudget3ds.h"
#include <cassert>
int main() {
    using FrameSkipBudget3DS::Budget;
    Budget b;
    unsigned skips = 0, presents = 0;
    for (unsigned i = 0; i < 300; ++i) {
        if (b.shouldSkip(true, true)) {
            ++skips;
            assert(skips <= Budget::maxConsecutive);
            assert(!b.forced());
        } else {
            ++presents;
            assert(b.forced());
            assert(skips == Budget::maxConsecutive);
            skips = 0;
        }
    }
    assert(presents == 100);
    assert(!b.shouldSkip(false, true) && !b.forced());
    assert(b.shouldSkip(true, true));
    assert(!b.shouldSkip(true, false) && !b.forced());
    assert(b.shouldSkip(true, true));
    assert(b.shouldSkip(true, true));
    assert(!b.shouldSkip(true, true) && b.forced());
    return 0;
}

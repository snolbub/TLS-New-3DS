#include "heapbudget3ds.h"
#include <cassert>
int main() {
    using namespace HeapBudget3DS;
    assert(chooseLinear(124*MiB,12*MiB,0,0)==40*MiB);
    assert(chooseLinear(124*MiB,12*MiB,0,0,48)==48*MiB);
    assert(chooseLinear(124*MiB,20*MiB,0,0)==40*MiB);
    assert(chooseLinear(124*MiB,20*MiB,0,0,48)==48*MiB);
    assert(chooseLinear(124*MiB,20*MiB+1,0,0)==0);
    assert(chooseLinear(64*MiB,12*MiB,0,0)==0);
    assert(chooseLinear(96*MiB,0,0,0)==0);
    assert(chooseLinear(124*MiB,0,1,0)==0);
    assert(chooseLinear(124*MiB,0,0,1)==0);
    assert(chooseLinear(124*MiB,125*MiB,0,0)==0);
    assert(chooseLinear(124*MiB,-1,0,0)==0);
    assert(chooseLinear(-1,0,0,0)==0);
    assert(chooseLinear(124*MiB,12*MiB,0,0,64)==64*MiB);
    assert(chooseLinear(124*MiB,12*MiB+1,0,0,64)==48*MiB);
    assert(chooseLinear(64*MiB,12*MiB,0,0,64)==0);
    assert(chooseLinear(124*MiB,12*MiB,1,0,64)==0);
    assert(chooseLinear(124*MiB,12*MiB,0,0,50)==50*MiB);
    assert(chooseLinear(124*MiB,12*MiB+1,0,0,50)==48*MiB);
    assert(chooseLinear(124*MiB,20*MiB+1,0,0,50)==0);
    assert(chooseLinear(124*MiB,12*MiB,0,0,52)==52*MiB);
    assert(chooseLinear(124*MiB,12*MiB,0,0,56)==56*MiB);
    assert(chooseLinear(124*MiB,12*MiB+1,0,0,52)==48*MiB);
    assert(chooseLinear(124*MiB,12*MiB+1,0,0,56)==48*MiB);
    assert(chooseLinear(124*MiB,20*MiB,0,0,56)==48*MiB);
    assert(chooseLinear(124*MiB,20*MiB+1,0,0,56)==0);
    assert(chooseLinear(124*MiB,0,1,0,52)==0);
    assert(chooseLinear(124*MiB,0,0,1,56)==0);
}

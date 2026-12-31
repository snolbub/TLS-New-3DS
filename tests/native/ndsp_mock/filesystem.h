// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "SDL_rwops.h"
#include <stdexcept>
class FileSystem {
public:
    struct OpenHandler{virtual bool tryRead(SDL_RWops&,const char*)=0;};
    void openRead(OpenHandler&h,const char*name){
        SDL_RWops ops{std::fopen(name,"rb")};
        if(!ops.file)throw std::runtime_error("mock file not found");
        h.tryRead(ops,"wav"); // handler owns/closes the copied RWops.
    }
};

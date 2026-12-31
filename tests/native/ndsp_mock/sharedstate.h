// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "filesystem.h"
struct MockSharedState {
    FileSystem files;
    FileSystem& fileSystem(){return files;}
};
static MockSharedState mock_share;
static MockSharedState *shState=&mock_share;

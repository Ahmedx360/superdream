#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
// Compact packs of the phone build, see Packs.c. Written by ios/Tools/slim.py.
/// Size of the file inside a compact pack, or 0 if these bytes are something else.
uint64_t packSize(const void *pack, size_t length);
uint32_t packBlocks(const void *pack);
/// Blocks do not depend on each other. Any thread may unpack any of them.
bool packUnpack(const void *pack, size_t length, uint32_t block, uint8_t *out);

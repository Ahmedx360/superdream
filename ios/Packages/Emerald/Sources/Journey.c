#include "GameRead.h"
#include <time.h>
#include "Game.h"

// The PokéNav can interrupt the identical sequence of steps with a new
// incoming call if time passes between runs. Replay the local clock at
// recording time, irrespective of the host time zone. No cartridge writes.
void journeyClock(bool fixed) {
    struct tm stamp = { .tm_year = 126, .tm_mon = 11, .tm_mday = 29,
                        .tm_hour = 1, .tm_min = 5, .tm_isdst = -1 };
    gameSetClock(fixed, fixed ? (int64_t)mktime(&stamp) * 1000 : 0);
}

bool journeyAt(int area,int x,int z,int callback) {
    const GameReadPort *c=gameReadFrame();
    if (!c || !c->advanced) return false;
    unsigned s=c->word(0x03005d8c);
    return s>=0x02000000 && s<0x0203fffa && c->half(s+4)==area
        && c->half(s)==x && c->half(s+2)==z
        && c->word(0x030022c4)==callback;
}

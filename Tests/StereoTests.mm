#import "Stereo.hpp"
#include <initializer_list>
#include <cassert>
#include <cstdio>
#include <cstring>
using namespace spatial;

int main() {
    float l[capacity] = {}, r[capacity] = {}, interleaved[capacity*2] = {};
    for (unsigned i = 0; i < capacity; ++i) {
        interleaved[2*i] = l[i] = float(i) / capacity;
        interleaved[2*i + 1] = r[i] = -float(i) / capacity;
    }
    Packet packet;
    for (unsigned n : {1u, 128u, 256u, 480u, 512u, 1024u, capacity}) {
        AudioBufferList a = {1, {{2, n * 8, interleaved}}};
        struct { UInt32 count; AudioBuffer buffers[2]; } b = {2, {
            {1, n * 4, l}, {1, n * 4, r}
        }};
        assert(packet.copy(Stereo::from(&a)));
        assert(packet.frames == n && memcmp(packet.pcm, interleaved, n * 8) == 0);
        memset(packet.pcm, 0, sizeof(packet.pcm));
        assert(packet.copy(Stereo::from(reinterpret_cast<AudioBufferList *>(&b))));
        assert(packet.frames == n && memcmp(packet.pcm, interleaved, n * 8) == 0);
        a.mBuffers[0].mNumberChannels = 1;
        assert(!packet.copy(Stereo::from(&a)));
    }
    assert(!packet.copy(Stereo::from(nullptr)));
    assert(!packet.copy({l, r, 1, capacity + 1}));
    puts("PASS: identical stereo samples for interleaved and planar PCM, invalid formats rejected");
}

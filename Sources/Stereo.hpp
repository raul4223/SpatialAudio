#pragma once
#import <CoreAudio/CoreAudio.h>

namespace spatial {
constexpr unsigned capacity = 4096;

// Core Audio can expose stereo as one interleaved stream or two planar buffers.
struct Stereo {
    float *l, *r;
    unsigned step, frames;

    static Stereo from(const AudioBufferList *list) {
        if (!list || !list->mNumberBuffers) return {};
        const auto &a = list->mBuffers[0];
        if (!a.mData) return {};
        auto first = static_cast<float *>(a.mData);
        if (list->mNumberBuffers == 1 && a.mNumberChannels == 2)
            return {first, first + 1, 2, a.mDataByteSize / 8};
        if (list->mNumberBuffers == 2 && a.mNumberChannels == 1) {
            const auto &b = list->mBuffers[1];
            if (b.mData && b.mNumberChannels == 1 && b.mDataByteSize == a.mDataByteSize)
                return {first, static_cast<float *>(b.mData), 1, a.mDataByteSize / 4};
        }
        return {};
    }
};

struct Packet {
    unsigned frames;
    float pcm[capacity * 2];
    bool copy(Stereo in) noexcept {
        if (!in.frames || in.frames > capacity || !in.l || !in.r) return false;
        frames = in.frames;
        for (unsigned i = 0; i < frames; ++i) {
            pcm[2 * i] = in.l[in.step * i];
            pcm[2 * i + 1] = in.r[in.step * i];
        }
        return true;
    }
};
}

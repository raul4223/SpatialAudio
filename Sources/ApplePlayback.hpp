#pragma once
#import <AVFoundation/AVFoundation.h>
#import "Stereo.hpp"
#include <atomic>
#include <algorithm>
#include <cmath>

namespace spatial {

// The Core Audio callback only copies PCM into a bounded single-producer queue.
// AVFoundation can allocate and block, so it runs on its own serial queue.
class ApplePlayback {
    static constexpr unsigned slots = 64;
    Packet packets[slots];
    std::atomic<unsigned> head{0}, tail{0};
    dispatch_queue_t queue;
    dispatch_source_t source;
    CMAudioFormatDescriptionRef format = nullptr;
    AVSampleBufferAudioRenderer *player;
    AVSampleBufferRenderSynchronizer *clock;
    int32_t rate = 0;
    int64_t cursor = 0;
    bool playing = false;
    double lead = 0;
    int64_t settled = 0;
    double reference = 0;

    bool enqueue(const Packet &packet) {
        CMBlockBufferRef block = nullptr;
        size_t bytes = packet.frames * 2 * sizeof(float);
        if (CMBlockBufferCreateWithMemoryBlock(nullptr, nullptr, bytes, nullptr, nullptr,
                                               0, bytes, 0, &block)) return false;
        OSStatus status = CMBlockBufferReplaceDataBytes(packet.pcm, block, 0, bytes);
        CMSampleBufferRef sample = nullptr;
        if (!status) {
            status = CMAudioSampleBufferCreateReadyWithPacketDescriptions(nullptr, block, format,
                packet.frames, CMTimeMake(cursor, rate), nullptr, &sample);
        }
        CFRelease(block);
        if (status) return false;
        [player enqueueSampleBuffer:sample];
        CFRelease(sample);
        cursor += packet.frames;
        if (player.status == AVQueuedSampleBufferRenderingStatusFailed) return false;
        // AirPods need time to schedule playback over Bluetooth. Avoid constant
        // rate corrections: the tap and the player run on the same output clock.
        if (!playing && cursor >= rate * lead) {
            [clock setRate:1 time:kCMTimeZero];
            playing = true;
            settled = cursor + rate * 3 / 2;
        }
        // The renderer adds its own delay, which varies with the headphones, so
        // compare with the distance measured once playback has settled. Losing
        // most of the lead would starve it, and growth would add delay.
        if (playing && cursor >= settled && cursor % 8192 < packet.frames) {
            double ahead = double(cursor) / rate - CMTimeGetSeconds(clock.currentTime);
            if (!reference) reference = ahead;
            if (ahead < reference - lead * 0.8 || ahead > reference + 0.25) return false;
        }
        return true;
    }

    void drain() {
        while (!failed.load() && tail.load() != head.load()) {
            auto index = tail.load();
            auto &packet = packets[index % slots];
            if (!enqueue(packet)) { failed.store(true); break; }
            float level = 0;
            for (unsigned i = 0; i < packet.frames * 2; i++)
                level = std::max(level, fabsf(packet.pcm[i]));
            peak.store(std::min(1.f, std::max(level, peak.load() * 0.92f)));
            cycles.fetch_add(1);
            tail.store(index + 1);
        }
    }

public:
    std::atomic<unsigned> cycles{0};
    std::atomic<float> peak{0};
    std::atomic<bool> failed{false};

    bool configure(double sampleRate, NSString *uid, double leadTime) {
        lead = leadTime;
        rate = static_cast<int32_t>(sampleRate);
        AudioStreamBasicDescription pcm = { sampleRate, kAudioFormatLinearPCM, kAudioFormatFlagsNativeFloatPacked,
                                             8, 1, 8, 2, 32, 0 };
        AudioChannelLayout layout = {};
        layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo;
        if (CMAudioFormatDescriptionCreate(nullptr, &pcm, sizeof(layout), &layout, 0, nullptr,
                                           nullptr, &format)) return false;
        player = [AVSampleBufferAudioRenderer new];
        player.audioOutputDeviceUniqueID = uid;
        player.allowedAudioSpatializationFormats = AVAudioSpatializationFormatMonoAndStereo;
        clock = [AVSampleBufferRenderSynchronizer new];
        clock.delaysRateChangeUntilHasSufficientMediaData = NO;
        [clock addRenderer:player];
        queue = dispatch_queue_create("br.raul.SpatialAudio.playback",
            dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0));
        source = dispatch_source_create(DISPATCH_SOURCE_TYPE_DATA_ADD, 0, 0, queue);
        dispatch_source_set_event_handler(source, ^{
            @autoreleasepool { this->drain(); }
        });
        dispatch_resume(source);
        return true;
    }

    void push(Stereo in) noexcept {
        auto index = head.load();
        if (index - tail.load() >= slots || !packets[index % slots].copy(in)) {
            failed.store(true);
            return;
        }
        head.store(index + 1);
        dispatch_source_merge_data(source, 1);
    }

    ~ApplePlayback() {
        if (source) {
            dispatch_source_cancel(source);
            dispatch_sync(queue, ^{});
        }
        [clock setRate:0 time:kCMTimeZero];
        [player flush];
        if (format) CFRelease(format);
    }
};
}

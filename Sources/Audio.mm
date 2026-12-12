#import "Audio.h"
#import "ApplePlayback.hpp"
#import <CoreAudio/CoreAudio.h>
#include <memory>
#include <unistd.h>
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>

namespace {
template<class T>
OSStatus readProperty(AudioObjectID object, AudioObjectPropertySelector selector, T &value,
                      AudioObjectPropertyScope scope = kAudioObjectPropertyScopeGlobal) {
    AudioObjectPropertyAddress address = {selector, scope, kAudioObjectPropertyElementMain};
    UInt32 size = sizeof(value);
    return AudioObjectGetPropertyData(object, &address, 0, nullptr, &size, &value);
}

NSString *stringProperty(AudioObjectID object, AudioObjectPropertySelector selector) {
    CFStringRef value = nullptr;
    if (readProperty(object, selector, value)) return nil;
    return CFBridgingRelease(value);
}

AudioObjectID ownProcess() {
    AudioObjectPropertyAddress address = {kAudioHardwarePropertyTranslatePIDToProcessObject,
                                           kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    pid_t pid = getpid();
    AudioObjectID object = 0;
    UInt32 size = sizeof(object);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &address, sizeof(pid), &pid, &size, &object)) return 0;
    return object;
}

bool stereo(const AudioStreamBasicDescription &fmt) {
    return fmt.mFormatID == kAudioFormatLinearPCM && (fmt.mFormatFlags & kAudioFormatFlagIsFloat)
        && fmt.mBitsPerChannel == 32 && fmt.mChannelsPerFrame == 2;
}

OSStatus nativeCallback(AudioDeviceID, const AudioTimeStamp *, const AudioBufferList *in, const AudioTimeStamp *,
                        AudioBufferList *, const AudioTimeStamp *, void *context) {
    static_cast<spatial::ApplePlayback *>(context)->push(spatial::Stereo::from(in));
    return noErr;
}

}

@implementation SpatialOutput
+ (instancetype)current {
    SpatialOutput *item = [SpatialOutput new];
    item->_name = @"Sem saída de áudio";
    if (readProperty(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice, item->_identifier)
        || !item->_identifier) return item;
    const auto device = item->_identifier;
    item->_name = stringProperty(device, kAudioObjectPropertyName) ?: @"Saída do Mac";
    UInt32 transport = 0;
    readProperty(device, kAudioDevicePropertyTransportType, transport);
    item->_bluetooth = transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE;
    AudioStreamBasicDescription fmt = {};
    if (readProperty(device, kAudioDevicePropertyStreamFormat, fmt, kAudioObjectPropertyScopeOutput)) return item;
    item->_rate = fmt.mSampleRate;
    item->_available = stereo(fmt) && (fmt.mSampleRate == 48000 || fmt.mSampleRate == 44100);
    return item;
}
@end

@implementation SpatialSession {
    std::unique_ptr<spatial::ApplePlayback> _apple;
    AudioObjectID _tap, _aggregate;
    AudioDeviceIOProcID _proc;
    BOOL _started;
}

- (NSString *)startOn:(SpatialOutput *)output {
    [self stop];
    @try {
        NSString *failure = [self prepare:output];
        if (failure) [self stop];
        return failure;
    } @catch (NSException *exception) {
        [self stop];
        return @"O macOS não conseguiu configurar a saída 3D. Reconecte os fones.";
    }
}

- (NSString *)prepare:(SpatialOutput *)output {
    auto device = output.identifier;
    NSString *uid = stringProperty(device, kAudioDevicePropertyDeviceUID);
    if (!output.available || !uid || SpatialOutput.current.identifier != device)
        return @"Selecione os AirPods em estéreo como saída do Mac.";
    _apple = std::make_unique<spatial::ApplePlayback>();
    if (!_apple->configure(output.rate, uid)) return @"O macOS não aceitou o formato estéreo.";
    auto process = ownProcess();
    if (!process) return @"O Core Audio não identificou o app. Feche e abra novamente.";
    CATapDescription *tap = [[CATapDescription alloc] initExcludingProcesses:@[@(process)]
                                                               andDeviceUID:uid withStream:0];
    tap.name = @"SpatialAudio";
    tap.privateTap = YES;
    tap.muteBehavior = CATapMutedWhenTapped;
    OSStatus status = AudioHardwareCreateProcessTap(tap, &_tap);
    if (status) return [NSString stringWithFormat:@"Verifique a permissão de áudio do sistema (%d).", status];
    AudioStreamBasicDescription fmt = {};
    if (readProperty(_tap, kAudioTapPropertyFormat, fmt) || !stereo(fmt) || fmt.mSampleRate != output.rate)
        return @"A captura não está em estéreo. Confira a saída de som.";
    NSString *tapUID = stringProperty(_tap, kAudioTapPropertyUID);
    if (!tapUID) return @"O macOS não encontrou a captura de áudio.";
    NSDictionary *properties = @{
        @kAudioAggregateDeviceNameKey: @"SpatialAudio • Fones",
        @kAudioAggregateDeviceUIDKey: NSUUID.UUID.UUIDString,
        @kAudioAggregateDeviceIsPrivateKey: @YES,
        @kAudioAggregateDeviceIsStackedKey: @NO,
        @kAudioAggregateDeviceTapListKey: @[@{@kAudioSubTapUIDKey: tapUID, @kAudioSubTapDriftCompensationKey: @YES}]
    };
    status = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)properties, &_aggregate);
    if (status) return [NSString stringWithFormat:@"Erro ao conectar a saída (%d).", status];
    status = AudioDeviceCreateIOProcID(_aggregate, nativeCallback, _apple.get(), &_proc);
    if (status) return [NSString stringWithFormat:@"Erro ao preparar a reprodução (%d).", status];
    status = AudioDeviceStart(_aggregate, _proc);
    if (status) return [NSString stringWithFormat:@"Confira a permissão de áudio do sistema e tente novamente (%d).", status];
    _started = YES;
    return nil;
}

- (void)stop {
    if (_started) AudioDeviceStop(_aggregate, _proc);
    if (_proc) AudioDeviceDestroyIOProcID(_aggregate, _proc);
    if (_aggregate) AudioHardwareDestroyAggregateDevice(_aggregate);
    if (_tap) AudioHardwareDestroyProcessTap(_tap);
    _started = NO;
    _proc = nullptr;
    _aggregate = _tap = 0;
    _apple.reset();
}
- (void)dealloc { [self stop]; }
- (unsigned)cycles { return _apple ? _apple->cycles.load() : 0; }
- (float)peak { return _apple ? _apple->peak.load() : 0; }
- (BOOL)failed { return _apple && _apple->failed.load(); }
@end

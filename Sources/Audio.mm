#import "Audio.h"
#import "ApplePlayback.hpp"
#import <CoreAudio/CoreAudio.h>
#include <dlfcn.h>
#include <memory>
#include <unistd.h>
#include <vector>
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>

namespace {
// The AirPods driver publishes the best spatial stream on the output device.
// These selectors are not in the SDK. If a macOS version drops them, reading
// fails and the app captures everything, as it did before.
constexpr AudioObjectPropertySelector spatialOwnerPID = 'acsc';
constexpr AudioObjectPropertySelector spatialChannels = 'spnc';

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

// Browsers play through a helper process. macOS maps it to the app that owns it.
pid_t owningApp(pid_t pid) {
    static auto lookup = reinterpret_cast<pid_t (*)(pid_t)>(
        dlsym(RTLD_DEFAULT, "responsibility_get_pid_responsible_for_pid"));
    pid_t owner = lookup ? lookup(pid) : 0;
    return owner > 0 ? owner : pid;
}

std::vector<AudioObjectID> audioProcesses() {
    AudioObjectPropertyAddress address = {kAudioHardwarePropertyProcessObjectList,
                                           kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    UInt32 size = 0;
    if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject, &address, 0, nullptr, &size)) return {};
    std::vector<AudioObjectID> list(size / sizeof(AudioObjectID));
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &address, 0, nullptr, &size, list.data())) return {};
    list.resize(size / sizeof(AudioObjectID));
    return list;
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
    item->_name = NSLocalizedString(@"Sem saída de áudio", nil);
    item->_uid = item->_model = @"";
    if (readProperty(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice, item->_identifier)
        || !item->_identifier) return item;
    const auto device = item->_identifier;
    item->_name = stringProperty(device, kAudioObjectPropertyName) ?: NSLocalizedString(@"Saída do Mac", nil);
    item->_uid = stringProperty(device, kAudioDevicePropertyDeviceUID) ?: @"";
    item->_model = stringProperty(device, kAudioDevicePropertyModelUID) ?: @"";
    UInt32 transport = 0;
    readProperty(device, kAudioDevicePropertyTransportType, transport);
    item->_bluetooth = transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE;
    AudioStreamBasicDescription fmt = {};
    if (readProperty(device, kAudioDevicePropertyStreamFormat, fmt, kAudioObjectPropertyScopeOutput)) return item;
    item->_rate = fmt.mSampleRate;
    item->_available = stereo(fmt) && (fmt.mSampleRate == 48000 || fmt.mSampleRate == 44100);
    return item;
}

- (NSArray<NSNumber *> *)nativeProcesses {
    UInt32 channels = 0;
    pid_t owner = 0;
    if (readProperty(_identifier, spatialChannels, channels) || channels <= 2
        || readProperty(_identifier, spatialOwnerPID, owner) || owner <= 0 || owner == getpid()) return @[];
    NSMutableArray *found = [NSMutableArray new];
    for (auto process : audioProcesses()) {
        pid_t pid = 0;
        if (readProperty(process, kAudioProcessPropertyPID, pid) || pid == getpid()) continue;
        if (owningApp(pid) == owningApp(owner)) [found addObject:@(process)];
    }
    return found;
}

+ (BOOL)paused:(NSArray<NSNumber *> *)processes {
    BOOL found = NO;
    for (NSNumber *process in processes) {
        UInt32 running = 0;
        if (readProperty(process.unsignedIntValue, kAudioProcessPropertyIsRunningOutput, running)) continue;
        if (running) return NO;
        found = YES;
    }
    return found;
}

+ (BOOL)otherAppPlaying {
    for (auto process : audioProcesses()) {
        UInt32 running = 0;
        pid_t pid = 0;
        if (!readProperty(process, kAudioProcessPropertyIsRunningOutput, running) && running
            && !readProperty(process, kAudioProcessPropertyPID, pid) && pid != getpid()) return YES;
    }
    return NO;
}
@end

@implementation OutputMonitor {
    void (^_handler)(void);
    AudioObjectPropertyListenerBlock _listener;
    AudioObjectID _device;
    BOOL _pending;
}

static const AudioObjectPropertyAddress defaultOutput = {
    kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
static const AudioObjectPropertyAddress deviceChanges[] = {
    {kAudioDevicePropertyStreamFormat, kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain},
    {kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain},
    {kAudioObjectPropertyName, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain},
    {spatialChannels, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain},
    {spatialOwnerPID, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain}
};

- (instancetype)initWithHandler:(void (^)(void))handler {
    if ((self = [super init])) {
        _handler = [handler copy];
        __weak OutputMonitor *weak = self;
        _listener = ^(UInt32, const AudioObjectPropertyAddress *) { [weak changed]; };
        AudioObjectAddPropertyListenerBlock(kAudioObjectSystemObject, &defaultOutput, dispatch_get_main_queue(), _listener);
        [self follow];
    }
    return self;
}

// One route change sends several notifications. Report them once.
- (void)changed {
    if (_pending) return;
    _pending = YES;
    __weak OutputMonitor *weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 60 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        OutputMonitor *strong = weak;
        if (!strong) return;
        strong->_pending = NO;
        [strong follow];
        strong->_handler();
    });
}

- (void)follow {
    AudioObjectID device = 0;
    readProperty(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice, device);
    if (device == _device) return;
    [self unfollow];
    _device = device;
    if (!device) return;
    for (const auto &address : deviceChanges)
        AudioObjectAddPropertyListenerBlock(device, &address, dispatch_get_main_queue(), _listener);
}

- (void)unfollow {
    if (!_device) return;
    for (const auto &address : deviceChanges)
        AudioObjectRemovePropertyListenerBlock(_device, &address, dispatch_get_main_queue(), _listener);
    _device = 0;
}

- (void)dealloc {
    [self unfollow];
    AudioObjectRemovePropertyListenerBlock(kAudioObjectSystemObject, &defaultOutput, dispatch_get_main_queue(), _listener);
}
@end

@implementation SpatialSession {
    std::unique_ptr<spatial::ApplePlayback> _apple;
    AudioObjectID _tap, _aggregate;
    AudioDeviceIOProcID _proc;
    BOOL _started;
}

- (NSString *)startOn:(SpatialOutput *)output excluding:(NSArray<NSNumber *> *)processes lead:(double)lead {
    [self stop];
    @try {
        NSString *failure = [self prepare:output excluding:processes lead:lead];
        if (failure) [self stop];
        return failure;
    } @catch (NSException *exception) {
        [self stop];
        return NSLocalizedString(@"O macOS não conseguiu configurar a saída 3D. Reconecte os fones.", nil);
    }
}

- (NSString *)prepare:(SpatialOutput *)output excluding:(NSArray<NSNumber *> *)processes lead:(double)lead {
    auto device = output.identifier;
    NSString *uid = stringProperty(device, kAudioDevicePropertyDeviceUID);
    if (!output.available || !uid || SpatialOutput.current.identifier != device)
        return NSLocalizedString(@"Selecione os AirPods em estéreo como saída do Mac.", nil);
    _apple = std::make_unique<spatial::ApplePlayback>();
    if (!_apple->configure(output.rate, uid, lead)) return NSLocalizedString(@"O macOS não aceitou o formato estéreo.", nil);
    auto process = ownProcess();
    if (!process) return NSLocalizedString(@"O Core Audio não identificou o app. Feche e abra novamente.", nil);
    CATapDescription *tap = [[CATapDescription alloc] initExcludingProcesses:[processes arrayByAddingObject:@(process)]
                                                               andDeviceUID:uid withStream:0];
    tap.name = @"SpatialAudio";
    tap.privateTap = YES;
    tap.muteBehavior = CATapMutedWhenTapped;
    OSStatus status = AudioHardwareCreateProcessTap(tap, &_tap);
    if (status) return [NSString stringWithFormat:NSLocalizedString(@"Verifique a permissão de áudio do sistema (%d).", nil), status];
    AudioStreamBasicDescription fmt = {};
    if (readProperty(_tap, kAudioTapPropertyFormat, fmt) || !stereo(fmt) || fmt.mSampleRate != output.rate)
        return NSLocalizedString(@"A captura não está em estéreo. Confira a saída de som.", nil);
    NSString *tapUID = stringProperty(_tap, kAudioTapPropertyUID);
    if (!tapUID) return NSLocalizedString(@"O macOS não encontrou a captura de áudio.", nil);
    NSDictionary *properties = @{
        @kAudioAggregateDeviceNameKey: @"SpatialAudio • Fones",
        @kAudioAggregateDeviceUIDKey: NSUUID.UUID.UUIDString,
        @kAudioAggregateDeviceIsPrivateKey: @YES,
        @kAudioAggregateDeviceIsStackedKey: @NO,
        @kAudioAggregateDeviceTapListKey: @[@{@kAudioSubTapUIDKey: tapUID, @kAudioSubTapDriftCompensationKey: @YES}]
    };
    status = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)properties, &_aggregate);
    if (status) return [NSString stringWithFormat:NSLocalizedString(@"Erro ao conectar a saída (%d).", nil), status];
    status = AudioDeviceCreateIOProcID(_aggregate, nativeCallback, _apple.get(), &_proc);
    if (status) return [NSString stringWithFormat:NSLocalizedString(@"Erro ao preparar a reprodução (%d).", nil), status];
    status = AudioDeviceStart(_aggregate, _proc);
    if (status) return [NSString stringWithFormat:NSLocalizedString(@"Confira a permissão de áudio do sistema e tente novamente (%d).", nil), status];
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

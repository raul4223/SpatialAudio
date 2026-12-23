#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface SpatialOutput : NSObject
@property(readonly) NSString *name;
@property(readonly) NSString *uid;
@property(readonly) double rate;
// The current format is the 44.1 or 48 kHz stereo that the renderer accepts.
@property(readonly) BOOL available;
@property(readonly) BOOL bluetooth;
@property(readonly) unsigned int identifier;
// "product vendor" in hexadecimal for Bluetooth headphones.
@property(readonly) NSString *model;
+ (instancetype)current;
// Audio processes of the app that is playing more than two channels natively.
- (NSArray<NSNumber *> *)nativeProcesses;
+ (BOOL)paused:(NSArray<NSNumber *> *)processes;
// Another app has an open output, even if it is only playing silence.
+ (BOOL)otherAppPlaying;
@end

// Calls back on the main queue when the output device or its format changes.
@interface OutputMonitor : NSObject
- (instancetype)initWithHandler:(void (^)(void))handler;
@end

@interface SpatialSession : NSObject
// lead is the audio queued before playback starts, in seconds.
- (nullable NSString *)startOn:(SpatialOutput *)output excluding:(NSArray<NSNumber *> *)processes lead:(double)lead;
- (void)stop;
@property(readonly) unsigned int cycles;
@property(readonly) float peak;
@property(readonly) BOOL failed;
@end
NS_ASSUME_NONNULL_END

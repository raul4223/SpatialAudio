#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface SpatialOutput : NSObject
@property(readonly) NSString *name;
@property(readonly) double rate;
@property(readonly) BOOL available;
@property(readonly) BOOL bluetooth;
@property(readonly) unsigned int identifier;
+ (instancetype)current;
// Audio processes of the app that is playing more than two channels natively.
- (NSArray<NSNumber *> *)nativeProcesses;
+ (BOOL)paused:(NSArray<NSNumber *> *)processes;
@end

@interface SpatialSession : NSObject
- (nullable NSString *)startOn:(SpatialOutput *)output excluding:(NSArray<NSNumber *> *)processes;
- (void)stop;
@property(readonly) unsigned int cycles;
@property(readonly) float peak;
@property(readonly) BOOL failed;
@end
NS_ASSUME_NONNULL_END

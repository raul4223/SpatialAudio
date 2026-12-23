#import "../Sources/Audio.h"
// Stands in for Core Audio so the model and the interface run without capture.
NS_ASSUME_NONNULL_BEGIN
@interface Simulation : NSObject
@property(class, copy) NSString *uid, *model;
@property(class) double rate;
@property(class) BOOL available, silent, otherApp, broken;
@property(class, copy) NSArray<NSNumber *> *native;
@property(class, copy, nullable) NSString *startError;
@property(class, readonly) int starts;
@property(class, readonly) double lead;
@property(class, readonly) BOOL running;
+ (void)notify;
@end
NS_ASSUME_NONNULL_END

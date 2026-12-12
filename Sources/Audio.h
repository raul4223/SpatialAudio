#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface SpatialOutput : NSObject
@property(readonly) NSString *name;
@property(readonly) double rate;
@property(readonly) BOOL available;
@property(readonly) BOOL bluetooth;
@property(readonly) unsigned int identifier;
+ (instancetype)current;
@end

@interface SpatialSession : NSObject
- (nullable NSString *)startOn:(SpatialOutput *)output;
- (void)stop;
@property(readonly) unsigned int cycles;
@property(readonly) float peak;
@property(readonly) BOOL failed;
@end
NS_ASSUME_NONNULL_END

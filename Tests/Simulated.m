#import "Simulated.h"
#import <QuartzCore/QuartzCore.h>
static NSString *sUID = @"pods", *sModel = @"2024 4c", *sError;
static double sRate = 48000, sLead;
static BOOL sAvailable = YES, sSilent, sOther, sBroken, sRunning;
static NSArray<NSNumber *> *sNative = @[];
static int sStarts;
static void (^sHandler)(void);

@implementation Simulation
+ (NSString *)uid { return sUID; }            + (void)setUid:(NSString *)v { sUID = [v copy]; }
+ (NSString *)model { return sModel; }        + (void)setModel:(NSString *)v { sModel = [v copy]; }
+ (double)rate { return sRate; }              + (void)setRate:(double)v { sRate = v; }
+ (BOOL)available { return sAvailable; }      + (void)setAvailable:(BOOL)v { sAvailable = v; }
+ (BOOL)silent { return sSilent; }            + (void)setSilent:(BOOL)v { sSilent = v; }
+ (BOOL)otherApp { return sOther; }           + (void)setOtherApp:(BOOL)v { sOther = v; }
+ (BOOL)broken { return sBroken; }            + (void)setBroken:(BOOL)v { sBroken = v; }
+ (NSArray<NSNumber *> *)native { return sNative; } + (void)setNative:(NSArray<NSNumber *> *)v { sNative = [v copy]; }
+ (NSString *)startError { return sError; }   + (void)setStartError:(NSString *)v { sError = [v copy]; }
+ (int)starts { return sStarts; }
+ (double)lead { return sLead; }
+ (BOOL)running { return sRunning; }
+ (void)notify { if (sHandler) sHandler(); }
@end

@implementation SpatialOutput
+ (instancetype)current {
    SpatialOutput *item = [SpatialOutput new];
    item->_name = @"AirPods Pro";
    item->_uid = sUID;
    item->_model = sModel;
    item->_rate = sRate;
    item->_available = sAvailable;
    item->_bluetooth = YES;
    item->_identifier = (unsigned)sUID.hash;
    return item;
}
- (NSArray<NSNumber *> *)nativeProcesses { return sNative; }
+ (BOOL)paused:(NSArray<NSNumber *> *)processes { return NO; }
+ (BOOL)otherAppPlaying { return sOther; }
@end

@implementation OutputMonitor
- (instancetype)initWithHandler:(void (^)(void))handler { self = [super init]; sHandler = [handler copy]; return self; }
@end

@implementation SpatialSession
- (NSString *)startOn:(SpatialOutput *)output excluding:(NSArray<NSNumber *> *)processes lead:(double)lead {
    sStarts++;
    sLead = lead;
    sRunning = sError == nil;
    return sError;
}
- (void)stop { sRunning = NO; }
- (unsigned)cycles { return (unsigned)(CACurrentMediaTime() * 94); }
- (float)peak { return sSilent ? 0 : 0.35 + 0.3 * sin(CACurrentMediaTime() * 9) * sin(CACurrentMediaTime() * 23); }
- (BOOL)failed { return sBroken; }
@end

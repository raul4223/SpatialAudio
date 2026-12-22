#import "../Sources/Audio.mm"
int main() {
    @autoreleasepool {
        auto output = SpatialOutput.current;
        printf("Bluetooth=%d, %.0f Hz, stereo=%d, own process=%d, native=%lu\n",
                output.bluetooth, output.rate, output.available, ownProcess()!=0,
                (unsigned long)output.nativeProcesses.count);
        return !output.available || !ownProcess();
    }
}

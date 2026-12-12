#import "../Sources/Audio.mm"
int main() {
    @autoreleasepool {
        auto output = SpatialOutput.current;
        printf("Bluetooth=%d, %.0f Hz, stereo=%d, own process=%d\n",
                output.bluetooth, output.rate, output.available, ownProcess()!=0);
        return !output.available || !ownProcess();
    }
}

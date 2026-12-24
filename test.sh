#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build
export CLANG_MODULE_CACHE_PATH="$PWD/.build/modules"
xcrun clang++ -ISources -std=c++17 -fobjc-arc -O2 -Wall Tests/StereoTests.mm -framework Foundation -o .build/StereoTests
.build/StereoTests
if [[ "${1:-}" == "--probe" ]]; then
    xcrun clang++ -std=c++17 -Wall -fobjc-arc -O2 Tests/Probe.mm -framework AVFoundation -framework CoreMedia -framework CoreAudio -framework Foundation -o .build/Probe
    .build/Probe
fi
xcrun swiftc Sources/Placement.swift Tests/PlacementTests.swift -o .build/PlacementTests
.build/PlacementTests
xcrun swiftc Sources/Priority.swift Tests/PriorityTests.swift -o .build/PriorityTests
.build/PriorityTests
# The model runs against simulated audio. Nothing is captured or played.
xcrun clang -Wall -fobjc-arc -c Tests/Simulated.m -o .build/Simulated.o
xcrun swiftc -swift-version 5 -import-objc-header Tests/Simulated.h Sources/{Model,Priority,Recovery,Headphones,Tour}.swift \
  Tests/ModelTests.swift .build/Simulated.o -framework QuartzCore -o .build/ModelTests
.build/ModelTests

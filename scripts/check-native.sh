#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
TEMP_DIR=$(mktemp -d)
swiftc -module-cache-path "$TEMP_DIR/cache" ios/Shared/PawState.swift ios/Tests/main.swift -o "$TEMP_DIR/paw-tests"
"$TEMP_DIR/paw-tests"

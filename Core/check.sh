#!/bin/sh
# The same check as `swift run corecheck`, for a Mac that only has the Command Line Tools: there SwiftPM stops at
# "unable to lookup item 'PlatformPath'" before it builds anything. Same files, same compiler.
set -e
cd "$(dirname "$0")"
out=.build/plain
mkdir -p $out
swiftc -emit-library -static -emit-module -parse-as-library -module-name SygnalistCore -enable-testing \
  Sources/SygnalistCore/*.swift -emit-module-path $out/SygnalistCore.swiftmodule -o $out/libSygnalistCore.a
swiftc -I $out Sources/corecheck/*.swift $out/libSygnalistCore.a -o $out/corecheck
exec $out/corecheck

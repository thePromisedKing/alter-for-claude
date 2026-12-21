#!/bin/sh
set -e
cd "$(dirname "$0")"
mkdir -p build
swiftc -D SELFTEST -parse-as-library main.swift selftest.swift -o build/selftest
build/selftest
T=$(mktemp -d)
mkdir -p "$T/Library/Application Support"
HOME="$T" SELFTEST_CREATE=1 build/selftest
rm -rf "$T"

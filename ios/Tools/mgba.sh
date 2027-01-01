#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
mkdir -p .local
if [ ! -d .local/mgba-0.10.5 ]; then
 curl -fsSL https://codeload.github.com/mgba-emu/mgba/tar.gz/refs/tags/0.10.5 -o .local/core.tgz
 echo "91d6fbd32abcbdf030d58d3f562de25ebbc9d56040d513ff8e5c19bee9dacf14  .local/core.tgz" | shasum -a 256 -c -
 tar -C .local -xf .local/core.tgz
fi

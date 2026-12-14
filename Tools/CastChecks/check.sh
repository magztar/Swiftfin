#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
temp="$(mktemp -d)"
trap 'rm -f "$temp/streams" "$temp/startup"; rmdir "$temp"' EXIT
base=Shared/Objects/MediaPlayerManager
swiftc "$base/RemotePlaybackURL.swift" "$base/CastStreamPolicy.swift" Tools/CastChecks/StreamChecks.swift -o "$temp/streams"
"$temp/streams"
swiftc Swiftfin/Objects/Chromecast/CastStartup.swift Tools/CastChecks/StartupChecks.swift -o "$temp/startup"
"$temp/startup"

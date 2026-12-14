# iOS Chromecast playback

This unofficial experiment builds on [Swiftfin](https://github.com/jellyfin/Swiftfin) at [dd144ae](https://github.com/jellyfin/Swiftfin/commit/dd144aeefdf865171afd4f3bd62147f3fe5f37c3). OpenAI Codex generated the changes in this branch. Swiftfin contributors retain credit for the original work under the [Mozilla Public License 2.0](../LICENSE.md). The base already includes [the bitrate fix by gspetrou](https://github.com/jellyfin/Swiftfin/pull/2473).

## What changed

- Select a receiver on the home or item screen before starting playback. Switching during playback remains available. Chromecast stays behind the existing experimental preference.
- Wait for playback confirmation when the user requests Play. Previously, buffering after an acknowledged load could cancel the startup timer before playback began.
- Build the HLS playlist URL using the configured server and its base path. Preserve encoded parameters and reject playlist URLs on a different origin.
- For eligible startup failures, request one fresh H.264/AAC transcode at up to 720p and 4 Mbps. This requires server transcoding permission and does not apply to live streams.

## What was tested

The tester reported successful casting with a private iPhone build based on Swiftfin 1.7.1. Several things changed together, so that result does not isolate a single cause. A separate simulator harness exercised the Cast player with a silent HLS clip on a Chromecast Ultra and confirmed playback, pause, resume and stop.

This branch adapts those changes to a newer Swiftfin revision, keeps the upstream default for experimental Cast and adds safeguards for competing playback. The full hardware test has not been repeated on this revision.

## How to check

Run `sh Tools/CastChecks/check.sh` with the Swift compiler installed. The checks cover URL handling, bitrate limits, startup states, receiver ownership and retry rules.

On an iPhone, enable Chromecast in the experimental settings and allow local network access. Select an available TV, start a movie, then pause, resume, seek and disconnect. Also test switching from local playback, a slow first segment, a server that denies transcoding and a second sender taking over. Keep stream URLs and access tokens out of reports.

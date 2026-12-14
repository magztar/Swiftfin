//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//

import Foundation

// Compile with RemotePlaybackURL.swift and CastStreamPolicy.swift using swiftc.
@main
enum StreamChecks {

    static func main() {
        let standard = CastStreamPolicy.standard
        let fallback = CastStreamPolicy.compatibility
        precondition(standard.bitrate(requested: 0) == 20_000_000)
        precondition(standard.bitrate(requested: 120_000_000) == 20_000_000)
        precondition(standard.bitrate(requested: 6_000_000) == 6_000_000)
        precondition(standard.maxWidth == 1920 && standard.maxHeight == 1080)
        precondition(fallback.bitrate(requested: 0) == 4_000_000)
        precondition(fallback.bitrate(requested: 20_000_000) == 4_000_000)
        precondition(fallback.bitrate(requested: 1_500_000) == 1_500_000)
        precondition(fallback.maxWidth == 1280 && fallback.maxHeight == 720)

        let server = URL(string: "https://media.example/jellyfin/?proxy=a%2Bb")!
        let playlist = "Videos/123/master.m3u8"
        let expected = "https://media.example/jellyfin/" + playlist + "?proxy=a%2Bb&ApiKey=sample"
        for path in [
            playlist,
            "/" + playlist,
            "/jellyfin/" + playlist,
            "https://MEDIA.example:443/jellyfin/" + playlist,
            "/" + playlist + "?api_key=sample",
            "/" + playlist + "?ApiKey=sample&api_key=old",
            "/" + playlist + "?ApiKey=&api_key=",
        ] {
            precondition(RemotePlaybackURL.playlist(path, serverURL: server, accessToken: "sample")?.absoluteString == expected)
        }

        let local = URL(string: "http://192.0.2.1:8096")!
        let path = "/Videos/1/master.m3u8?Tag=a%2Bb%2Fz&api_key=clip%2B1&AudioStreamIndex=3"
        let localURL = RemotePlaybackURL.playlist(path, serverURL: local, accessToken: "session")
        precondition(localURL?.absoluteString == "http://192.0.2.1:8096/Videos/1/master.m3u8?Tag=a%2Bb%2Fz&AudioStreamIndex=3&ApiKey=clip%2B1")

        for invalid in [
            "file:///test.m3u8", "//other.example/test.m3u8", "https://other.example/test.m3u8",
            "https://media.example:8443/test.m3u8", "http://media.example/test.m3u8",
            "https://somebody@media.example/test.m3u8", "/../test.m3u8", "/%2E%2E/test.m3u8", "/Videos/1/file.mp4",
        ] {
            precondition(RemotePlaybackURL.playlist(invalid, serverURL: server, accessToken: "sample") == nil)
        }
        precondition(RemotePlaybackURL.playlist(playlist, serverURL: server, accessToken: nil) == nil)
        print("Cast stream checks passed (26 assertions)")
    }
}

//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation

enum RemotePlaybackURL {

    /// The receiver cannot send the app's authorization header. Build the playlist
    /// against the configured server only, even when Jellyfin returns an absolute URL.
    static func playlist(_ path: String, serverURL: URL, accessToken: String?) -> URL? {
        guard var server = URLComponents(url: serverURL, resolvingAgainstBaseURL: true),
              let scheme = server.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = server.host, !host.isEmpty, server.user == nil, server.password == nil,
              let stream = URLComponents(string: path), stream.user == nil, stream.password == nil,
              stream.path.lowercased().hasSuffix(".m3u8"), !stream.path.contains("\\"),
              !stream.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
        else { return nil }

        if stream.scheme != nil || stream.host != nil {
            let defaultPort = scheme == "https" ? 443 : 80
            guard stream.scheme?.lowercased() == scheme,
                  stream.host?.lowercased() == host.lowercased(),
                  (stream.port ?? defaultPort) == (server.port ?? defaultPort) else { return nil }
        }

        // A reverse proxy's path may already be included in the transcoding URL.
        let slashes = CharacterSet(charactersIn: "/")
        let prefix = server.percentEncodedPath.trimmingCharacters(in: slashes)
        let endpoint = stream.percentEncodedPath.trimmingCharacters(in: slashes)
        server.percentEncodedPath = prefix.isEmpty || endpoint.hasPrefix(prefix + "/")
            ? "/" + endpoint : "/" + prefix + "/" + endpoint
        server.fragment = nil

        // Jellyfin 12 can reject legacy api_key. Keep any media-specific token,
        // remove aliases and empty values, and preserve the encoded stream parameters.
        let names = ["apikey", "api_key"]
        let items = (stream.queryItems ?? []) + (server.queryItems ?? [])
        let provided = items.first { names.contains($0.name.lowercased()) && $0.value?.isEmpty == false }?.value
        guard let token = provided ?? accessToken, !token.isEmpty,
              let encodedToken = token.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { return nil }

        let params = (server.percentEncodedQueryItems ?? []) + (stream.percentEncodedQueryItems ?? [])
        server.percentEncodedQueryItems = params.filter {
            !names.contains(($0.name.removingPercentEncoding ?? $0.name).lowercased())
        } + [URLQueryItem(name: "ApiKey", value: encodedToken)]
        return server.url
    }
}

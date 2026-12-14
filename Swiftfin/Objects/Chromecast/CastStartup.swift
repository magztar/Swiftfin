//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//

import Foundation

/// A LOAD acknowledgement alone doesn't imply the TV could download the first segment.
struct CastStartup {

    enum Response {
        case wait, play, ready
    }

    private(set) var hasRequestedPlay = false
    private(set) var confirmed = false

    mutating func receive(acknowledged: Bool, playing: Bool, paused: Bool, wantsPlay: Bool) -> Response {
        guard acknowledged, !confirmed else { return .wait }
        if playing || (paused && !wantsPlay) {
            confirmed = true
            return .ready
        }
        if paused && wantsPlay && !hasRequestedPlay {
            hasRequestedPlay = true
            return .play
        }
        return .wait
    }

    static func owns(
        id: String,
        reportedID: String?,
        contentURL: URL?,
        requestedURL: URL?,
        sessionID: Int,
        acceptedSessionID: Int?,
        loadAcknowledged: Bool = false,
        previousSessionID: Int? = nil
    ) -> Bool {
        if let acceptedSessionID, sessionID != acceptedSessionID { return false }
        if let reportedID { return reportedID == id }
        guard sessionID > 0 else { return false }
        if acceptedSessionID != nil {
            return contentURL == nil || contentURL == requestedURL
        }
        // A previous or cancelled LOAD can have the same URL. Only learn a new
        // session after the receiver acknowledges this request, never during cleanup.
        return loadAcknowledged && sessionID != previousSessionID && requestedURL != nil && contentURL == requestedURL
    }
}

enum CastFailure: LocalizedError, Equatable {

    case connection
    case preparation
    case load(Int?)
    case receiver
    case timeout

    var canRetryStream: Bool {
        switch self {
        case .load, .receiver, .timeout: true
        case .connection, .preparation: false
        }
    }

    func retryAllowed(compatibility: Bool, live: Bool, started: Bool, connected: Bool, receiverBusy: Bool) -> Bool {
        canRetryStream && !compatibility && !live && !started && connected && !receiverBusy
    }

    private static let swedish = Bundle.main.preferredLocalizations.first?.hasPrefix("sv") == true

    static let retrying = swedish ? "Försöker igen i 720p…" : "Trying again at 720p…"
    static let preparing = swedish ? "Förbereder videon på Jellyfin…" : "Preparing video on Jellyfin…"
    static let loading = swedish ? "Väntar på att tv:n ska starta videon…" : "Waiting for playback on the TV…"
    static let playHere = swedish ? "Spela på den här enheten" : "Play on this device"

    var errorDescription: String? {
        let sv = Self.swedish
        switch self {
        case .connection:
            return sv ? "Kontakten med tv:n bröts. Välj tv:n igen." : "Lost the connection to the TV. Select the TV again."
        case .preparation:
            return sv
                ? "Swiftfin kunde inte få en spelbar videoström från Jellyfin. Kontrollera servern och tillåtelse att konvertera video."
                : "Swiftfin could not get a playable stream from Jellyfin. Check the server and video transcoding permissions."
        case .timeout:
            return sv ? "Tv:n bekräftade inte att videon startade. Kontrollera att tv:n kan nå Jellyfin." :
                "The TV did not confirm playback. Check that the TV can reach Jellyfin."
        case .receiver, .load:
            var message = sv
                ? "Tv:n kunde inte spela videon. Kontrollera att tv:n kan nå Jellyfin och att servern kan konvertera filmen."
                : "The TV could not play the video. Check that the TV can reach Jellyfin and the server can transcode the movie."
            if case let .load(code?) = self { message += " (Cast \(code))" }
            return message
        }
    }
}

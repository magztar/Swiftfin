//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

#if os(iOS)
import SwiftUI

extension VideoPlayer.PlaybackControls.Toolbar.ActionButtons {

    struct PlaybackDestination: View {

        @Environment(MediaSession.self)
        private var mediaSession

        @Environment(VideoPlayer.ViewState.self)
        private var viewState

        var body: some View {
            Button {
                viewState.showCastPicker = true
            } label: {
                Label {
                    Text("Chromecast")
                } icon: {
                    CastGlyph(connected: mediaSession.isRemotePlayback)
                }
            }
            .accessibilityIdentifier("cast.player.destination")
        }
    }
}
#endif

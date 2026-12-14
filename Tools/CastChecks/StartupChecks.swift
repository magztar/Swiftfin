//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//

import Foundation

@main
enum StartupChecks {

    static func main() {
        var startup = CastStartup()
        precondition(startup.receive(acknowledged: false, playing: true, paused: false, wantsPlay: true) == .wait)
        for _ in 0 ..< 35 {
            precondition(startup.receive(acknowledged: true, playing: false, paused: false, wantsPlay: true) == .wait)
            precondition(!startup.confirmed)
        }
        precondition(startup.receive(acknowledged: true, playing: false, paused: true, wantsPlay: true) == .play)
        precondition(startup.receive(acknowledged: true, playing: false, paused: true, wantsPlay: true) == .wait)
        precondition(startup.receive(acknowledged: true, playing: true, paused: false, wantsPlay: true) == .ready)
        precondition(startup.confirmed)
        precondition(startup.receive(acknowledged: true, playing: false, paused: true, wantsPlay: true) == .wait)
        var paused = CastStartup()
        precondition(paused.receive(acknowledged: true, playing: false, paused: true, wantsPlay: false) == .ready)

        let media = URL(string: "https://example.test/stream.m3u8?playSessionId=1")!
        let other = URL(string: "https://example.test/stream.m3u8?playSessionId=2")!
        func owns(_ reported: String?, _ url: URL?, _ session: Int?, current: Int = 7, bind: Bool = false, previous: Int? = nil) -> Bool {
            CastStartup.owns(
                id: "one", reportedID: reported, contentURL: url, requestedURL: media, sessionID: current,
                acceptedSessionID: session, loadAcknowledged: bind, previousSessionID: previous
            )
        }
        precondition(owns("one", nil, nil))
        precondition(owns(nil, media, nil, bind: true, previous: 6))
        precondition(!owns(nil, media, nil, bind: true, previous: 7))
        precondition(!owns(nil, media, nil, current: 0, bind: true))
        // A late STOP must not claim another attempt that reused the same URL.
        precondition(!owns(nil, media, nil))
        precondition(owns(nil, media, 7))
        precondition(!owns("one", media, 7, current: 8))
        precondition(!owns("other", media, nil))
        precondition(!owns(nil, other, nil))
        precondition(!owns(nil, nil, nil))
        precondition(owns(nil, nil, 7))
        precondition(!owns(nil, other, 7))
        precondition(!owns(nil, media, 7, current: 8))
        precondition(!owns("other", nil, 7))
        precondition(!owns(nil, nil, 0, current: 0))

        for reason in [CastFailure.connection, .preparation, .timeout, .receiver, .load(2100)] {
            func retry(_ second: Bool = false, live: Bool = false, started: Bool = false, online: Bool = true, busy: Bool = false) -> Bool {
                reason.retryAllowed(compatibility: second, live: live, started: started, connected: online, receiverBusy: busy)
            }
            precondition(retry() == (reason != .connection && reason != .preparation))
            precondition(!retry(true))
            precondition(!retry(live: true))
            precondition(!retry(started: true))
            precondition(!retry(online: false))
            precondition(!retry(busy: true))
        }
        print("Cast startup checks passed: buffered-only, delayed PLAY, pause, ownership, retry and cancellation")
    }
}

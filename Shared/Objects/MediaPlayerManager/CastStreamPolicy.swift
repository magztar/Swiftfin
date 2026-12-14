//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//

/// The receiver downloads its own stream. An iPhone speed test does not measure that link.
enum CastStreamPolicy {

    case standard
    case compatibility

    var maxWidth: Int { self == .compatibility ? 1280 : 1920 }
    var maxHeight: Int { self == .compatibility ? 720 : 1080 }

    func bitrate(requested: Int) -> Int {
        let ceiling = self == .compatibility ? 4_000_000 : 20_000_000
        return requested > 0 ? min(requested, ceiling) : ceiling
    }
}

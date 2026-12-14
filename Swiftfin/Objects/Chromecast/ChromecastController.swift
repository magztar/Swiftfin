//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

#if os(iOS)
import Defaults
import Foundation
@preconcurrency import GoogleCast

@MainActor
@Observable
final class ChromecastController: NSObject, @preconcurrency GCKSessionManagerListener, @preconcurrency GCKDiscoveryManagerListener {

    private static var instance: ChromecastController?

    static var shared: ChromecastController {
        if let instance { return instance }

        let controller = ChromecastController()
        instance = controller
        return controller
    }

    private(set) var devices: [GCKDevice] = []
    private(set) var connectedName: String?
    private(set) var connectingName: String?
    private(set) var selectedDeviceID: String?
    private(set) var connectionError: String?

    @ObservationIgnored private weak var mediaSession: MediaSession?
    @ObservationIgnored private var connectionTask: Task<Void, Never>?
    @ObservationIgnored private var connectionID = UUID()

    private var sessions: GCKSessionManager {
        GCKCastContext.sharedInstance().sessionManager
    }

    override private init() {
        super.init()

        let criteria = GCKDiscoveryCriteria(applicationID: kGCKDefaultMediaReceiverApplicationID)
        let options = GCKCastOptions(discoveryCriteria: criteria)
        options.disableAnalyticsLogging = true
        options.launchOptions = GCKLaunchOptions(relaunchIfRunning: false)
        options.disableDiscoveryAutostart = true
        options.startDiscoveryAfterFirstTapOnCastButton = false
        options.suspendSessionsWhenBackgrounded = true
        options.stopReceiverApplicationWhenEndingSession = false
        GCKCastContext.setSharedInstanceWith(options)
        sessions.add(self)
        GCKCastContext.sharedInstance().discoveryManager.add(self)
    }

    func startDiscovery() {
        guard Defaults[.Experimental.chromecast] else { return }

        let discovery = GCKCastContext.sharedInstance().discoveryManager
        discovery.passiveScan = false
        discovery.startDiscovery()
        didUpdateDeviceList()
    }

    func stopDiscovery() {
        GCKCastContext.sharedInstance().discoveryManager.stopDiscovery()
    }

    static func updateAvailability() {
        if !Defaults[.Experimental.chromecast] { clearSelection() }
    }

    static func clearSelection() {
        guard let instance else { return }

        instance.stopDiscovery()
        instance.devices = []
        instance.disconnect()
    }

    func didUpdateDeviceList() {
        guard Defaults[.Experimental.chromecast] else { return }

        let discovery = GCKCastContext.sharedInstance().discoveryManager
        devices = (0 ..< discovery.deviceCount).map { discovery.device(at: $0) }
            .filter { $0.hasCapabilities(.videoOut) || !$0.hasCapabilities(.audioOut) }
    }

    /// Keep a selected receiver across titles, but never start a second, local stream first.
    static func attachSelected(to media: MediaSession, fallback: any MediaPlayer) -> Bool {
        guard Defaults[.Experimental.chromecast], let controller = instance,
              let selected = controller.selectedDeviceID, controller.connectedName != nil,
              let session = controller.sessions.currentCastSession,
              session.device.uniqueID == selected, session.connectionState == .connected else { return false }

        controller.mediaSession = media
        return media.attach(player: ChromecastMediaPlayer(session: session), localFallback: fallback)
    }

    private func clearRoute() {
        connectionID = UUID()
        connectionTask?.cancel()
        connectionTask = nil
        connectingName = nil
        connectedName = nil
        selectedDeviceID = nil
        mediaSession = nil
        connectionError = nil
    }

    func disconnect() {
        let media = mediaSession
        let deviceID = selectedDeviceID
        clearRoute()
        let id = connectionID
        let transfer = media?.returnToLocalPlayback()
        Task {
            await transfer?.value
            guard connectionID == id, let deviceID, sessions.currentCastSession?.device.uniqueID == deviceID else { return }
            sessions.endSessionAndStopCasting(false)
        }
    }

    private func failedToConnect(_ error: Error? = nil) {
        let media = mediaSession
        clearRoute()
        let sv = Bundle.main.preferredLocalizations.first?.hasPrefix("sv") == true
        let message = sv ? "Kunde inte ansluta till tv:n." : L10n.castConnectionFailed
        let code = error.map { " (Cast \(($0 as NSError).code))" } ?? ""
        connectionError = message + code
        media?.commandError = connectionError
    }

    func select(_ device: GCKDevice, for media: MediaSession? = nil) {
        guard Defaults[.Experimental.chromecast], connectingName == nil else { return }
        if let media {
            guard media.canControlPlayback, media.item.mediaType == .video else { return }
        }

        clearRoute()
        mediaSession = media
        selectedDeviceID = device.uniqueID
        connectingName = device.friendlyName ?? "Chromecast"
        let id = connectionID
        connectionTask = Task { [weak self] in
            guard let self else { return }

            if let current = sessions.currentCastSession, current.device.uniqueID == device.uniqueID, current.connectionState == .connected {
                connected(current)
                return
            }

            // The Cast SDK rejects a new session until the old connection has fully ended.
            await media?.returnToLocalPlayback()?.value
            guard connectionID == id else { return }
            if sessions.currentSession != nil {
                sessions.endSessionAndStopCasting(false)
                for _ in 0 ..< 50 where sessions.currentSession != nil {
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                }
            }

            guard connectionID == id, Defaults[.Experimental.chromecast] else { return }
            guard sessions.startSession(with: device) else {
                failedToConnect()
                return
            }
            do { try await Task.sleep(for: .seconds(20)) } catch { return }
            guard connectionID == id, connectingName != nil else { return }
            failedToConnect()
            if sessions.currentCastSession?.device.uniqueID == device.uniqueID {
                sessions.endSessionAndStopCasting(false)
            }
        }
    }

    private func connected(_ session: GCKCastSession) {
        guard Defaults[.Experimental.chromecast], selectedDeviceID == session.device.uniqueID else { return }

        connectionTask?.cancel()
        connectionTask = nil
        connectingName = nil
        connectedName = session.device.friendlyName ?? "Chromecast"

        guard let mediaSession, mediaSession.canControlPlayback, mediaSession.item.mediaType == .video,
              (mediaSession.player as? ChromecastMediaPlayer)?.session !== session else { return }

        mediaSession.transfer(to: ChromecastMediaPlayer(session: session))
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didStart session: GCKCastSession) {
        connected(session)
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didResume session: GCKCastSession) {
        guard Defaults[.Experimental.chromecast], selectedDeviceID == session.device.uniqueID else { return }
        if let player = mediaSession?.player as? ChromecastMediaPlayer, player.session === session {
            player.connectionResumed()
        } else if connectingName != nil {
            connected(session)
        }
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didSuspend session: GCKCastSession, with reason: GCKConnectionSuspendReason) {
        guard let player = mediaSession?.player as? ChromecastMediaPlayer, player.session === session else { return }
        player.connectionSuspended()
    }

    func sessionManager(_ sessionManager: GCKSessionManager, willEnd session: GCKCastSession) {
        guard let player = mediaSession?.player as? ChromecastMediaPlayer, player.session === session else { return }
        player.connectionSuspended()
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didEnd session: GCKCastSession, withError error: Error?) {
        guard session.device.uniqueID == selectedDeviceID else { return }
        let media = mediaSession
        clearRoute()
        guard let media, let player = media.player as? ChromecastMediaPlayer, player.session === session else { return }

        player.sessionEnded(receiverStopped: error == nil)
        media.setPlaybackRequestStatus(status: .paused)
        media.returnToLocalPlayback()
        if error != nil { media.commandError = CastFailure.connection.errorDescription }
    }

    func sessionManager(_ sessionManager: GCKSessionManager, didFailToStart session: GCKCastSession, withError error: Error) {
        guard session.device.uniqueID == selectedDeviceID else { return }
        failedToConnect(error)
    }
}
#endif

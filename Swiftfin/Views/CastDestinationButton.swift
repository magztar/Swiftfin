//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

#if os(iOS)
import Defaults
@preconcurrency import GoogleCast
import SwiftUI

struct CastDestinationButton: View {

    @Default(.Experimental.chromecast)
    private var isEnabled

    var body: some View {
        if isEnabled {
            EnabledButton()
        }
    }

    private struct EnabledButton: View {

        @AppTheme
        private var theme
        @State
        private var controller = ChromecastController.shared
        @State
        private var isPresented = false

        var body: some View {
            Button {
                isPresented = true
            } label: {
                if controller.connectingName != nil {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    CastGlyph(connected: controller.connectedName != nil)
                        .foregroundStyle(controller.connectedName == nil ? Color.primary : theme.accentColor)
                }
            }
            .accessibilityLabel(CastText.title)
            .accessibilityValue(controller.connectingName.map(CastText.connecting) ?? controller.connectedName ?? "")
            .accessibilityIdentifier("cast.destination")
            .sheet(isPresented: $isPresented) {
                CastDestinationSheet(controller: controller)
            }
        }
    }
}

/// A screen with signal waves, distinct from the native player's AirPlay triangle.
struct CastGlyph: View {

    let connected: Bool

    var body: some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 1, y: 6))
                path.addLine(to: CGPoint(x: 1, y: 3))
                path.addQuadCurve(to: CGPoint(x: 3, y: 1), control: CGPoint(x: 1, y: 1))
                path.addLine(to: CGPoint(x: 21, y: 1))
                path.addQuadCurve(to: CGPoint(x: 23, y: 3), control: CGPoint(x: 23, y: 1))
                path.addLine(to: CGPoint(x: 23, y: 17))
                path.addQuadCurve(to: CGPoint(x: 21, y: 19), control: CGPoint(x: 23, y: 19))
                path.addLine(to: CGPoint(x: 14, y: 19))
                for radius: CGFloat in [5, 9] {
                    path.move(to: CGPoint(x: 1, y: 19 - radius))
                    path.addArc(center: CGPoint(x: 1, y: 19), radius: radius, startAngle: .degrees(-90), endAngle: .zero, clockwise: false)
                }
            }
            .stroke(style: StrokeStyle(lineWidth: 1.9, lineCap: .round))

            Path { path in
                path.addEllipse(in: CGRect(x: 0, y: 17, width: 3, height: 3))
                if connected {
                    path.move(to: CGPoint(x: 4, y: 4))
                    path.addLine(to: CGPoint(x: 20, y: 4))
                    path.addLine(to: CGPoint(x: 20, y: 16))
                    path.addLine(to: CGPoint(x: 13, y: 16))
                    path.addQuadCurve(to: CGPoint(x: 4, y: 7), control: CGPoint(x: 11, y: 9))
                    path.closeSubpath()
                }
            }
        }
        .frame(width: 24, height: 20)
        .accessibilityHidden(true)
    }
}

/// Without a player this picks a destination for the next video. During playback
/// the same picker transfers the current item, preserving its timeline.
struct CastDestinationSheet: View {

    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.openURL)
    private var openURL

    @State
    private var requestedID: String?
    @State
    private var displayNetworkHelp = false

    let controller: ChromecastController
    var mediaSession: MediaSession? = nil

    private var connectedID: String? {
        guard controller.connectingName == nil, controller.connectedName != nil else { return nil }
        return controller.selectedDeviceID
    }

    private var canSelect: Bool {
        controller.connectingName == nil && (mediaSession?.canControlPlayback ?? true)
    }

    private func select(_ device: GCKDevice) {
        requestedID = device.uniqueID
        if let mediaSession {
            controller.select(device, for: mediaSession)
            if device.uniqueID == connectedID {
                dismiss()
            }
        } else {
            controller.select(device)
        }
    }

    private var discoveryStatus: some View {
        VStack(spacing: 14) {
            if displayNetworkHelp {
                Image(systemName: "wifi")
                    .font(.title)
                    .accessibilityHidden(true)
                Text(CastText.noTV)
                    .font(.headline)
                Text(CastText.networkHelp)
                    .foregroundStyle(.secondary)
                    .font(.subheadline)
                Button(CastText.settings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                .buttonStyle(.bordered)
            } else {
                ProgressView()
                Text(CastText.search)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .task {
            displayNetworkHelp = false
            do { try await Task.sleep(for: .seconds(6)) } catch { return }
            displayNetworkHelp = true
        }
    }

    private func deviceRow(_ device: GCKDevice) -> some View {
        Button {
            select(device)
        } label: {
            HStack(spacing: 16) {
                Image(systemName: "tv")
                    .font(.title3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(device.friendlyName ?? "Chromecast")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    if let model = device.modelName, !model.isEmpty, model != device.friendlyName {
                        Text(model)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(!canSelect)
    }

    var body: some View {
        NavigationStack {
            List {
                if let name = controller.connectingName {
                    HStack(spacing: 14) {
                        ProgressView()
                        Text(CastText.connecting(name))
                    }
                    .accessibilityElement(children: .combine)
                } else if let name = controller.connectedName {
                    Section {
                        Label(name, systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .accessibilityValue(CastText.connected)

                        if mediaSession?.isRemotePlayback == false,
                           let device = controller.devices.first(where: { $0.uniqueID == connectedID }) {
                            Button(CastText.playHere) { select(device) }
                                .disabled(!canSelect)
                        }

                        Button(mediaSession?.isRemotePlayback == true ? CastText.playLocally : CastText.disconnect) {
                            controller.disconnect()
                            dismiss()
                        }
                    } footer: {
                        if mediaSession == nil {
                            Text(CastText.nextVideo)
                        }
                    }
                }

                if let error = controller.connectionError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .accessibilityIdentifier("cast.connection.error")
                }

                if controller.devices.isEmpty, controller.connectingName == nil, controller.connectedName == nil {
                    discoveryStatus
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(controller.devices, id: \.uniqueID) { device in
                        if device.uniqueID != connectedID {
                            deviceRow(device)
                        }
                    }
                }
            }
            .navigationTitle(CastText.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(controller.connectingName == nil ? L10n.done : L10n.cancel) {
                        if controller.connectingName != nil {
                            controller.disconnect()
                        }
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(controller.connectingName != nil)
        .onAppear { controller.startDiscovery() }
        .onDisappear { controller.stopDiscovery() }
        .onChange(of: connectedID) { _, id in
            if let id, id == requestedID {
                dismiss()
            }
        }
    }
}

private enum CastText {

    private static let swedish = Bundle.main.preferredLocalizations.first?.hasPrefix("sv") == true

    static let title = swedish ? "Casta till" : "Cast to"
    static let search = swedish ? "Söker efter enheter…" : "Looking for devices…"
    static let noTV = swedish ? "Ingen tv hittades" : "No TV found"
    static let networkHelp = swedish
        ? "Kontrollera att båda enheterna är på samma wifi och att Swiftfin har åtkomst till Lokalt nätverk i Inställningar."
        : "Connect both devices to the same Wi-Fi and allow Local Network access for Swiftfin in Settings."
    static let settings = swedish ? "Öppna inställningar" : "Open Settings"
    static let connected = swedish ? "Ansluten" : "Connected"
    static let disconnect = swedish ? "Koppla från" : "Disconnect"
    static let playHere = swedish ? "Spela på tv:n" : "Play on TV"
    static let playLocally = swedish ? "Spela på den här enheten" : "Play on this device"
    static let nextVideo = swedish ? "Nästa video spelas på den här tv:n." : "Your next video will play on this TV."

    static func connecting(_ name: String) -> String {
        swedish ? "Ansluter till \(name)…" : "Connecting to \(name)…"
    }
}
#endif

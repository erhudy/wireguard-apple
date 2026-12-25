// SPDX-License-Identifier: MIT
// Copyright © 2018-2023 WireGuard LLC. All Rights Reserved.

import AppIntents

// This file is compiled into both the app and the controls extension. The system needs
// the intent's metadata in both, but only ever runs SetTunnelIntent in the app.

@available(macOS 27.0, *)
struct TunnelEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Tunnel"
    static let defaultQuery = TunnelEntityQuery()

    let id: String

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(id)")
    }
}

@available(macOS 27.0, *)
struct TunnelEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TunnelEntity] {
        // Resolve unknown names too, so that a configured control survives a missing snapshot.
        return identifiers.map { TunnelEntity(id: $0) }
    }

    func suggestedEntities() async throws -> [TunnelEntity] {
        return TunnelControlStore.load().map { TunnelEntity(id: $0.name) }
    }
}

@available(macOS 27.0, *)
struct SelectTunnelIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Select Tunnel"

    @Parameter(title: "Tunnel")
    var tunnel: TunnelEntity?
}

@available(macOS 27.0, *)
struct SetTunnelIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Set WireGuard Tunnel"
    static let isDiscoverable = false
    static var supportedModes: IntentModes { return .background }
    static var allowedExecutionTargets: IntentExecutionTargets { return .main }

    @Parameter(title: "Tunnel")
    var tunnelName: String

    @Parameter(title: "Active")
    var value: Bool

    init() {}

    init(tunnelName: String) {
        self.tunnelName = tunnelName
    }

    func perform() async throws -> some IntentResult {
        try await TunnelControlActions.setTunnel(named: tunnelName, isOn: value)
        return .result()
    }
}

enum TunnelControlError: Error {
    case appNotReady
    case tunnelNotFound
    case failed
}

@available(macOS 27.0, *)
extension TunnelControlError: CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .appNotReady: return "WireGuard is not ready yet."
        case .tunnelNotFound: return "The tunnel no longer exists."
        case .failed: return "The tunnel could not be changed."
        }
    }
}

@MainActor
enum TunnelControlActions {
    typealias Handler = @MainActor (_ tunnelName: String, _ isOn: Bool) async throws -> Void

    // Set by the app once its tunnels are loaded.
    static var handler: Handler?

    static func setTunnel(named tunnelName: String, isOn: Bool) async throws {
        // The system may have just launched the app for this intent, so allow time for loading.
        for _ in 0 ..< 100 where handler == nil {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        guard let handler = handler else { throw TunnelControlError.appNotReady }
        try await handler(tunnelName, isOn)
    }
}

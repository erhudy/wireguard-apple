// SPDX-License-Identifier: MIT
// Copyright © 2018-2023 WireGuard LLC. All Rights Reserved.

import Foundation

struct TunnelControlState: Codable, Equatable {
    let name: String
    let isOn: Bool
}

// The app publishes the tunnel list here, and the controls extension reads it.
// Only names and on/off states are shared, never tunnel configurations.
enum TunnelControlStore {
    static let controlKind = "com.wireguard.macos.control.tunnel-toggle"

    private static let statesKey = "tunnelControlStates"

    private static var defaults: UserDefaults? {
        guard let appGroupId = Bundle.main.object(forInfoDictionaryKey: "com.wireguard.macos.app_group_id") as? String else { return nil }
        return UserDefaults(suiteName: appGroupId)
    }

    static func load() -> [TunnelControlState] {
        guard let data = defaults?.data(forKey: statesKey) else { return [] }
        return (try? JSONDecoder().decode([TunnelControlState].self, from: data)) ?? []
    }

    static func save(_ states: [TunnelControlState]) {
        guard let data = try? JSONEncoder().encode(states) else { return }
        defaults?.set(data, forKey: statesKey)
    }
}

// SPDX-License-Identifier: MIT
// Copyright © 2018-2023 WireGuard LLC. All Rights Reserved.

import AppIntents
import SwiftUI
import WidgetKit

@main
struct WireGuardControlsBundle: WidgetBundle {
    var body: some Widget {
        TunnelToggleControl()
    }
}

struct TunnelToggleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: TunnelControlStore.controlKind, provider: TunnelToggleProvider()) { value in
            ControlWidgetToggle(isOn: value.isOn, action: SetTunnelIntent(tunnelName: value.tunnelName ?? "")) {
                Label(value.tunnelName ?? "WireGuard", systemImage: "lock.shield")
            }
            .disabled(value.tunnelName == nil)
        }
        .displayName("WireGuard Tunnel")
        .description("Turns a WireGuard tunnel on or off.")
        .promptsForUserConfiguration()
    }
}

struct TunnelToggleProvider: AppIntentControlValueProvider {
    struct Value {
        let tunnelName: String?
        let isOn: Bool
    }

    func previewValue(configuration: SelectTunnelIntent) -> Value {
        return Value(tunnelName: configuration.tunnel?.id, isOn: false)
    }

    func currentValue(configuration: SelectTunnelIntent) async throws -> Value {
        guard let tunnelName = configuration.tunnel?.id else {
            return Value(tunnelName: nil, isOn: false)
        }
        let state = TunnelControlStore.load().first { $0.name == tunnelName }
        return Value(tunnelName: tunnelName, isOn: state?.isOn ?? false)
    }
}

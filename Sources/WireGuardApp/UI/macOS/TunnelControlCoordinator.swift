// SPDX-License-Identifier: MIT
// Copyright © 2018-2023 WireGuard LLC. All Rights Reserved.

import Foundation
import WidgetKit

// Connects the Control Center toggles to the tunnels manager: publishes tunnel states
// for the controls to display, and carries out the changes that they request.
class TunnelControlCoordinator {

    private let tunnelsManager: TunnelsManager
    private var observationTokens = [NSKeyValueObservation]()
    private var publishedStates: [TunnelControlState]?

    init(tunnelsManager: TunnelsManager) {
        self.tunnelsManager = tunnelsManager
        tunnelsChanged()
    }

    // Call when tunnels are added, removed, renamed or reordered
    func tunnelsChanged() {
        let tunnels = tunnelsManager.mapTunnels { $0 }
        observationTokens = tunnels.flatMap { tunnel in
            [
                tunnel.observe(\.status) { [weak self] _, _ in self?.publish() },
                tunnel.observe(\.isActivateOnDemandEnabled) { [weak self] _, _ in self?.publish() }
            ]
        }
        publish()
    }

    private func publish() {
        let states = tunnelsManager.mapTunnels { TunnelControlState(name: $0.name, isOn: $0.isOnForControl) }
        guard states != publishedStates else { return }
        publishedStates = states
        TunnelControlStore.save(states)
        if #available(macOS 27.0, *) {
            ControlCenter.shared.reloadControls(ofKind: TunnelControlStore.controlKind)
        }
    }

    @MainActor
    func setTunnel(named tunnelName: String, isOn: Bool) async throws {
        guard let tunnel = tunnelsManager.tunnel(named: tunnelName) else { throw TunnelControlError.tunnelNotFound }
        wg_log(.info, message: "Control Center: Turning \(isOn ? "on" : "off") tunnel '\(tunnel.name)'")

        // Same behaviour as choosing the tunnel in the status menu
        if tunnel.hasOnDemandRules {
            try await setOnDemandEnabled(isOn, on: tunnel)
            if isOn { return }
        }
        if isOn {
            if tunnel.status == .inactive {
                tunnelsManager.startActivation(of: tunnel)
            }
        } else {
            tunnelsManager.startDeactivation(of: tunnel)
        }

        // The control reloads when the intent finishes, so wait for the tunnel to settle
        let goal: TunnelStatus = isOn ? .active : .inactive
        for _ in 0 ..< 100 where tunnel.status != goal {
            try await Task.sleep(nanoseconds: 100_000_000)
            if isOn && tunnel.status == .inactive { throw TunnelControlError.failed }
        }
        guard tunnel.status == goal else { throw TunnelControlError.failed }
    }

    @MainActor
    private func setOnDemandEnabled(_ isEnabled: Bool, on tunnel: TunnelContainer) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            tunnelsManager.setOnDemandEnabled(isEnabled, on: tunnel) { error in
                if let error = error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }
}

private extension TunnelContainer {
    var isOnForControl: Bool {
        return isActivateOnDemandEnabled || (status != .inactive && status != .deactivating)
    }
}

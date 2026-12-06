//
//  NetworkMonitorService.swift
//  NutriLens
//
//  Monitors network reachability using NWPathMonitor for offline-first sync.
//

import Foundation
import Network

public protocol NetworkMonitorProtocol: Sendable {
    var isConnected: Bool { get }
    func statusStream() -> AsyncStream<Bool>
}

public final class NetworkMonitorService: NetworkMonitorProtocol, @unchecked Sendable {
    public static let shared = NetworkMonitorService()

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.nutrilens.network.monitor")
    private let lock = NSLock()
    private var _isConnected: Bool = true
    private var continuations: [UUID: AsyncStream<Bool>.Continuation] = [:]

    public var isConnected: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _isConnected
    }

    public init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let connected = path.status == .satisfied
            self.lock.lock()
            let changed = self._isConnected != connected
            self._isConnected = connected
            let currentContinuations = Array(self.continuations.values)
            self.lock.unlock()

            if changed {
                for cont in currentContinuations {
                    cont.yield(connected)
                }
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }

    public func statusStream() -> AsyncStream<Bool> {
        let id = UUID()
        return AsyncStream { continuation in
            self.lock.lock()
            self.continuations[id] = continuation
            let current = self._isConnected
            self.lock.unlock()

            continuation.yield(current)
            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                self.lock.lock()
                self.continuations.removeValue(forKey: id)
                self.lock.unlock()
            }
        }
    }
}

public final class MockNetworkMonitor: NetworkMonitorProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var _isConnected: Bool
    private var continuations: [UUID: AsyncStream<Bool>.Continuation] = [:]

    public var isConnected: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _isConnected
    }

    public init(isConnected: Bool = true) {
        self._isConnected = isConnected
    }

    public func setConnected(_ connected: Bool) {
        lock.lock()
        _isConnected = connected
        let current = Array(continuations.values)
        lock.unlock()
        for cont in current {
            cont.yield(connected)
        }
    }

    public func statusStream() -> AsyncStream<Bool> {
        let id = UUID()
        return AsyncStream { continuation in
            self.lock.lock()
            self.continuations[id] = continuation
            let current = self._isConnected
            self.lock.unlock()
            continuation.yield(current)
            continuation.onTermination = { [weak self] _ in
                self?.lock.lock()
                self?.continuations.removeValue(forKey: id)
                self?.lock.unlock()
            }
        }
    }
}

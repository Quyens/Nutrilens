//
//  SyncMutationQueue.swift
//  NutriLens
//
//  Persistent, per-user isolated offline mutation queue & tombstone store.
//  Survives app restarts and prevents cross-account data leakage.
//

import Foundation

public final class SyncMutationQueue: @unchecked Sendable {
    private let directoryURL: URL
    private let lock = NSLock()
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(directoryURL: URL? = nil) {
        if let directoryURL {
            self.directoryURL = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.directoryURL = appSupport.appendingPathComponent("NutriLensSync", isDirectory: true)
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        try? FileManager.default.createDirectory(at: self.directoryURL, withIntermediateDirectories: true)
    }

    private func queueFileURL(for userId: UUID) -> URL {
        directoryURL.appendingPathComponent("queue_\(userId.uuidString.lowercased()).json")
    }

    private func checkpointFileURL(for userId: UUID) -> URL {
        directoryURL.appendingPathComponent("checkpoint_\(userId.uuidString.lowercased()).json")
    }

    public func loadMutations(for userId: UUID) -> [PendingSyncMutation] {
        lock.lock()
        defer { lock.unlock() }
        return unsafeLoadMutations(for: userId)
    }

    /// Coalesces mutations by (entityType, recordId) so duplicate writes collapse idempotently.
    public func enqueue(_ mutation: PendingSyncMutation) {
        lock.lock()
        defer { lock.unlock() }

        var list = unsafeLoadMutations(for: mutation.userId)
        if let idx = list.firstIndex(where: { $0.entityType == mutation.entityType && $0.recordId == mutation.recordId }) {
            var existing = list[idx]
            existing.operation = mutation.operation
            existing.payloadJSON = mutation.operation == .delete ? nil : (mutation.payloadJSON ?? existing.payloadJSON)
            existing.clientVersion = max(existing.clientVersion, mutation.clientVersion)
            existing.updatedAt = mutation.updatedAt
            existing.lastError = nil
            list[idx] = existing
        } else {
            list.append(mutation)
        }
        unsafeSaveMutations(list, for: mutation.userId)
    }

    public func markCompleted(mutationId: UUID, userId: UUID) {
        lock.lock()
        defer { lock.unlock() }
        var list = unsafeLoadMutations(for: userId)
        list.removeAll { $0.id == mutationId }
        unsafeSaveMutations(list, for: userId)
    }

    public func markFailed(mutationId: UUID, userId: UUID, errorMessage: String) {
        lock.lock()
        defer { lock.unlock() }
        var list = unsafeLoadMutations(for: userId)
        if let idx = list.firstIndex(where: { $0.id == mutationId }) {
            list[idx].retryCount += 1
            list[idx].lastError = BackendErrorMapper.redactSensitive(errorMessage)
            list[idx].updatedAt = Date()
        }
        unsafeSaveMutations(list, for: userId)
    }

    public func hasPendingMutation(userId: UUID, entityType: SyncEntityType, recordId: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return unsafeLoadMutations(for: userId).contains {
            $0.entityType == entityType && $0.recordId == recordId
        }
    }

    public func clearAll(for userId: UUID) {
        lock.lock()
        defer { lock.unlock() }
        try? FileManager.default.removeItem(at: queueFileURL(for: userId))
        try? FileManager.default.removeItem(at: checkpointFileURL(for: userId))
    }

    public func loadLastSyncedAt(for userId: UUID) -> Date? {
        lock.lock()
        defer { lock.unlock() }
        let url = checkpointFileURL(for: userId)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(Date.self, from: data)
    }

    public func saveLastSyncedAt(_ date: Date, for userId: UUID) {
        lock.lock()
        defer { lock.unlock() }
        if let data = try? encoder.encode(date) {
            try? data.write(to: checkpointFileURL(for: userId), options: .atomic)
        }
    }

    private func unsafeLoadMutations(for userId: UUID) -> [PendingSyncMutation] {
        let url = queueFileURL(for: userId)
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? decoder.decode([PendingSyncMutation].self, from: data)) ?? []
    }

    private func unsafeSaveMutations(_ mutations: [PendingSyncMutation], for userId: UUID) {
        let url = queueFileURL(for: userId)
        if let data = try? encoder.encode(mutations) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

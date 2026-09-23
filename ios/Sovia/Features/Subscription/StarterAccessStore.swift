import Foundation
import Security

protocol StarterAccessStore {
    func isCompleted() throws -> Bool
    func markCompleted() throws
}

struct KeychainStarterAccessStore: StarterAccessStore {
    private let service = "com.echoversa.sovia.access"
    private let account = "starter-experience-v1"

    func isCompleted() throws -> Bool {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            return (result as? Data) == Data("completed".utf8)
        case errSecItemNotFound:
            return false
        default:
            throw KeychainError(status: status)
        }
    }

    func markCompleted() throws {
        let value = Data("completed".utf8)
        let updateStatus = SecItemUpdate(
            baseQuery as CFDictionary,
            [kSecValueData as String: value] as CFDictionary
        )

        switch updateStatus {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            var item = baseQuery
            item[kSecValueData as String] = value
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            let addStatus = SecItemAdd(item as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError(status: addStatus) }
        default:
            throw KeychainError(status: updateStatus)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
        ]
    }
}

private struct KeychainError: LocalizedError {
    let status: OSStatus

    var errorDescription: String? {
        SecCopyErrorMessageString(status, nil) as String?
            ?? String(localized: "Sovia couldn't update access on this device.")
    }
}

final class InMemoryStarterAccessStore: StarterAccessStore {
    var completed: Bool
    var error: Error?

    init(completed: Bool = false, error: Error? = nil) {
        self.completed = completed
        self.error = error
    }

    func isCompleted() throws -> Bool {
        if let error { throw error }
        return completed
    }

    func markCompleted() throws {
        if let error { throw error }
        completed = true
    }
}

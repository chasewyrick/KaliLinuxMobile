import Foundation
import Security

/// Minimal Keychain wrapper used for the saved server profiles (including
/// access tokens). Data stays on this device and is never synced to iCloud.
enum KeychainStore {
    static let service = "com.chasewyrick.kalilinuxmobile"
    static let profilesAccount = "server-profiles"

    static func save(_ data: Data, account: String = profilesAccount) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery.merge(attributes) { _, new in new }
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainStoreError(status: addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw KeychainStoreError(status: updateStatus)
        }
    }

    static func load(account: String = profilesAccount) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainStoreError(status: status)
        }
        return item as? Data
    }

    static func delete(account: String = profilesAccount) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainStoreError(status: status)
        }
    }
}

struct KeychainStoreError: LocalizedError {
    let status: OSStatus

    var errorDescription: String? {
        "Keychain error \(status)"
    }
}

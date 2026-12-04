//
//  AccountStore.swift
//  账户存储。离线登录按 MC 规则生成 UUID：MD5("OfflinePlayer:<name>") 后置 v3 版本位。
//  微软 / 外置登录的 token 体系依赖 fclcore（阶段 5 接入 JVM 后可用），这里只落本地账户信息。
//

import CryptoKit
import Foundation

struct GameAccount: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case offline = "离线"
        case microsoft = "微软"
        case authlib = "外置"
    }

    var id = UUID()
    var kind: Kind
    var name: String
    /// 离线账号的 UUID（MC 规则）；微软账号是 profile id
    var playerUUID: String
    var serverURL: String?

    var shortUUID: String { String(playerUUID.prefix(8)) }
}

@MainActor
final class AccountStore: ObservableObject {
    @Published private(set) var accounts: [GameAccount] = []
    @Published var selectedID: UUID?

    private let key = "fcl.accounts.v1"
    private let selKey = "fcl.accounts.selected"

    init() { load() }

    var selected: GameAccount? {
        accounts.first { $0.id == selectedID }
    }

    // MARK: 离线登录

    @discardableResult
    func addOffline(name: String) -> GameAccount {
        let uuid = AccountStore.offlineUUID(name: name)
        let acc = GameAccount(kind: .offline, name: name, playerUUID: uuid)
        accounts.append(acc)
        if selectedID == nil { selectedID = acc.id }
        save()
        return acc
    }

    func addAuthlib(name: String, server: String, uuid: String) {
        let acc = GameAccount(kind: .authlib, name: name, playerUUID: uuid, serverURL: server)
        accounts.append(acc)
        if selectedID == nil { selectedID = acc.id }
        save()
    }

    func remove(_ acc: GameAccount) {
        accounts.removeAll { $0.id == acc.id }
        if selectedID == acc.id { selectedID = accounts.first?.id }
        save()
    }

    // MARK: MC 离线 UUID

    /// UUID.nameUUIDFromBytes(("OfflinePlayer:" + name).getBytes(UTF_8)) 的等价实现
    static func offlineUUID(name: String) -> String {
        let data = Data("OfflinePlayer:\(name)".utf8)
        var bytes = Array(Insecure.MD5.hash(data: data))
        bytes[6] = (bytes[6] & 0x0F) | 0x30   // version 3
        bytes[8] = (bytes[8] & 0x3F) | 0x80   // variant
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        let p = Array(hex)
        return String(p[0..<8]) + "-" + String(p[8..<12]) + "-" + String(p[12..<16])
            + "-" + String(p[16..<20]) + "-" + String(p[20..<32])
    }

    // MARK: 持久化

    private func save() {
        if let data = try? JSONEncoder().encode(accounts) {
            UserDefaults.standard.set(data, forKey: key)
        }
        UserDefaults.standard.set(selectedID?.uuidString, forKey: selKey)
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([GameAccount].self, from: data) {
            accounts = list
        }
        if let s = UserDefaults.standard.string(forKey: selKey) {
            selectedID = UUID(uuidString: s)
        }
        if selectedID == nil { selectedID = accounts.first?.id }
    }
}

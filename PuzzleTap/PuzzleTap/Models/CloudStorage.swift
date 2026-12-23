import Foundation

protocol CloudStorage: AnyObject {
    var dictionaryRepresentation: [String: Any] { get }
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
}

extension NSUbiquitousKeyValueStore: CloudStorage {}

import CoreServices
import Foundation

public enum AppleDictionary: String, CaseIterable, Sendable {
    case newOxfordAmerican = "com.apple.dictionary.NOAD"
    case oxfordChinese = "com.apple.dictionary.zh_CN-en.OCD"

    public var displayName: String {
        switch self {
        case .newOxfordAmerican: return "New Oxford American Dictionary"
        case .oxfordChinese: return "Oxford Chinese Dictionary (Simplified Chinese - English)"
        }
    }
}

public protocol DictionaryRecordSource: Sendable {
    /// XHTML for each matching entry, or nil when the dictionary cannot be reached.
    func markup(for term: String, in dictionary: AppleDictionary) -> [String]?
    func plainText(for term: String) -> String?
}

/// Uses undocumented Dictionary Services calls. See docs/adr/0001-private-dictionary-services.md.
public struct SystemDictionarySource: DictionaryRecordSource {
    private typealias CopyDictionaries = @convention(c) () -> Unmanaged<CFSet>?
    private typealias GetIdentifier = @convention(c) (AnyObject) -> Unmanaged<CFString>?
    private typealias CopyRecords =
        @convention(c) (AnyObject, CFString, UnsafeRawPointer?, UnsafeRawPointer?) -> Unmanaged<CFArray>?
    private typealias CopyData = @convention(c) (AnyObject, Int) -> Unmanaged<CFString>?

    private static let xhtmlVersion = 0

    public init() {}

    public func markup(for term: String, in dictionary: AppleDictionary) -> [String]? {
        guard let reference = Self.reference(to: dictionary),
              let copyRecords = Self.symbol("DCSCopyRecordsForSearchString", as: CopyRecords.self),
              let copyData = Self.symbol("DCSRecordCopyData", as: CopyData.self) else {
            return nil
        }
        let records = copyRecords(reference, term as CFString, nil, nil)?.takeRetainedValue() as [AnyObject]?
        var seen = Set<String>()
        return (records ?? [])
            .compactMap { copyData($0, Self.xhtmlVersion)?.takeRetainedValue() as String? }
            .filter { seen.insert($0).inserted }
    }

    public func plainText(for term: String) -> String? {
        let string = term as CFString
        let range = CFRange(location: 0, length: CFStringGetLength(string))
        return (DCSCopyTextDefinition(nil, string, range)?.takeRetainedValue() as String?)?.nilIfBlank
    }

    private static func reference(to dictionary: AppleDictionary) -> AnyObject? {
        guard let copyDictionaries = symbol("DCSCopyAvailableDictionaries", as: CopyDictionaries.self),
              let identifier = symbol("DCSDictionaryGetIdentifier", as: GetIdentifier.self),
              let available = copyDictionaries()?.takeRetainedValue() as NSSet? else {
            return nil
        }
        return available.allObjects
            .map { $0 as AnyObject }
            .first { identifier($0)?.takeUnretainedValue() as String? == dictionary.rawValue }
    }

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        let path = "/System/Library/Frameworks/CoreServices.framework/CoreServices"
        guard let pointer = dlsym(dlopen(path, RTLD_NOW), name) else { return nil }
        return unsafeBitCast(pointer, to: T.self)
    }
}

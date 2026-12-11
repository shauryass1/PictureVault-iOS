import Foundation



nonisolated public struct StoredImageFile: Sendable, Equatable{
    public let storageKey: String
    public let byteCount: Int64

    public init(storageKey:String, byteCount:Int64){
        self.storageKey = storageKey
        self.byteCount = byteCount

    }
}

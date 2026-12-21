internal import AemiJSON
public import Foundation

/// Size-bounded UTF-8 JSON wire codec for Sunset extension frames, powered by `AemiJSON` with duplicate-key refusal.
public enum SunsetExtensionCodec {
    private static func makeEncoder() -> AemiJSON.JSONEncoder {
        var encoder = AemiJSON.JSONEncoder()
        encoder.options.keyOrder = .sorted
        return encoder
    }

    private static func makeDecoder() -> AemiJSON.JSONDecoder {
        var decoder = AemiJSON.JSONDecoder()
        decoder.options = JSONParseOptions(duplicateKeys: .throwError)
        return decoder
    }

    public static func encode<T: Encodable>(_ value: T) throws -> NSData {
        let data = try makeEncoder().encode(value)
        guard data.count <= SunsetExtensionLimits.maxControlFrameBytes else {
            throw NSError(
                domain: "studio.aemi.sunset.extension",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Wire frame exceeds limit (\(data.count) > \(SunsetExtensionLimits.maxControlFrameBytes))"
                ]
            )
        }
        return data as NSData
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: NSData) throws -> T {
        guard data.length <= SunsetExtensionLimits.maxControlFrameBytes else {
            throw NSError(
                domain: "studio.aemi.sunset.extension",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Incoming frame exceeds limit (\(data.length) > \(SunsetExtensionLimits.maxControlFrameBytes))"
                ]
            )
        }
        return try makeDecoder().decode(type, from: data as Data)
    }

    /// Validates that persisted `PaneDescriptor.state` fits strict key-count and byte-size bounds.
    public static func validatePaneState(_ state: [String: String]) -> Bool {
        guard state.count <= SunsetExtensionLimits.maxPaneStateKeys else { return false }
        guard let encoded = try? makeEncoder().encode(state) else { return false }
        return encoded.count <= SunsetExtensionLimits.maxPaneStateBytes
    }
}

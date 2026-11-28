import CoreImage
@preconcurrency import ScreenCaptureKit
import Synchronization

/// What the person picked in macOS's picker, captured: its last complete frame kept, at most 1920 wide and 30 a second,
/// handed to the page as a tab's frames are.
final class ScreenStream: NSObject, SCStreamOutput, SCStreamDelegate, Sendable {
    /// A frame ScreenCaptureKit delivered: a buffer it no longer writes, handed from its queue to the page's requests.
    private struct Frame: @unchecked Sendable { let pixels: CVPixelBuffer }

    private struct State {
        var latest: Frame?
        var fresh = false
        var ended = false
        var stream: SCStream?
    }

    /// Written by ScreenCaptureKit's queue, read by the page's frame requests.
    private let state = Mutex(State())
    private static let images = CIContext()
    private static let widest = 1920.0

    /// Starts capturing `filter`; false when the capture could not start.
    @MainActor func start(_ filter: SCContentFilter) async -> Bool {
        let configuration = SCStreamConfiguration()
        let scale = Double(filter.pointPixelScale)
        let width = filter.contentRect.width * scale
        let height = filter.contentRect.height * scale
        let shrink = min(1, Self.widest / max(width, 1))
        configuration.width = max(2, Int(width * shrink))
        configuration.height = max(2, Int(height * shrink))
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.showsCursor = true
        let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
        do {
            try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: nil)  // ScreenCaptureKit's own queue
            try await stream.startCapture()
        } catch {
            return false
        }
        state.withLock { $0.stream = stream }
        return true
    }

    /// Whether it still captures.
    var isRunning: Bool {
        state.withLock { !$0.ended }
    }

    /// The newest frame not given yet; nil when nothing changed since the last one.
    func nextImage() -> CGImage? {
        let buffer: CVPixelBuffer? = state.withLock { state in
            guard state.fresh else { return nil }
            state.fresh = false
            return state.latest?.pixels
        }
        guard let buffer else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
        return Self.images.createCGImage(image, from: image.extent)
    }

    func stop() {
        let stream: SCStream? = state.withLock { state in
            state.ended = true
            defer { state.stream = nil }
            return state.stream
        }
        stream?.stopCapture { _ in }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, buffer.isValid, let pixels = buffer.imageBuffer, Self.isComplete(buffer) else { return }
        let frame = Frame(pixels: pixels)
        state.withLock { state in
            state.latest = frame
            state.fresh = true
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        state.withLock { $0.ended = true }
    }

    /// A frame with new pixels (an idle or a blank one carries none).
    private static func isComplete(_ buffer: CMSampleBuffer) -> Bool {
        guard
            let attachments = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
            let raw = attachments.first?[.status] as? Int
        else { return false }
        return SCFrameStatus(rawValue: raw) == .complete
    }
}

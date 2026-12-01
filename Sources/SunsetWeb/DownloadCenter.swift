internal import AemiJSON
internal import AppKit
package import Foundation
package import Observation
package import SunsetRuntime
package import SunsetStorage
package import WebKit

/// The app's downloads: the list, kept as sealed records of the state database; each download's name and place decided (approval for risky kinds,
/// a free name, the partial file), its progress followed, the file renamed, marked as downloaded (quarantine) and announced when it finishes.
@MainActor @Observable
package final class DownloadCenter: NSObject {
    /// Where its tasks run, the clock it waits on, the time it reads; `.live` unless a test sets another.
    @ObservationIgnored package var runtime = Runtime.live

    package static let shared = DownloadCenter()

    /// Latest first.
    package internal(set) var items: [DownloadItem] = []
    /// How many downloads have finished since launch: the downloads button shows a check when it goes up (n137).
    package internal(set) var finishedCount = 0
    @ObservationIgnored package var settings = DownloadSettings()
    /// Where the list is kept; nil: not kept (tests).
    @ObservationIgnored package var table: SealedTable? {
        didSet {
            load()
        }
    }
    /// Asked before a risky kind is saved: its name and the page it comes from.
    @ObservationIgnored package var approve: (String, URL?) async -> Bool = { _, _ in true }
    /// Asked for the place of a file when the settings say to ask; nil: the download is given up.
    @ObservationIgnored package var choose: (String) async -> URL? = { _ in nil }
    /// Opens a finished download: in Sunset what it opens (the app says), else with the Mac's app for it.
    @ObservationIgnored package var open: @MainActor (URL) -> Void = { NSWorkspace.shared.open($0) }
    @ObservationIgnored package var onFinished: (DownloadItem) -> Void = { _ in }
    /// A page that is never shown, for resuming (WebKit resumes through a web view).
    @ObservationIgnored private lazy var resumer = WKWebView(frame: .zero)

    package var running: [DownloadItem] {
        items.filter { $0.state == .running }
    }
    package var latest: DownloadItem? {
        items.first
    }

    /// The whole progress of what runs, from 0 to 1 (nil when nothing runs or no size is known).
    package var progress: Double? {
        let known = running.compactMap { item in item.expected.map { (item.received, $0) } }
        let total = known.reduce(Int64(0)) { $0 + $1.1 }
        guard total > 0 else { return running.isEmpty ? nil : 0 }
        return Double(known.reduce(Int64(0)) { $0 + $1.0 }) / Double(total)
    }

    // MARK: Starting

    /// A navigation became a download: it is followed from here. `isPrivate`: from a private page: listed until Sunset quits,
    /// never written to the list's file (the file itself is saved). `folder`, `asks`: its page's profile's, else the settings'.
    package func adopt(
        _ download: WKDownload,
        origin: URL?,
        isPrivate: Bool = false,
        folder: URL? = nil,
        asks: Bool? = nil
    ) {
        let item = DownloadItem(source: download.originalRequest?.url, origin: origin, name: "download")
        item.isPrivate = isPrivate
        item.folder = folder
        item.asks = asks
        item.download = download
        items.insert(item, at: 0)
        download.delegate = self
        follow(item, download)
        save()
    }

    private func follow(_ item: DownloadItem, _ download: WKDownload) {
        item.observation = download.progress.observe(\.completedUnitCount, options: [.new]) {
            [weak item, runtime] progress, _ in
            let done = progress.completedUnitCount
            let total = progress.totalUnitCount
            runtime.task { @MainActor in
                item?.received = done
                item?.expected = total > 0 ? total : nil
            }
        }
    }

    func item(for download: WKDownload) -> DownloadItem? {
        items.first { $0.download === download }
    }

    // MARK: Acting

    /// Stop: the download is cut, with what resumes it.
    package func stop(_ item: DownloadItem) {
        guard item.state == .running, let download = item.download else { return }
        download.cancel { [weak self, runtime] data in
            runtime.task { @MainActor in
                item.resumeData = data
                item.state = data == nil ? .failed : .paused
                // The server cannot resume: the partial file is of no use.
                if data == nil, let partial = item.partial { try? FileManager.default.removeItem(at: partial) }
                if data == nil { item.failure = "Stopped; this server cannot resume it" }
                self?.save()
            }
        }
    }

    package func resume(_ item: DownloadItem) {
        guard let data = item.resumeData else { return }
        resumer.resumeDownload(fromResumeData: data) { [weak self] download in
            MainActor.assumeIsolated {
                guard let self else { return }
                item.resumeData = nil
                item.state = .running
                item.failure = nil
                item.download = download
                download.delegate = self
                self.follow(item, download)
                self.save()
            }
        }
    }

    /// Out of the list; a file not finished goes with it.
    package func remove(_ item: DownloadItem) {
        if item.state != .finished, let partial = item.partial { try? FileManager.default.removeItem(at: partial) }
        item.download?.cancel()
        items.removeAll { $0 === item }
        save()
    }

    /// Clear: the finished, failed and paused ones go from the list (their files stay; a partial file goes).
    package func clear() {
        for item in items where item.state != .running { remove(item) }
    }

    /// The app is quitting: what runs is cut with what resumes it (waiting up to two seconds for WebKit), the list is kept as the settings say.
    package func finish() {
        let cutting = running
        var left = cutting.count
        for item in cutting {
            item.download?
                .cancel { data in
                    MainActor.assumeIsolated {
                        item.resumeData = data
                        item.state = data == nil ? .failed : .paused
                        left -= 1
                    }
                }
        }
        // At most two seconds of the run loop for the downloads to give their resume data: a deadline on the monotonic
        // clock, not the wall clock (which may jump).
        let limit = runtime.uptime() + .seconds(2)
        while left > 0, runtime.uptime() < limit {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        if settings.keep == .untilQuit { items.removeAll { $0.state == .finished } }
        save()
    }

    // MARK: Keeping

    /// Keeps the list as it is now: one record per download, in the list's order. A private page's are never kept.
    func save() {
        guard let table else { return }
        var encoder = AemiJSON.JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let records = items.filter { !$0.isPrivate }.map(\.record)
        table.transaction {
            table.removeAll()
            for (index, record) in records.enumerated() {
                guard let data = try? encoder.encode(record) else { continue }
                table.put(record.id.uuidString, payload: data, sort: Double(records.count - index))
            }
        }
    }

    private func load() {
        items = []
        guard let table else { return }
        var decoder = AemiJSON.JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        adopt(table.all().rows.compactMap { try? decoder.decode(DownloadItem.Record.self, from: $0.payload) })
    }

    /// Lists what was kept, without the finished downloads the setting no longer keeps.
    private func adopt(_ records: [DownloadItem.Record]) {
        let now = runtime.now()
        items = records.map(DownloadItem.init)
            .filter { item in
                guard item.state == .finished, let finished = item.finished else { return true }
                return settings.keeps(finishedAt: finished, now: now)
            }
    }

    /// Takes in the list of the file of before the database (`downloads.json`) when nothing is listed yet; says how many it
    /// held, or nil when there is none.
    package func importLegacy(at path: String) -> Int? {
        guard let data = FileManager.default.contents(atPath: path) else { return nil }
        var decoder = AemiJSON.JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let records = try? decoder.decode([DownloadItem.Record].self, from: data) else { return nil }
        if items.isEmpty {
            adopt(records)
            save()
        }
        return records.count
    }

    /// Lists a download as given (tests, and what is read back).
    func insert(_ item: DownloadItem) {
        items.insert(item, at: 0)
        save()
    }
}

import CoreServices
import Foundation

/// Reports folders that were created or renamed under the watched locations.
final class Watcher {
    private var stream: FSEventStreamRef?
    private let onFolder: (URL) -> Void

    init(onFolder: @escaping (URL) -> Void) {
        self.onFolder = onFolder
    }

    deinit { stop() }

    func start(paths: [String]) {
        stop()
        guard !paths.isEmpty else { return }

        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)

        let callback: FSEventStreamCallback = { _, info, count, eventPaths, eventFlags, _ in
            guard let info else { return }
            let watcher = Unmanaged<Watcher>.fromOpaque(info).takeUnretainedValue()
            guard let paths = Unmanaged<CFArray>.fromOpaque(eventPaths).takeUnretainedValue() as? [String] else { return }
            for index in 0..<min(count, paths.count) {
                let flags = Int(eventFlags[index])
                let isFolder = flags & kFSEventStreamEventFlagItemIsDir != 0
                let isNew = flags & (kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRenamed) != 0
                if isFolder && isNew {
                    watcher.onFolder(URL(fileURLWithPath: paths[index], isDirectory: true))
                }
            }
        }

        let flags = UInt32(kFSEventStreamCreateFlagFileEvents
            | kFSEventStreamCreateFlagUseCFTypes
            | kFSEventStreamCreateFlagIgnoreSelf)
        guard let created = FSEventStreamCreate(
            nil, callback, &context, paths as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 1.0, flags)
        else { return }

        FSEventStreamSetDispatchQueue(created, DispatchQueue.main)
        FSEventStreamStart(created)
        stream = created
    }

    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}

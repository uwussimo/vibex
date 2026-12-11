import CoreServices
import Foundation

/// Watches a folder tree with FSEvents and calls `onChange` on the main actor, coalesced so a build
/// writing thousands of files triggers one refresh rather than thousands.
///
/// Events arrive on a background queue: bridging and filtering a build's batches of thousands of
/// paths used to run on the main thread, once per watcher, and several watch the same project.
final class FileWatcher {
    private var stream: FSEventStreamRef?
    private let box: Box

    /// Paths under `.git` that matter: the index (staging), HEAD (branch switches) and refs (commits).
    nonisolated private static let gitSignals = ["/.git/index", "/.git/HEAD", "/.git/refs/", "/.git/MERGE_HEAD"]
    nonisolated private static let queue = DispatchQueue(label: "com.yusuf.vibex.filewatcher", qos: .utility)

    /// Shared with the stream, which retains it for as long as it lives. `onChange` and
    /// `isStopped` are only touched on the main actor.
    nonisolated private final class Box: @unchecked Sendable {
        let onChange: @MainActor () -> Void
        var isStopped = false
        init(_ onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
    }

    init(path: String, latency: TimeInterval = 0.3, onChange: @escaping @MainActor () -> Void) {
        box = Box(onChange)
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(box).toOpaque(),
            retain: Self.retainBox,
            release: Self.releaseBox,
            copyDescription: nil
        )
        stream = FSEventStreamCreate(
            nil, Self.callback, &context, [path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagNoDefer | kFSEventStreamCreateFlagFileEvents)
        )
        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, Self.queue)
        FSEventStreamStart(stream)
    }

    // Declared nonisolated: formed inside the (main-actor) initializer, these closures would be
    // main-actor-isolated and trap when FSEvents calls them on its own queue.
    nonisolated private static let callback: FSEventStreamCallback = { _, info, count, paths, _, _ in
        guard let info else { return }
        let box = Unmanaged<Box>.fromOpaque(info).takeUnretainedValue()
        let list = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
        guard isRelevant(list.prefix(count)) else { return }
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard !box.isStopped else { return }
                box.onChange()
            }
        }
    }

    nonisolated private static let retainBox: CFAllocatorRetainCallBack = { info in
        guard let info else { return nil }
        _ = Unmanaged<AnyObject>.fromOpaque(info).retain()
        return info
    }

    nonisolated private static let releaseBox: CFAllocatorReleaseCallBack = { info in
        guard let info else { return }
        Unmanaged<AnyObject>.fromOpaque(info).release()
    }

    /// Object writes, logs and lock files inside .git change nothing a sidebar shows.
    nonisolated static func isRelevant(_ paths: some Sequence<String>) -> Bool {
        paths.contains { path in
            guard path.contains("/.git/") || path.hasSuffix("/.git") else { return true }
            return gitSignals.contains { path.contains($0) }
        }
    }

    func stop() {
        box.isStopped = true
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    /// Stopping also mutes a delivery already on its way to the main queue.
    isolated deinit { stop() }
}

import Foundation

/// Stream framing is independent of read boundaries. Drop partial, empty
/// and oversize requests without handing a prefix to a command parser.
struct LocalLines {
    private var pending = Data()
    mutating func next(_ fd: Int32, limit: Int = 1 << 20, allowEmpty: Bool = false) -> Data? {
        var chunk = [UInt8](repeating: 0, count: 8192)
        var line = Data()
        while true {
            if pending.isEmpty {
                let n = read(fd, &chunk, chunk.count)
                if n < 0 && errno == EINTR { continue }
                guard n > 0 else { return nil }
                pending.append(contentsOf: chunk.prefix(n))
            }
            let part = pending.prefix { $0 != 10 }
            guard line.count + part.count <= limit else { return nil }
            line.append(part)
            if part.count < pending.count {
                pending.removeFirst(part.count + 1)
                return !line.isEmpty || allowEmpty ? line : nil
            }
            pending.removeAll(keepingCapacity: true)
        }
    }

    static func send(_ data: Data, to fd: Int32) -> Bool {
        let frame = data + [10]
        return frame.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let n = Darwin.write(fd, bytes.baseAddress! + offset, bytes.count - offset)
                if n < 0 && errno == EINTR { continue }
                guard n > 0 else { return false }
                offset += n
            }
            return true
        }
    }
}

enum LocalSocketServer {
    enum Failure: Error { case directory, address, occupied, unavailable, permissions }

    static func connected(_ fd: Int32) -> Bool {
        // Darwin reports a stream hangup with read interest. Queued input alone is valid.
        var connection = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        return poll(&connection, 1, 0) >= 0 && (connection.revents & Int16(POLLHUP | POLLERR | POLLNVAL)) == 0
    }

    static func privateDirectory(_ path: String) throws {
        var info = stat()
        guard (mkdir(path, 0o700) == 0 || errno == EEXIST),
              lstat(path, &info) == 0, info.st_uid == geteuid(),
              info.st_mode & S_IFMT == S_IFDIR, info.st_mode & 0o7777 == 0o700 else { throw Failure.directory }
    }

    private static func address(_ path: String, _ work: (UnsafePointer<sockaddr>, socklen_t) -> Int32) throws -> Int32 {
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        addr.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        guard !path.utf8.contains(0), path.utf8.count < MemoryLayout.size(ofValue: addr.sun_path) else {
            throw Failure.address
        }
        withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: path.utf8) }
        return withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { work($0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
    }

    private static func sameUser(_ uid: uid_t, path: String) -> Bool {
        var observed = uid
        #if WIELD_TEST_HOOKS
        // Inject a mismatched observation only. Never turn a foreign
        // credential into a local one, even in the verifier.
        if Headless.isOn && FileManager.default.fileExists(atPath: path + ".foreign") {
            observed = geteuid() ^ 1
        }
        #endif
        return observed == geteuid()
    }

    private static func configure(_ fd: Int32, path: String) -> Bool {
        var uid: uid_t = 0
        var gid: gid_t = 0
        var on: Int32 = 1
        var timeout = timeval(tv_sec: 600, tv_usec: 0)
        return getpeereid(fd, &uid, &gid) == 0 && sameUser(uid, path: path)
            && fcntl(fd, F_SETFD, FD_CLOEXEC) == 0
            && setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout.size(ofValue: on))) == 0
            && setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout))) == 0
            && setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout))) == 0
    }

    /// Never replace a live listener, even a same-user one. Refusal is
    /// evidence of a stale socket only for the exact inode we inspected.
    private static func connect(_ path: String, probing: Bool) throws -> Int32? {
        var info = stat()
        if lstat(path, &info) != 0 {
            if probing && errno == ENOENT { return nil }
            throw Failure.unavailable
        }
        guard info.st_mode & S_IFMT == S_IFSOCK, sameUser(info.st_uid, path: path), info.st_nlink == 1,
              probing || info.st_mode & 0o7777 == 0o600 else { throw Failure.permissions }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw Failure.unavailable }
        var keep = false
        defer { if !keep { close(fd) } }
        guard fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else { throw Failure.unavailable }
        if try address(path, { Darwin.connect(fd, $0, $1) }) != 0 {
            var current = stat()
            guard probing, errno == ECONNREFUSED, lstat(path, &current) == 0,
                  current.st_dev == info.st_dev, current.st_ino == info.st_ino,
                  current.st_uid == geteuid(), unlink(path) == 0 else { throw Failure.unavailable }
            return nil
        }
        guard configure(fd, path: path) else { throw Failure.permissions }
        guard !probing else { throw Failure.occupied }
        guard fcntl(fd, F_SETFL, 0) == 0 else { throw Failure.unavailable }
        keep = true
        return fd
    }

    static func client(_ path: String) throws -> Int32 {
        guard let fd = try connect(path, probing: false) else { throw Failure.unavailable }
        return fd
    }

    static func start(_ path: String, serve: @escaping @Sendable (Int32) -> Void) throws {
        try privateDirectory((path as NSString).deletingLastPathComponent)
        _ = try connect(path, probing: true)
        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        guard listener >= 0 else { throw Failure.unavailable }
        do {
            guard fcntl(listener, F_SETFD, FD_CLOEXEC) == 0,
                  try address(path, { bind(listener, $0, $1) }) == 0 else { throw Failure.address }
            guard chmod(path, 0o600) == 0, listen(listener, 8) == 0 else {
                unlink(path)
                throw Failure.permissions
            }
        } catch {
            close(listener)
            throw error
        }

        Thread.detachNewThread {
            let slots = DispatchSemaphore(value: 16)
            while true {
                let fd = accept(listener, nil, nil)
                if fd < 0 {
                    if errno == EINTR { continue }
                    close(listener)
                    return
                }
                guard configure(fd, path: path), slots.wait(timeout: .now()) == .success else { close(fd); continue }
                Thread.detachNewThread {
                    defer { close(fd); slots.signal() }
                    serve(fd)
                }
            }
        }
    }
}

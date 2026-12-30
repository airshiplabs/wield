import Foundation

/// Avoid following links or replacing a file edited since we read it.
enum AgentFile {
    enum Failure: Error { case unsafe, io, changed }
    static let limit = 1 << 20

    static func directory(_ url: URL, privateOnly: Bool = true, create: Bool = false) throws {
        if create, mkdir(url.path, 0o700) != 0 && errno != EEXIST { throw Failure.io }
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_uid == geteuid(), info.st_mode & S_IFMT == S_IFDIR,
              privateOnly ? info.st_mode & 0o7777 == 0o700 : info.st_mode & 0o022 == 0 else {
            throw Failure.unsafe
        }
    }

    static func read(_ url: URL, privateOnly: Bool = true) throws -> Data? {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if fd == -1 && errno == ENOENT { return nil }
        guard fd >= 0 else { throw Failure.io }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_uid == geteuid(), info.st_nlink == 1,
              info.st_mode & S_IFMT == S_IFREG, info.st_mode & 0o022 == 0,
              !privateOnly || info.st_mode & 0o7777 == 0o600, info.st_size <= limit else { throw Failure.unsafe }
        let data = try handle.read(upToCount: limit + 1) ?? Data()
        guard data.count == info.st_size else { throw Failure.changed }
        return data
    }

    static func write(_ data: Data, to url: URL, replacing old: Data?, privateOnly: Bool = true) throws {
        guard data.count <= limit else { throw Failure.unsafe }
        let temp = url.deletingLastPathComponent().appendingPathComponent("." + UUID().uuidString)
        let fd = open(temp.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw Failure.io }
        defer { unlink(temp.path) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        _ = try MCPPrivateFile.checked(fd)
        try handle.write(contentsOf: data)
        try handle.synchronize()
        try handle.close()
        guard try read(url, privateOnly: privateOnly) == old,
              renamex_np(temp.path, url.path, old == nil ? UInt32(RENAME_EXCL) : 0) == 0 else {
            throw Failure.changed
        }
    }
}

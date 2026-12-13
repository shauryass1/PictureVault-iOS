import Foundation
import CryptoKit
import Testing
@testable import PictureVault

struct FileHasherTests {

    // MARK: - Test Helpers

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "FileHasherTests-\(UUID().uuidString)",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        return directory
    }

    private func makeFile(
        named name: String,
        data: Data,
        in directory: URL
    ) throws -> URL {
        let url = directory.appendingPathComponent(name)

        try data.write(to: url)

        return url
    }

    // MARK: - Hash Tests

    @Test
    func hashMatchesKnownValue() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let fileURL = try makeFile(
            named: "known.txt",
            data: Data("abc".utf8),
            in: directory
        )

        let hash = try await FileHasher.sha256(for: fileURL)

        let expectedHash =
            "ba7816bf8f01cfea414140de5dae2223" +
            "b00361a396177a9cb410ff61f20015ad"

        #expect(hash == expectedHash)
        #expect(hash.count == 64)
    }

    @Test
    func identicalFilesProduceSameHash() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let data = Data("PictureVault".utf8)

        let firstURL = try makeFile(
            named: "original.txt",
            data: data,
            in: directory
        )

        let secondURL = try makeFile(
            named: "copy.txt",
            data: data,
            in: directory
        )

        let firstHash = try await FileHasher.sha256(for: firstURL)
        let secondHash = try await FileHasher.sha256(for: secondURL)

        #expect(firstHash == secondHash)
    }

    @Test
    func differentFilesProduceDifferentHashes() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let firstURL = try makeFile(
            named: "first.txt",
            data: Data("PictureVault A".utf8),
            in: directory
        )

        let secondURL = try makeFile(
            named: "second.txt",
            data: Data("PictureVault B".utf8),
            in: directory
        )

        let firstHash = try await FileHasher.sha256(for: firstURL)
        let secondHash = try await FileHasher.sha256(for: secondURL)

        #expect(firstHash != secondHash)
    }

    @Test
    func emptyFileProducesCorrectHash() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let fileURL = try makeFile(
            named: "empty.txt",
            data: Data(),
            in: directory
        )

        let hash = try await FileHasher.sha256(for: fileURL)

        let expectedHash =
            "e3b0c44298fc1c149afbf4c8996fb924" +
            "27ae41e4649b934ca495991b7852b855"

        #expect(hash == expectedHash)
    }

    @Test
    func largeFileHashMatchesReference() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let data = Data(
            repeating: 0xAB,
            count: 2 * 64 * 1024 + 17
        )

        let fileURL = try makeFile(
            named: "large.bin",
            data: data,
            in: directory
        )

        let actualHash = try await FileHasher.sha256(for: fileURL)

        let expectedHash = SHA256.hash(data: data)
            .map { String(format: "%02x", Int($0)) }
            .joined()

        #expect(actualHash == expectedHash)
        #expect(actualHash.count == 64)
    }

    // MARK: - Error Tests

    @Test
    func missingFileThrowsError() async throws {
        let directory = try makeTemporaryDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let missingURL = directory
            .appendingPathComponent("missing.txt")

        await #expect(throws: (any Error).self) {
            _ = try await FileHasher.sha256(for: missingURL)
        }
    }

    @Test
    func nonFileURLThrowsError() async throws {
        let url = try #require(
            URL(string: "https://example.com/image.jpg")
        )

        await #expect(throws: URLError(.badURL)) {
            _ = try await FileHasher.sha256(for: url)
        }
    }
}

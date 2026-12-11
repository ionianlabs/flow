import Foundation
import Testing
@testable import IonianFlow

// Benchmark mode "biaslist": per-clip vocabulary. Model-free parts only; the words are invented.

extension IonianFlowTests {
@Suite struct BiasListManifest {
    private func manifest(_ lines: [String]) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("biaslist-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("manifest.jsonl")
        try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test func parsesWithAndWithoutTerms() throws {
        let url = try manifest([
            #"{"id":"a","dataset":"ls","lang":"en","wav":"x/a.wav","ref":"hi there","terms":["Zorbex","Quillnet"]}"#,
            #"{"id":"b","dataset":"ls","lang":"en","wav":"x/b.wav","ref":"hello"}"#,
            #"{"id":"c","dataset":"ls","lang":"en","wav":"c.wav","ref":"hello","terms":[]}"#,
        ])
        let clips = try DictationFinal.biasClips(url)
        #expect(clips.map(\.id) == ["a", "b", "c"])
        #expect(DictationFinal.biasTerms(clips[0]) == ["Zorbex", "Quillnet"])
        #expect(DictationFinal.biasTerms(clips[1]).isEmpty, "missing terms mean no vocabulary")
        #expect(DictationFinal.biasTerms(clips[2]).isEmpty, "empty terms mean no vocabulary")
    }

    @Test func wavIsRelativeToManifestFolder() throws {
        let url = try manifest([#"{"id":"a","wav":"sub/a.wav"}"#])
        let clip = try DictationFinal.biasClips(url)[0]
        #expect(DictationFinal.biasWav(clip, manifest: url) == url.deletingLastPathComponent().appendingPathComponent("sub/a.wav"))
    }

    @Test func vocabularyFromTermsEqualsInput() {
        let parsed = ParakeetFinalizer.parsedVocabulary(terms: ["Zorbex", "warrenton's", "Quillnet"])
        #expect(parsed.terms.map(\.text) == ["Zorbex", "warrenton's", "Quillnet"])
        #expect(ParakeetFinalizer.parsedVocabulary(terms: []).terms.isEmpty)
    }
}
}

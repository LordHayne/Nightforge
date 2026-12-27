import Foundation

/// A game that says itself that it runs on no processor without AVX. Its start is never tried without Rosetta's AVX hint
/// (`StartRemedy.noAVX`): it would only show its own "not supported" box, at every start from then on.
/// God of War Ragnarök, looked into on 25.12.2026: its program asks for AVX2, F16C and FMA before anything else, and with
/// the hint Rosetta names all three. Its sound engine's reverb (Wwise) counts in half floats and uses F16C for it.
enum AVXNeed {
    /// The words such a program carries. Only sentences seen in a real game: a guess here would take a remedy from a game it helps.
    static let sentences = ["requires a CPU that supports these instructions"]

    /// Whether one of the programs in the game's folder says so. Reads them whole, off the main thread: asked only when a
    /// start is about to go, or went, without AVX. Never for a game with an anti-cheat, whose files aren't looked into.
    static func isSaid(in installDir: URL) -> Bool {
        Engine.executableFiles(in: installDir).contains { file in
            guard let program = try? Data(contentsOf: file, options: .mappedIfSafe) else { return false }
            return isSaid(by: program)
        }
    }

    static func isSaid(by program: Data) -> Bool {
        program.withUnsafeBytes { bytes in
            guard let start = bytes.baseAddress else { return false }
            return sentences.contains { memmem(start, bytes.count, $0, $0.utf8.count) != nil }
        }
    }
}

import AppKit

let mappings: [(String, String)] = [
    ("shh", "щ"), ("sh", "ш"), ("ch", "ч"), ("zh", "ж"),
    ("cz", "ц"), ("yo", "ё"), ("yu", "ю"), ("ya", "я"),
    ("y'", "ы"), ("e'", "э"), ("''", "ъ"), ("kh", "х"),
    ("a", "а"), ("b", "б"), ("c", "ц"), ("d", "д"),
    ("e", "е"), ("f", "ф"), ("g", "г"), ("h", "х"),
    ("i", "и"), ("j", "й"), ("k", "к"), ("l", "л"),
    ("m", "м"), ("n", "н"), ("o", "о"), ("p", "п"),
    ("q", "щ"), ("r", "р"), ("s", "с"), ("t", "т"),
    ("u", "у"), ("v", "в"), ("w", "ы"), ("x", "х"),
    ("y", "ы"), ("z", "з"), ("'", "ь")
]

func transliterate(_ text: String) -> String {
    var rest = text[...]
    var result = ""
    while !rest.isEmpty {
        if let (latin, russian) = mappings.first(where: { rest.lowercased().hasPrefix($0.0) }) {
            let original = String(rest.prefix(latin.count))
            result += original.first?.isUppercase == true ? russian.uppercased() : russian
            rest.removeFirst(latin.count)
        } else {
            result.append(rest.removeFirst())
        }
    }
    return result
}
enum ConversionMode: UInt32, CaseIterable {
    case transliterateOnly = 1
    case transliterateAndCorrect

    func convert(_ text: String) -> String {
        let cyrillic = transliterate(text)
        guard self == .transliterateAndCorrect else { return cyrillic }
        if Thread.isMainThread { return correctRussianSpelling(cyrillic) }
        return DispatchQueue.main.sync { correctRussianSpelling(cyrillic) }
    }
}

private typealias SpellingEdit = (range: NSRange, replacement: String)

private enum CustomCorrections {
    private static let rules: [String: String] = {
        guard let url = Bundle.main.url(forResource: "SpellingCorrections", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }

        var rules: [String: String] = [:]
        for (word, replacement) in entries.sorted(by: { $0.key < $1.key }) {
            rules[transliterate(word).lowercased()] = replacement
        }
        return rules
    }()

    static func edits(in text: String) -> [SpellingEdit] {
        guard !rules.isEmpty else { return [] }
        var edits: [SpellingEdit] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .byWords) { word, range, _, _ in
            guard let word, let replacement = rules[word.lowercased()] else { return }
            edits.append((NSRange(range, in: text), matchCase(of: word, replacement: replacement)))
        }
        return edits
    }

    private static func matchCase(of word: String, replacement: String) -> String {
        if word.contains(where: \.isUppercase), !word.contains(where: \.isLowercase) {
            return replacement.uppercased()
        }
        let letters = Array(word)
        return replacement.enumerated().map { index, letter in
            index < letters.count && letters[index].isUppercase ? letter.uppercased() : letter.lowercased()
        }.joined()
    }
}

private func correctRussianSpelling(_ text: String) -> String {
    let customEdits = CustomCorrections.edits(in: text)
    let edits = customEdits + spellCheckerEdits(in: text, excluding: customEdits)
    guard !edits.isEmpty else { return text }

    let corrected = NSMutableString(string: text)
    // Apply edits from the end so earlier UTF-16 ranges still refer to the original text.
    for edit in edits.sorted(by: { $0.range.location > $1.range.location }) {
        corrected.replaceCharacters(in: edit.range, with: edit.replacement)
    }
    return corrected as String
}

private func spellCheckerEdits(in text: String, excluding customEdits: [SpellingEdit]) -> [SpellingEdit] {
    let length = text.utf16.count
    guard length > 0 else { return [] }

    let checker = NSSpellChecker.shared
    let languages = checker.availableLanguages
    guard let language = languages.first(where: { $0 == "ru" })
        ?? languages.first(where: { $0.hasPrefix("ru_") || $0.hasPrefix("ru-") }) else { return [] }

    let tag = NSSpellChecker.uniqueSpellDocumentTag()
    defer { checker.closeSpellDocument(withTag: tag) }

    var offset = 0
    var customIndex = 0
    var replacements: [SpellingEdit] = []
    while offset < length {
        let word = checker.checkSpelling(of: text, startingAt: offset, language: language,
                                         wrap: false, inSpellDocumentWithTag: tag, wordCount: nil)
        guard word.location != NSNotFound, word.length > 0, word.location >= offset,
              NSMaxRange(word) <= length else { break }
        offset = NSMaxRange(word)
        while customIndex < customEdits.count && NSMaxRange(customEdits[customIndex].range) <= word.location {
            customIndex += 1
        }
        if customIndex < customEdits.count && customEdits[customIndex].range.location < offset { continue }

        if let guess = checker.guesses(forWordRange: word, in: text, language: language,
                                       inSpellDocumentWithTag: tag)?.first {
            replacements.append((word, guess))
        }
    }

    return replacements
}

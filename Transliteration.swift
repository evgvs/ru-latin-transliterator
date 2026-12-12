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

private func correctRussianSpelling(_ text: String) -> String {
    let length = text.utf16.count
    guard length > 0 else { return text }

    let checker = NSSpellChecker.shared
    let languages = checker.availableLanguages
    guard let language = languages.first(where: { $0 == "ru" })
        ?? languages.first(where: { $0.hasPrefix("ru_") || $0.hasPrefix("ru-") }) else { return text }

    let tag = NSSpellChecker.uniqueSpellDocumentTag()
    defer { checker.closeSpellDocument(withTag: tag) }

    var offset = 0
    var replacements: [(NSRange, String)] = []
    while offset < length {
        let word = checker.checkSpelling(of: text, startingAt: offset, language: language,
                                         wrap: false, inSpellDocumentWithTag: tag, wordCount: nil)
        guard word.location != NSNotFound, word.length > 0, word.location >= offset,
              NSMaxRange(word) <= length else { break }
        if let guess = checker.guesses(forWordRange: word, in: text, language: language,
                                       inSpellDocumentWithTag: tag)?.first {
            replacements.append((word, guess))
        }
        offset = NSMaxRange(word)
    }

    let corrected = NSMutableString(string: text)
    // Apply edits from the end so earlier UTF-16 ranges still refer to the original text.
    for (range, guess) in replacements.reversed() {
        corrected.replaceCharacters(in: range, with: guess)
    }
    return corrected as String
}

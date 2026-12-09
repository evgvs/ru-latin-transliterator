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

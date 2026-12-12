# ru-latin-transliterator
Transliterate russian latin to cyrillic on macOS. The script follows [this](https://meganorm.ru/mega_doc/norm/gost_gosudarstvennyj-standart/21/gost_7_79-2000_iso_9-95_mezhgosudarstvennyy_standart_sistema.html) GOST-B standart

## Menu bar app

Build the app, then move `GOST Transliterator.app` to Applications and open it. The app requests Accessibility access at launch if needed. You can also choose **Open Accessibility Settings…** from its menu bar menu.

```sh
./build.sh
```

| Hotkey | Description |
| --- | --- |
| **⌃⌘T** | Transliterate selection using the table |
| **⌃⌘R** | Transliterate selection using the table and correct the spelling |
| **⇧⌃⌘T** | Select all (**⌘A**) and transliterate using the table |
| **⇧⌃⌘R** | Select all (**⌘A**), transliterate using the table, and correct the spelling |


Select text in an editable field, press **⌃⌘T** to transliterate it only according to the table below, or **⌃⌘R** to transliterate according to the table and correct its russian spelling. Spelling mode uses the first macOS suggestion for each misspelled word. Words without a suggestion stay as they are.

Add **Shift** to either shortcut (**⇧⌃⌘T** or **⇧⌃⌘R**) to send **⌘A** to the focused app before converting.

Edit `SpellingCorrections.json` to bundle custom spelling rules. In **⌃⌘R** mode, these whole-word rules take priority over the macOS spell checker.

## Transliteration mappings

| Latin | Cyrillic |
| --- | --- |
| `shh` | щ |
| `sh` | ш |
| `ch` | ч |
| `zh` | ж |
| `cz` | ц |
| `yo` | ё |
| `yu` | ю |
| `ya` | я |
| `y'` | ы |
| `e'` | э |
| `''` | ъ |
| `kh` | х |
| `a` | а |
| `b` | б |
| `c` | ц |
| `d` | д |
| `e` | е |
| `f` | ф |
| `g` | г |
| `h` | х |
| `i` | и |
| `j` | й |
| `k` | к |
| `l` | л |
| `m` | м |
| `n` | н |
| `o` | о |
| `p` | п |
| `q` | щ |
| `r` | р |
| `s` | с |
| `t` | т |
| `u` | у |
| `v` | в |
| `w` | ы |
| `x` | х |
| `y` | ы |
| `z` | з |
| `'` | ь |

# ru-latin-transliterator
Transliterate russian latin to cyrillic on macOS. The script follows [this](https://meganorm.ru/mega_doc/norm/gost_gosudarstvennyj-standart/21/gost_7_79-2000_iso_9-95_mezhgosudarstvennyy_standart_sistema.html) GOST-B standart

## Menu bar app

Build the app, then move `GOST Transliterator.app` to Applications and open it. Allow Accessibility for it in Settings.

```sh
./build.sh
```

Select text in an editable field, press **⌃⌘T** to transliterate it only according to the table below, or **⌃⌘R** to transliterate according to the table and correct its russian spelling. Spelling mode uses the first macOS suggestion for each misspelled word. Words without a suggestion stay as they are.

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

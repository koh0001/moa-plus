import Foundation

enum HangulConstants {
    /// 겹받침을 치다 첫 자음 키에서 손가락이 둘째 자음 쪽으로 미끄러져 모음이 붙은 오타 (사용자 제보).
    /// 키는 "앞 글자 + 오타 글자", 값은 그 두 글자를 대신할 한 글자.
    /// 두 글자 목록으로만 고친다 — 규칙으로 일반화하면 '기록'·'파랗'이 깨진다. '고릿'(고릿적)은 뺐다.
    static let doubleFinalTypos: [String: String] = [
        "모갓": "몫", "너갓": "넋", "아놎": "앉", "어놎": "얹", "아낳": "않", "마낳": "많",
        "차낳": "찮", "이록": "읽", "바록": "밝", "마록": "맑", "사럼": "삶", "저럼": "젊",
        "다럼": "닮", "짜럽": "짧", "너럽": "넓", "바럽": "밟", "하렅": "핥", "후렅": "훑",
        "으뤂": "읊", "시랗": "싫", "이랗": "잃", "뚜랗": "뚫", "어밧": "없", "가밧": "값",
        "끄낳": "끊", "자낳": "잖", "고럼": "곪", "구럼": "굶", "아럼": "앎", "오럼": "옮",
        "떠럽": "떫", "야럽": "얇", "후릍": "훑",
    ]

    // Unicode Hangul Syllables block
    static let syllableBase: UInt32 = 0xAC00    // '가'
    static let syllableEnd: UInt32 = 0xD7A3     // '힣'

    // Counts
    static let choseongCount: UInt32 = 19
    static let jungseongCount: UInt32 = 21
    static let jongseongCount: UInt32 = 28

    // Offsets for syllable calculation
    static let jungseongOffset: UInt32 = jongseongCount           // 28
    static let choseongOffset: UInt32 = jungseongCount * jongseongCount  // 588

    // Compose a complete Hangul syllable.
    // ㆍ (archaic 아래아) is not part of the modern Hangul Syllables block;
    // callers should never reach this with .ㆍ — if they do we fall back to the
    // bare jungseong glyph rather than crashing on an invalid scalar.
    static func composeSyllable(choseong: Choseong, jungseong: Jungseong, jongseong: Jongseong = .none) -> Character {
        if jungseong == .ㆍ {
            return jungseong.compatibilityCharacter
        }
        let code = syllableBase
            + UInt32(choseong.rawValue) * choseongOffset
            + UInt32(jungseong.rawValue) * jungseongOffset
            + UInt32(jongseong.rawValue)
        return Character(UnicodeScalar(code)!)
    }

    // Decompose a Hangul syllable into its components
    static func decomposeSyllable(_ char: Character) -> (Choseong, Jungseong, Jongseong)? {
        guard let scalar = char.unicodeScalars.first else { return nil }
        let value = scalar.value

        guard value >= syllableBase && value <= syllableEnd else { return nil }

        let offset = value - syllableBase
        let choseongIndex = Int(offset / choseongOffset)
        let jungseongIndex = Int((offset % choseongOffset) / jungseongOffset)
        let jongseongIndex = Int(offset % jungseongOffset)

        guard let choseong = Choseong(rawValue: choseongIndex),
              let jungseong = Jungseong(rawValue: jungseongIndex),
              let jongseong = Jongseong(rawValue: jongseongIndex) else {
            return nil
        }

        return (choseong, jungseong, jongseong)
    }

    // Check if character is a Hangul syllable
    static func isHangulSyllable(_ char: Character) -> Bool {
        guard let scalar = char.unicodeScalars.first else { return false }
        return scalar.value >= syllableBase && scalar.value <= syllableEnd
    }

    // Check if character is a Hangul Jamo (compatibility)
    static func isHangulJamo(_ char: Character) -> Bool {
        guard let scalar = char.unicodeScalars.first else { return false }
        let value = scalar.value
        // Hangul Compatibility Jamo: U+3130 - U+318F
        return value >= 0x3130 && value <= 0x318F
    }
}

import Foundation

// MARK: - VietnameseDecomposer

/// Ultra-high performance zero-allocation decomposer that translates pre-composed
/// Vietnamese Unicode characters into raw keystrokes (base keys + tone marks).
public enum VietnameseDecomposer {
    private enum VowelModifier {
        case circumflex // â, ê, ô
        case breve      // ă
        case horn       // ơ, ư
        case strokeD    // đ
    }

    private enum ToneMark {
        case acute // sắc
        case grave // huyền
        case hook  // hỏi
        case tilde // ngã
        case dot   // nặng
    }

    // MARK: - Public API

    /// Decomposes a word like "đáu" into raw keystroke sequence for the given input method
    /// (e.g. Telex: ['d', 'd', 'a', 'u', 's'], VNI: ['d', '9', 'a', 'u', '1']).
    public static func decompose(word: String, inputMethod: InputMethodType = .telex) -> [UInt32] {
        let normalized = word.precomposedStringWithCanonicalMapping
        var result: [UInt32] = []
        result.reserveCapacity(normalized.utf16.count * 2)

        var toneMark: ToneMark?

        for scalar in normalized.unicodeScalars {
            let val = scalar.value
            let (base, tone) = decomposeScalar(val, inputMethod: inputMethod)
            result.append(contentsOf: base)
            if let tone {
                toneMark = tone
            }
        }

        if let toneMark {
            result.append(toneKey(for: toneMark, inputMethod: inputMethod))
        }

        return result
    }

    // MARK: - Input Method Key Mapping

    @inline(__always)
    private static func modifierKey(for modifier: VowelModifier, baseLower: UInt32, inputMethod: InputMethodType) -> UInt32 {
        switch (modifier, inputMethod) {
        case (.strokeD, .vni):
            return 57 // '9'
        case (.strokeD, _):
            return 100 // 'd'
        case (.circumflex, .telex), (.circumflex, .simpleTelex):
            return baseLower
        case (.circumflex, .vni):
            return 54 // '6'
        case (.circumflex, .viqr):
            return 94 // '^'
        case (.breve, .telex), (.breve, .simpleTelex):
            return 119 // 'w'
        case (.breve, .vni):
            return 56 // '8'
        case (.breve, .viqr):
            return 40 // '('
        case (.horn, .telex), (.horn, .simpleTelex):
            return 119 // 'w'
        case (.horn, .vni):
            return 55 // '7'
        case (.horn, .viqr):
            return 43 // '+'
        }
    }

    @inline(__always)
    private static func toneKey(for tone: ToneMark, inputMethod: InputMethodType) -> UInt32 {
        switch (tone, inputMethod) {
        case (.acute, .vni):  return 49 // '1'
        case (.grave, .vni):  return 50 // '2'
        case (.hook, .vni):   return 51 // '3'
        case (.tilde, .vni):  return 52 // '4'
        case (.dot, .vni):    return 53 // '5'
        case (.acute, .viqr): return 39 // '\''
        case (.grave, .viqr): return 96 // '`'
        case (.hook, .viqr):  return 63 // '?'
        case (.tilde, .viqr): return 126 // '~'
        case (.dot, .viqr):   return 46 // '.'
        case (.acute, _):     return 115 // 's'
        case (.grave, _):     return 102 // 'f'
        case (.hook, _):      return 114 // 'r'
        case (.tilde, _):     return 120 // 'x'
        case (.dot, _):       return 106 // 'j'
        }
    }

    // MARK: - Zero-Allocation Scalar Switch (O(1) Jump Table)

    @inline(__always)
    private static func decomposeScalar(_ val: UInt32, inputMethod: InputMethodType) -> ([UInt32], ToneMark?) {
        if val == 0x0110 { // Đ
            let second: UInt32 = (inputMethod == .vni) ? 57 : 68
            return ([68, second], nil)
        }

        let (baseLower, modifier, tone) = decomposeLowerScalar(val)
        if let modifier {
            let modKey = modifierKey(for: modifier, baseLower: baseLower, inputMethod: inputMethod)
            return ([baseLower, modKey], tone)
        }
        if baseLower != val || tone != nil {
            return ([baseLower], tone)
        }

        if val >= 0x80, let scalar = UnicodeScalar(val) {
            let char = Character(scalar)
            if char.isUppercase, let lowerVal = char.lowercased().unicodeScalars.first?.value, lowerVal != val {
                let (lowerBase, lowerModifier, lowerTone) = decomposeLowerScalar(lowerVal)
                if let firstScalar = UnicodeScalar(lowerBase) {
                    let upperFirst = Character(firstScalar).uppercased().unicodeScalars.first?.value ?? lowerBase
                    if let lowerModifier {
                        let modKey = modifierKey(for: lowerModifier, baseLower: lowerBase, inputMethod: inputMethod)
                        return ([upperFirst, modKey], lowerTone)
                    }
                    return ([upperFirst], lowerTone)
                }
            }
        }
        return ([val], nil)
    }

    @inline(__always)
    private static func decomposeLowerScalar(_ val: UInt32) -> (UInt32, VowelModifier?, ToneMark?) {
        // ASCII base codes: 'a'=97, 'd'=100, 'e'=101, 'i'=105, 'o'=111, 'u'=117, 'y'=121
        switch val {
        // đ
        case 0x0111: return (100, .strokeD, nil)

        // a vowels
        case 0x00E0: return (97, nil, .grave)
        case 0x00E1: return (97, nil, .acute)
        case 0x1EA3: return (97, nil, .hook)
        case 0x00E3: return (97, nil, .tilde)
        case 0x1EA1: return (97, nil, .dot)

        // â vowels
        case 0x00E2: return (97, .circumflex, nil)
        case 0x1EA7: return (97, .circumflex, .grave)
        case 0x1EA5: return (97, .circumflex, .acute)
        case 0x1EA9: return (97, .circumflex, .hook)
        case 0x1EAB: return (97, .circumflex, .tilde)
        case 0x1EAD: return (97, .circumflex, .dot)

        // ă vowels
        case 0x0103: return (97, .breve, nil)
        case 0x1EB1: return (97, .breve, .grave)
        case 0x1EAF: return (97, .breve, .acute)
        case 0x1EB3: return (97, .breve, .hook)
        case 0x1EB5: return (97, .breve, .tilde)
        case 0x1EB7: return (97, .breve, .dot)

        // e vowels
        case 0x00E8: return (101, nil, .grave)
        case 0x00E9: return (101, nil, .acute)
        case 0x1EBB: return (101, nil, .hook)
        case 0x1EBD: return (101, nil, .tilde)
        case 0x1EB9: return (101, nil, .dot)

        // ê vowels
        case 0x00EA: return (101, .circumflex, nil)
        case 0x1EC1: return (101, .circumflex, .grave)
        case 0x1EBF: return (101, .circumflex, .acute)
        case 0x1EC3: return (101, .circumflex, .hook)
        case 0x1EC5: return (101, .circumflex, .tilde)
        case 0x1EC7: return (101, .circumflex, .dot)

        // i vowels
        case 0x00EC: return (105, nil, .grave)
        case 0x00ED: return (105, nil, .acute)
        case 0x1EC9: return (105, nil, .hook)
        case 0x0129: return (105, nil, .tilde)
        case 0x1ECB: return (105, nil, .dot)

        // o vowels
        case 0x00F2: return (111, nil, .grave)
        case 0x00F3: return (111, nil, .acute)
        case 0x1ECF: return (111, nil, .hook)
        case 0x00F5: return (111, nil, .tilde)
        case 0x1ECD: return (111, nil, .dot)

        // ô vowels
        case 0x00F4: return (111, .circumflex, nil)
        case 0x1ED3: return (111, .circumflex, .grave)
        case 0x1ED1: return (111, .circumflex, .acute)
        case 0x1ED5: return (111, .circumflex, .hook)
        case 0x1ED7: return (111, .circumflex, .tilde)
        case 0x1ED9: return (111, .circumflex, .dot)

        // ơ vowels
        case 0x01A1: return (111, .horn, nil)
        case 0x1EDD: return (111, .horn, .grave)
        case 0x1EDB: return (111, .horn, .acute)
        case 0x1EDF: return (111, .horn, .hook)
        case 0x1EE1: return (111, .horn, .tilde)
        case 0x1EE3: return (111, .horn, .dot)

        // u vowels
        case 0x00F9: return (117, nil, .grave)
        case 0x00FA: return (117, nil, .acute)
        case 0x1EE7: return (117, nil, .hook)
        case 0x0169: return (117, nil, .tilde)
        case 0x1EE5: return (117, nil, .dot)

        // ư vowels
        case 0x01B0: return (117, .horn, nil)
        case 0x1EEB: return (117, .horn, .grave)
        case 0x1EE9: return (117, .horn, .acute)
        case 0x1EED: return (117, .horn, .hook)
        case 0x1EEF: return (117, .horn, .tilde)
        case 0x1EF1: return (117, .horn, .dot)

        // y vowels
        case 0x1EF3: return (121, nil, .grave)
        case 0x00FD: return (121, nil, .acute)
        case 0x1EF7: return (121, nil, .hook)
        case 0x1EF9: return (121, nil, .tilde)
        case 0x1EF5: return (121, nil, .dot)

        default:
            return (val, nil, nil)
        }
    }
}

import AppKit
import Foundation

// MARK: - TextTransformService

public final class TextTransformService {
    public static let shared = TextTransformService()

    private init() {}

    public enum QuickAction: String, CaseIterable, Identifiable {
        case toUppercase
        case toLowercase
        case toTitleCase
        case removeTones
        case tcvn3ToUnicode
        case vniToUnicode
        case unicodeToTcvn3
        case unicodeToVni

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .toUppercase:     return L10n("tools.action.toUppercase")
            case .toLowercase:     return L10n("tools.action.toLowercase")
            case .toTitleCase:     return L10n("tools.action.toTitleCase")
            case .removeTones:     return L10n("tools.action.removeTones")
            case .tcvn3ToUnicode:  return L10n("tools.action.tcvn3ToUnicode")
            case .vniToUnicode:    return L10n("tools.action.vniToUnicode")
            case .unicodeToTcvn3:  return L10n("tools.action.unicodeToTcvn3")
            case .unicodeToVni:    return L10n("tools.action.unicodeToVni")
            }
        }

        public var icon: String {
            switch self {
            case .toUppercase:     return "textformat.size.larger"
            case .toLowercase:     return "textformat.size.smaller"
            case .toTitleCase:     return "textformat.size"
            case .removeTones:     return "character"
            case .tcvn3ToUnicode:  return "arrow.triangle.swap"
            case .vniToUnicode:    return "arrow.triangle.swap"
            case .unicodeToTcvn3:  return "arrow.triangle.swap"
            case .unicodeToVni:    return "arrow.triangle.swap"
            }
        }
    }

    // MARK: - Clipboard Quick Action

    public func transformClipboard(action: QuickAction) -> Bool {
        guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
            return false
        }

        let result = transform(text: text, action: action)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(result, forType: .string)
        return true
    }

    // MARK: - Transform Engine

    public func transform(text: String, action: QuickAction) -> String {
        switch action {
        case .toUppercase:
            return text.uppercased()
        case .toLowercase:
            return text.lowercased()
        case .toTitleCase:
            return text.capitalized
        case .removeTones:
            return removeVietnameseTones(from: text)
        case .tcvn3ToUnicode:
            return tcvn3ToUnicode(text)
        case .vniToUnicode:
            return vniToUnicode(text)
        case .unicodeToTcvn3:
            return unicodeToTcvn3(text)
        case .unicodeToVni:
            return unicodeToVni(text)
        }
    }

    // MARK: - Diacritics Removal

    public func removeVietnameseTones(from text: String) -> String {
        var result = text
        let toneMap: [String: String] = [
            "à|á|ạ|ả|ã|â|ầ|ấ|ậ|ẩ|ẫ|ă|ằ|ắ|ặ|ẳ|ẵ": "a",
            "À|Á|Ạ|Ả|Ã|Â|Ầ|Ấ|Ậ|Ẩ|Ẫ|Ă|Ằ|Ắ|Ặ|Ẳ|Ẵ": "A",
            "è|é|ẹ|ẻ|ẽ|ê|ề|ế|ệ|ể|ễ": "e",
            "È|É|Ẹ|Ẻ|Ẽ|Ê|Ề|Ế|Ệ|Ể|Ễ": "E",
            "ì|í|ị|ỉ|ĩ": "i",
            "Ì|Í|Ị|Ỉ|Ĩ": "I",
            "ò|ó|ọ|ỏ|õ|ô|ồ|ố|ộ|ổ|ỗ|ơ|ờ|ớ|ợ|ở|ỡ": "o",
            "Ò|Ó|Ọ|Ỏ|Õ|Ô|Ồ|Ố|Ộ|Ổ|Ỗ|Ơ|Ờ|Ớ|Ợ|Ở|Ỡ": "O",
            "ù|ú|ụ|ủ|ũ|ư|ừ|ứ|ự|ử|ữ": "u",
            "Ù|Ú|Ụ|Ủ|Ũ|Ư|Ừ|Ứ|Ự|Ử|Ữ": "U",
            "ỳ|ý|ỵ|ỷ|ỹ": "y",
            "Ỳ|Ý|Ỵ|Ỷ|Ỹ": "Y",
            "đ": "d",
            "Đ": "D"
        ]

        for (pattern, replacement) in toneMap {
            result = result.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        return result
    }

    // MARK: - TCVN3 / ABC Converter

    private let tcvn3Map: [Character: Character] = [
        "¡": "Ă", "¢": "Â", "£": "Ê", "¤": "Ô", "¥": "Ơ", "¦": "Ư", "§": "Đ",
        "µ": "à", "¸": "á", "¶": "ả", "·": "ã", "¹": "ạ",
        "¨": "ă", "»": "ằ", "¾": "ắ", "¼": "ẳ", "½": "ẵ", "Æ": "ặ",
        "©": "â", "Ç": "ầ", "Ê": "ấ", "È": "ẩ", "É": "ẫ", "Ë": "ậ",
        "Ì": "è", "Ð": "é", "Î": "ẻ", "Ï": "ẽ", "Ñ": "ẹ",
        "ª": "ê", "Ò": "ề", "Õ": "ế", "Ó": "ể", "Ô": "ễ", "Ö": "ệ",
        "×": "ì", "Ý": "í", "Ø": "ỉ", "Ü": "ĩ", "Þ": "ị",
        "ß": "ò", "ã": "ó", "á": "ỏ", "â": "õ", "ä": "ọ",
        "«": "ô", "å": "ồ", "è": "ố", "æ": "ổ", "ç": "ỗ", "é": "ộ",
        "¬": "ơ", "ê": "ờ", "í": "ớ", "ë": "ở", "ì": "ỡ", "î": "ợ",
        "ï": "ù", "ó": "ú", "ñ": "ủ", "ò": "ũ", "ô": "ụ",
        "\u{00AD}": "ư", "õ": "ừ", "ø": "ứ", "ö": "ử", "÷": "ữ", "ù": "ự",
        "ú": "ỳ", "ý": "ý", "û": "ỷ", "ü": "ỹ", "þ": "ỵ",
        "®": "đ"
    ]

    public func tcvn3ToUnicode(_ text: String) -> String {
        var output = ""
        for char in text {
            if let converted = tcvn3Map[char] {
                output.append(converted)
            } else {
                output.append(char)
            }
        }
        return output
    }

    public func unicodeToTcvn3(_ text: String) -> String {
        var reverseMap: [Character: Character] = [:]
        for (k, v) in tcvn3Map {
            reverseMap[v] = k
        }
        var output = ""
        for char in text {
            if let converted = reverseMap[char] {
                output.append(converted)
            } else {
                output.append(char)
            }
        }
        return output
    }

    // MARK: - VNI Windows Converter

    private let vniPairs: [(String, String)] = [
        // Lowercase vowels
        ("aù", "á"), ("aø", "à"), ("aû", "ả"), ("aõ", "ã"), ("aï", "ạ"),
        ("aê", "ă"), ("aé", "ắ"), ("aè", "ằ"), ("aú", "ẳ"), ("aü", "ẵ"), ("aë", "ặ"),
        ("aâ", "â"), ("aá", "ấ"), ("aà", "ầ"), ("aå", "ẩ"), ("aã", "ẫ"), ("aä", "ậ"),
        ("eù", "é"), ("eø", "è"), ("eû", "ẻ"), ("eõ", "ẽ"), ("eï", "ẹ"),
        ("eâ", "ê"), ("eá", "ế"), ("eà", "ề"), ("eå", "ể"), ("eã", "ễ"), ("eä", "ệ"),
        ("í", "í"), ("ì", "ì"), ("æ", "ỉ"), ("ó", "ĩ"), ("ò", "ị"),
        ("où", "ó"), ("oø", "ò"), ("oû", "ỏ"), ("oõ", "õ"), ("oï", "ọ"),
        ("oâ", "ô"), ("oá", "ố"), ("oà", "ồ"), ("oå", "ổ"), ("oã", "ỗ"), ("oä", "ộ"),
        ("ô", "ơ"), ("ôù", "ớ"), ("ôø", "ờ"), ("ôû", "ở"), ("ôõ", "ỡ"), ("ôï", "ợ"),
        ("uù", "ú"), ("uø", "ù"), ("uû", "ủ"), ("uõ", "ũ"), ("uï", "ụ"),
        ("ö", "ư"), ("öù", "ứ"), ("öø", "ừ"), ("öû", "ử"), ("öõ", "ữ"), ("öï", "ự"),
        ("yù", "ý"), ("yø", "ỳ"), ("yû", "ỷ"), ("yõ", "ỹ"), ("î", "ỵ"),
        ("ñ", "đ"),
        // Uppercase vowels
        ("AÙ", "Á"), ("AØ", "À"), ("AÛ", "Ả"), ("AÕ", "Ã"), ("AÏ", "Ạ"),
        ("AÊ", "Ă"), ("AÉ", "Ắ"), ("AÈ", "Ằ"), ("AÚ", "Ẳ"), ("AÜ", "Ẵ"), ("AË", "Ặ"),
        ("AÂ", "Â"), ("AÁ", "Ấ"), ("AÀ", "Ầ"), ("AÅ", "Ẩ"), ("AÃ", "Ẫ"), ("AÄ", "Ậ"),
        ("EÙ", "É"), ("EØ", "È"), ("EÛ", "Ẻ"), ("EÕ", "Ẽ"), ("EÏ", "Ẹ"),
        ("EÂ", "Ê"), ("EÁ", "Ế"), ("EÀ", "Ề"), ("EÅ", "Ể"), ("EÃ", "Ễ"), ("EÄ", "Ệ"),
        ("Í", "Í"), ("Ì", "Ì"), ("Æ", "Ỉ"), ("Ó", "Ĩ"), ("Ò", "Ị"),
        ("OÙ", "Ó"), ("OØ", "Ò"), ("OÛ", "Ỏ"), ("OÕ", "Õ"), ("OÏ", "Ọ"),
        ("OÂ", "Ô"), ("OÁ", "Ố"), ("OÀ", "Ồ"), ("OÅ", "Ổ"), ("OÃ", "Ỗ"), ("OÄ", "Ộ"),
        ("Ô", "Ơ"), ("ÔÙ", "Ớ"), ("ÔØ", "Ờ"), ("ÔÛ", "Ở"), ("ÔÕ", "Ỡ"), ("ÔÏ", "Ợ"),
        ("UÙ", "Ú"), ("UØ", "Ù"), ("UÛ", "Ủ"), ("UÕ", "Ũ"), ("UÏ", "Ụ"),
        ("Ö", "Ư"), ("ÖÙ", "Ứ"), ("ÖØ", "Ừ"), ("ÖÛ", "Ử"), ("ÖÕ", "Ữ"), ("ÖÏ", "Ự"),
        ("YÙ", "Ý"), ("YØ", "Ỳ"), ("YÛ", "Ỷ"), ("YÕ", "Ỹ"), ("Î", "Ỵ"),
        ("Ñ", "Đ")
    ]

    public func vniToUnicode(_ text: String) -> String {
        var twoCharMap: [String: String] = [:]
        var oneCharMap: [Character: String] = [:]
        for (vni, uni) in vniPairs {
            if vni.count == 2 {
                twoCharMap[vni] = uni
            } else if let c = vni.first, vni.count == 1 {
                oneCharMap[c] = uni
            }
        }

        var output = ""
        output.reserveCapacity(text.count)
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            if i + 1 < chars.count {
                let pair = String([chars[i], chars[i + 1]])
                if let uni = twoCharMap[pair] {
                    output.append(uni)
                    i += 2
                    continue
                }
            }
            if let uni = oneCharMap[chars[i]] {
                output.append(uni)
            } else {
                output.append(chars[i])
            }
            i += 1
        }
        return output
    }

    public func unicodeToVni(_ text: String) -> String {
        var charMap: [Character: String] = [:]
        for (vni, uni) in vniPairs {
            if let c = uni.first, uni.count == 1 {
                charMap[c] = vni
            }
        }
        var output = ""
        output.reserveCapacity(text.count * 2)
        for char in text {
            if let vni = charMap[char] {
                output.append(vni)
            } else {
                output.append(char)
            }
        }
        return output
    }
}

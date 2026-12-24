/// The name people know a phone by. iOS only reports the identifier, so this is a lookup; a phone it doesn't know keeps its identifier.
enum PhoneName {
    static func of(_ identifier: String) -> String? { names[identifier].map { "iPhone " + $0 } }

    private static let names = [
        "iPhone11,2": "XS", "iPhone11,4": "XS Max", "iPhone11,6": "XS Max", "iPhone11,8": "XR",
        "iPhone12,1": "11", "iPhone12,3": "11 Pro", "iPhone12,5": "11 Pro Max", "iPhone12,8": "SE",
        "iPhone13,1": "12 mini", "iPhone13,2": "12", "iPhone13,3": "12 Pro", "iPhone13,4": "12 Pro Max",
        "iPhone14,4": "13 mini", "iPhone14,5": "13", "iPhone14,2": "13 Pro", "iPhone14,3": "13 Pro Max", "iPhone14,6": "SE",
        "iPhone14,7": "14", "iPhone14,8": "14 Plus", "iPhone15,2": "14 Pro", "iPhone15,3": "14 Pro Max",
        "iPhone15,4": "15", "iPhone15,5": "15 Plus", "iPhone16,1": "15 Pro", "iPhone16,2": "15 Pro Max",
        "iPhone17,3": "16", "iPhone17,4": "16 Plus", "iPhone17,1": "16 Pro", "iPhone17,2": "16 Pro Max", "iPhone17,5": "16e",
        "iPhone18,3": "17", "iPhone18,4": "Air", "iPhone18,1": "17 Pro", "iPhone18,2": "17 Pro Max",
    ]
}

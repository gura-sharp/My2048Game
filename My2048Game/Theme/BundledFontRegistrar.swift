import CoreText
import Foundation

enum BundledFontRegistrar {
    static func registerFonts() {
        ["Oxanium-wght", "Orbitron-wght"].forEach { fileName in
            guard let url = Bundle.main.url(forResource: fileName, withExtension: "ttf") else {
                return
            }

            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

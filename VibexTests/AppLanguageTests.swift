import Testing
@testable import Vibex

@Suite struct AppLanguageTests {
    @Test func `follows the Mac's first language Vibex has, otherwise English`() {
        #expect(AppLanguage.resolve(["ru-RU"]) == .russian)
        #expect(AppLanguage.resolve(["uz-Latn-UZ"]) == .uzbek)
        #expect(AppLanguage.resolve(["es-MX"]) == .spanish)
        #expect(AppLanguage.resolve(["zh-Hans-CN"]) == .chinese)
        #expect(AppLanguage.resolve(["de-DE"]) == .english)
        #expect(AppLanguage.resolve(["pt-BR", "ja-JP"]) == .english)
        #expect(AppLanguage.resolve([]) == .english)
    }
}

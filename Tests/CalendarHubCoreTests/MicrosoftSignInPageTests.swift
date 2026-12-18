import XCTest
@testable import CalendarHubCore

final class MicrosoftSignInPageTests: XCTestCase {
    func testReadsTheScriptsAnswer() {
        let facts: [String: Any] = ["accounts": NSNumber(value: 1), "password": NSNumber(value: false), "staySignedIn": NSNumber(value: true)]
        XCTAssertEqual(MicrosoftSignInPage(facts: facts), MicrosoftSignInPage(accounts: 1, asksToStaySignedIn: true))
        XCTAssertEqual(MicrosoftSignInPage(facts: ["accounts": NSNumber(value: 0)]), MicrosoftSignInPage())
    }

    func testNoAnswerIsNoPage() {
        XCTAssertNil(MicrosoftSignInPage(facts: nil))
        XCTAssertNil(MicrosoftSignInPage(facts: "loading"))
        XCTAssertNil(MicrosoftSignInPage(facts: ["password": NSNumber(value: true)]))
    }

    func testPicksOnlyTheOneAccountWhenNothingElseIsAsked() {
        XCTAssertTrue(MicrosoftSignInPage(accounts: 1).picksAccountItself)
        XCTAssertFalse(MicrosoftSignInPage(accounts: 0).picksAccountItself)
        XCTAssertFalse(MicrosoftSignInPage(accounts: 2).picksAccountItself, "which account is the user's choice")
        XCTAssertFalse(MicrosoftSignInPage(accounts: 1, asksForPassword: true).picksAccountItself)
        XCTAssertFalse(MicrosoftSignInPage(accounts: 1, asksToStaySignedIn: true).picksAccountItself)
    }

    func testSummarySaysWhatThePageAsks() {
        XCTAssertEqual(MicrosoftSignInPage(accounts: 1).summary, "asks to pick the one account it offers")
        XCTAssertEqual(MicrosoftSignInPage(accounts: 3).summary, "asks to pick one of 3 accounts")
        XCTAssertEqual(MicrosoftSignInPage(accounts: 1, asksForPassword: true).summary, "asks for a password")
        XCTAssertEqual(MicrosoftSignInPage(asksToStaySignedIn: true).summary, "asks whether to stay signed in")
        XCTAssertTrue(MicrosoftSignInPage().summary.hasPrefix("asks for something else"))
    }

    func testScriptsNeverHandBackTheAccountsName() {
        // The tiles' test ids are sign-in names: they may be read to tell accounts apart, never returned.
        for script in [MicrosoftSignInPage.factsScript, MicrosoftSignInPage.pickScript] {
            XCTAssertFalse(script.contains("return tiles"), script)
            XCTAssertFalse(script.contains("innerText"), script)
            XCTAssertFalse(script.contains("textContent"), script)
        }
        XCTAssertTrue(MicrosoftSignInPage.pickScript.contains("tiles.length !== 1"))
    }
}

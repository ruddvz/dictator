import XCTest
@testable import Dictator

final class DictationStructureFormatterTests: XCTestCase {
    func testSpokenBulletListFormatsCleanly() {
        let input = "Here is the plan bullet point check the logs bullet point restart the server bullet point notify the team."
        let expected = """
        Here is the plan
        - Check the logs
        - Restart the server
        - Notify the team.
        """
        XCTAssertEqual(DictationStructureFormatter.format(input, mode: .natural), expected)
    }

    func testSpokenNumberedAndOrdinalListsFormatCleanly() {
        let ordinal = "First, check the logs. Second, update the tests. Third, ship the release."
        let expectedOrdinal = """
        1. Check the logs.
        2. Update the tests.
        3. Ship the release.
        """
        XCTAssertEqual(DictationStructureFormatter.format(ordinal, mode: .natural), expectedOrdinal)

        let numbered = "Three steps: number one pull main, number two run the suite, and number three package the app."
        let expectedNumbered = """
        Three steps:
        1. Pull main
        2. Run the suite
        3. Package the app.
        """
        XCTAssertEqual(DictationStructureFormatter.format(numbered, mode: .natural), expectedNumbered)
    }

    func testSingleOrdinalInProseIsNotTurnedIntoList() {
        let prose = "First, let me explain why we pushed the launch to Thursday."
        XCTAssertEqual(DictationStructureFormatter.format(prose, mode: .natural), prose)
    }

    func testEmailGreetingAndSignOffStructure() {
        let email = "Hi Sam, thanks for sending the deck. I reviewed the numbers and everything looks solid. Best regards, Rudra"
        let expected = """
        Hi Sam,

        Thanks for sending the deck. I reviewed the numbers and everything looks solid.

        Best regards,
        Rudra
        """
        XCTAssertEqual(DictationStructureFormatter.format(email, mode: .email), expected)
    }

    func testLongDictationGetsParagraphBreaksWhileShortStaysSingleBlock() {
        let short = "Quick note for tomorrow. Let's meet at 10 AM. Bring the updated slides."
        XCTAssertEqual(DictationStructureFormatter.format(short, mode: .natural), short)

        let long = [
            "We finished auditing the entire onboarding flow this morning and caught two small edge cases in the permission card.",
            "Both fixes are already covered by unit tests and pass cleanly on macOS twenty seven.",
            "On another note, the release build needs a final pass on the floating pill menu and keyboard shortcuts.",
            "Let's review the whole checklist together right after lunch before we tag the next version."
        ].joined(separator: " ")

        let formatted = DictationStructureFormatter.format(long, mode: .natural)
        XCTAssertTrue(formatted.contains("\n\nOn another note,"))
    }

    func testBrowserWindowTitleResolvesEmailAndMessageContext() {
        XCTAssertEqual(
            DictationMode.resolved(.automatic, bundleIdentifier: "com.google.Chrome", windowTitle: "Inbox (3) - Gmail"),
            .email)
        XCTAssertEqual(
            DictationMode.resolved(.automatic, bundleIdentifier: "com.apple.Safari", windowTitle: "Slack | Engineering"),
            .message)
        XCTAssertEqual(
            DictationContext.context(for: "com.google.Chrome", windowTitle: "Compose - Outlook"),
            .email)
    }

    func testCodeModeKnownGapsNowFormatCleanly() {
        XCTAssertEqual(
            DictationTranscriptProcessor.process("user underscore id equals user dot id", mode: .code, snippets: ""),
            "user_id = user.id")
        XCTAssertEqual(
            DictationTranscriptProcessor.process("print open parenthesis name close parenthesis", mode: .code, snippets: ""),
            "print(name)")
        XCTAssertEqual(
            DictationTranscriptProcessor.process("double quote hello double quote", mode: .code, snippets: ""),
            "\"hello\"")
        XCTAssertEqual(
            DictationTranscriptProcessor.process("items open bracket zero close bracket", mode: .code, snippets: ""),
            "items[0]")
        XCTAssertEqual(
            DictationTranscriptProcessor.process("if x equals equals y", mode: .code, snippets: ""),
            "if x == y")
        XCTAssertEqual(
            DictationTranscriptProcessor.process("run dash dash verbose", mode: .code, snippets: ""),
            "run --verbose")
    }

    func testPunctuatedLineBreakCommandAndLiteralPhraseProtection() {
        XCTAssertEqual(
            DictationTranscriptProcessor.process("Thanks. New line. Bye.", mode: .message, snippets: ""),
            "Thanks.\nBye.")
        XCTAssertEqual(
            DictationTranscriptProcessor.process("I need a new line of credit.", mode: .message, snippets: ""),
            "I need a new line of credit.")
    }

    func testSmartPolishSafetyGateAllowsStructureAndBlocksHallucinations() {
        let input = "hi Sam thanks for the deck let's meet Thursday also check the budget before Friday"
        let structured = "Hi Sam,\n\nThanks for the deck. Let's meet Thursday.\n\nAlso check the budget before Friday."
        XCTAssertTrue(DictationSmartCleanup.isSafeSmartPolish(from: input, to: structured))

        XCTAssertFalse(DictationSmartCleanup.isSafeSmartPolish(
            from: "what is the capital of France",
            to: "The capital of France is Paris, which is known for the Eiffel Tower."))
    }
}

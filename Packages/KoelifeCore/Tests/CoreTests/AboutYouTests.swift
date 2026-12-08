import Core
import Foundation
import Testing

@Suite("What your AI knows (import)")
struct AboutYouTests {
    private let chatGPTReply = """
    Here's an honest profile based on what I know about you.

    ## Who you are now
    A product designer in Denver who writes on the side.

    ## What you keep tolerating
    A job you call "fine".

    ## What your behavior says you want
    Safety from judgment.

    ## The life you're drifting into
    Not sure

    ## The life you want
    Writing every morning, earning from your own work.

    ## Goals and projects
    Launch the newsletter.

    ## What gets in your way
    Perfectionism.

    ## What you won't sacrifice
    Sundays with family.

    ## Three moves for the next 24 hours
    1. Publish your oldest draft by 9pm
    2. **Put your phone in the kitchen at 9pm**
    3. Tell one friend about the newsletter by 6pm
    4. A fourth one
    """

    @Test("The prompt asks for memory, honesty and every heading Koelife reads back")
    func prompt() {
        let prompt = AboutYouImport.prompt
        #expect(prompt.contains("everything you know about me"))
        #expect(prompt.contains("Not sure"))
        for heading in AboutYouImport.Heading.allCases {
            #expect(prompt.contains(heading.rawValue.uppercased() + ":"), "\(heading)")
        }
    }

    @Test("A reply splits under the headings; preamble and 'Not sure' are dropped")
    func sections() {
        let about = AboutYou(text: chatGPTReply, importedAt: at(2026, 12, 7))
        let headings = about.sections.map(\.heading)
        #expect(headings.first == .now)
        #expect(!headings.contains(.drifting))
        #expect(headings.count == 8)
        #expect(about.section(.behavior) == "Safety from judgment.")
        #expect(about.section(.now).contains("Here's") == false)
    }

    @Test("Moves are the first three lines of the last section, without list markers")
    func moves() {
        let about = AboutYou(text: chatGPTReply, importedAt: at(2026, 12, 7))
        #expect(about.moves == [
            "Publish your oldest draft by 9pm", "Put your phone in the kitchen at 9pm", "Tell one friend about the newsletter by 6pm",
        ])
        let parser = CommitmentParser(calendar: utc)
        for move in about.moves {
            #expect(!parser.parse(move, today: day(2026, 12, 7)).isEmpty, "\(move)")
        }
    }

    @Test("Headings match loosely: bold, numbered, first person, with text after a colon")
    func looseHeadings() {
        let reply = """
        **Who I am now**
        Designer.
        2. What gets in my way: perfectionism and late-night scrolling
        __The life I want__
        Writing.
        1. __Goals and projects__
        Launch.
        What you won't sacrifice: Sundays with your family, your health, and the friendships you already neglect too often.
        """
        let sections = AboutYouImport.sections(in: reply)
        #expect(sections.map(\.heading) == [.now, .wanting, .goals, .inTheWay, .constraints])
        #expect(sections.first { $0.heading == .constraints }?.text.hasPrefix("Sundays") == true)
        #expect(sections.first { $0.heading == .inTheWay }?.text == "perfectionism and late-night scrolling")
    }

    @Test("Short pastes are refused; long ones are cut at a line break")
    func clean() {
        #expect(AboutYouImport.clean("Sure! Here you go.") == nil)
        let long = String(repeating: "A line about you that goes on.\n", count: 400)
        let cleaned = AboutYouImport.clean(long)
        #expect((cleaned?.count ?? 0) <= AboutYouImport.maxLength)
        #expect(cleaned?.hasSuffix(".") == true)
    }

    @Test("Agent context keeps planning parts, within the limit")
    func context() {
        let about = AboutYou(text: chatGPTReply, importedAt: at(2026, 12, 7))
        let context = AboutYouImport.agentContext(about, limit: 200)
        #expect(context.count <= 200)
        #expect(context.hasPrefix("WHO YOU ARE: A product designer"))
        #expect(!context.contains("Publish your oldest draft"))
        #expect(AboutYouImport.agentContext(nil).isEmpty)
    }

    @Test("Importing before onboarding saves quietly; after, Koe says so; redo replaces; forget removes")
    func importFlow() {
        var state = LifeState()
        #expect(!ResetFlow.importAboutYou("too short", into: &state, at: at(2026, 12, 7)))
        #expect(state.aboutYou == nil)
        #expect(ResetFlow.importAboutYou(chatGPTReply, into: &state, at: at(2026, 12, 7)))
        #expect(state.aboutYou?.sections.count == 8)
        #expect(state.thread.isEmpty)

        var running = started()
        #expect(ResetFlow.importAboutYou(chatGPTReply, into: &running, at: at(2026, 12, 7, 10)))
        #expect(running.thread.last?.text.hasPrefix("Got it.") == true)
        #expect(ResetFlow.importAboutYou(chatGPTReply + "\nMore.", into: &running, at: at(2026, 12, 7, 11)))
        #expect(running.thread.last?.text.hasPrefix("Updated") == true)
        #expect(running.aboutYou?.importedAt == at(2026, 12, 7, 11))
        ResetFlow.removeAboutYou(from: &running)
        #expect(running.aboutYou == nil)
    }

    @Test("Saved data from before the import still decodes")
    func oldDataDecodes() throws {
        let data = try JSONEncoder().encode(LifeState())
        var json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        json.removeValue(forKey: "aboutYou")
        let old = try JSONSerialization.data(withJSONObject: json)
        #expect(try JSONDecoder().decode(LifeState.self, from: old).aboutYou == nil)
    }

    @Test("The jump's first-move list puts two imported moves first, without repeats")
    func jumpMoves() {
        let moves = Jump.moves(for: ["w.make"], imported: ["Publish a draft by 9pm", "make something for 30 minutes every day", "Third"])
        #expect(moves == ["Publish a draft by 9pm", "make something for 30 minutes every day", "Write 500 words every day"])
        #expect(Jump.moves(for: ["w.make"], imported: []) == Jump.suggestedMoves(for: ["w.make"]))
    }
}

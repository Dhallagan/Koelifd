#if DEBUG
    import AgentKit
    import Core
    import Foundation
    import LifeKit

    /// Seeds the app into a named state for UI tests and /verify-app:
    /// `-ui-testing -seed-state <id>`. Every id here is listed in docs/verification/state-map.md.
    enum StateSeeder {
        static let ids = [
            "reset.intro", "reset.morning", "reset.day", "reset.evening",
            "coach.active", "coach.empty", "coach.no-ai", "coach.after-jump",
            "futures.active", "path.empty", "path.active", "path.claude",
            "jump.imported", "coach.about-you", "jump.first", "reset.before-onboarding",
            "koe.agent", "realistic.long",
        ]

        static func requestedState(in arguments: [String]) -> String {
            guard let index = arguments.firstIndex(of: "-seed-state"), index + 1 < arguments.count else { return "reset.intro" }
            return arguments[index + 1]
        }

        /// A fixed clock (Wednesday 2026-12-02, 6:30 PM local) keeps screenshots stable.
        static let now: Date = {
            var parts = DateComponents(year: 2026, month: 12, day: 2, hour: 18, minute: 30)
            parts.calendar = .current
            return parts.date ?? .now
        }()

        @MainActor
        static func store(for id: String) -> LifeStore {
            switch id {
            case "reset.morning": return .preview(.morning, now: now)
            case "reset.day": return .preview(.day, now: now)
            case "reset.evening": return .preview(.evening, now: now)
            case "coach.active", "futures.active", "path.active": return .preview(now: now)
            case "coach.no-ai": return .preview(aiAvailable: false, now: now)
            case "coach.after-jump":
                // Right after the 60-second jump: one first move, the "go deeper" card under Koe's hello.
                var state = LifeState()
                ResetFlow.finishJump(
                    &state, autopilot: ["ap.desk", "ap.scroll"], wants: ["w.own", "w.make"],
                    firstMove: "Make something for 30 minutes every day", at: now
                )
                return seeded(state)
            case "coach.empty":
                var state = LifeState()
                state.settings.onboardingDone = true
                return seeded(state)
            case "path.empty":
                var state = Samples.activeState(now: now)
                state.path = nil
                return seeded(state)
            case "path.claude":
                // Your Path with Claude set up (ADR 0003) and no Apple Intelligence; Claude is scripted.
                var state = Samples.activeState(now: now)
                state.path = nil
                return LifeStore.seeded(state, aiAvailable: false, usesClaude: true, now: now)
            // The rest (and unknown ids, which get a fresh install) are below, to keep this switch small.
            default: return otherStore(for: id)
            }
        }

        /// Imports (spec 0004), the jump past its welcome and a reset from before onboarding; anything
        /// else is a fresh install.
        @MainActor
        private static func otherStore(for id: String) -> LifeStore {
            let about = AboutYou(text: Samples.aboutYou, importedAt: now)
            switch id {
            case "jump.imported":
                // The jump after an import: the import row checked, its moves first.
                return seeded(LifeState(aboutYou: about))
            case "coach.about-you":
                // The coach with an import saved; `coach.aboutYou` opens its summary.
                var state = Samples.activeState(now: now)
                state.aboutYou = about
                return seeded(state)
            case "jump.first":
                // The jump's first question, past the welcome, with no import.
                let store = seeded(LifeState())
                store.jumpSkipsWelcome = true
                return store
            case "reset.before-onboarding":
                // A full reset started before onboarding (an older build), stopped on morning question 4:
                // `reset.quickStart` sets it aside for the jump.
                let answers = ["av1": "A low hum of boredom.", "av2": "Same desk.", "av3": "Tired by 3pm."]
                return seeded(LifeState(reset: ResetSession(
                    startedAt: now.addingTimeInterval(-3 * 86400),
                    morningIndex: 3,
                    answers: answers
                )))
            case "koe.agent": return seeded(koeAgentState())
            case "realistic.long": return seeded(realisticLongState())
            default: return seeded(LifeState())
            }
        }

        /// Koe running as a persistent agent (ADR 0004): a boss fight, a rule, memory, an interrupt
        /// delivered today and a shrink proposal waiting. `coach.agent` opens Koe's settings.
        private static func koeAgentState() -> LifeState {
            var state = Samples.activeState(now: now)
            let calendar = Calendar.current
            let today = DayKey(now, calendar: calendar)
            var koe = KoeAgentState()
            GameRules.seed(&koe.game, from: state.direction, today: today, calendar: calendar)
            koe.game.rules = [Rule(text: "No work after 10 PM", checkAt: TimeOfDay(hour: 21))]
            koe.remember("Writes best before 9 AM.", key: "told.sample", scope: .user, source: .feedback, at: now)
            koe.remember("You answer most around 12 PM, 7 PM.", key: "learned.hours", scope: .agent, source: .outcome, at: now)
            koe.lastUserActivity = now.addingTimeInterval(-3600)
            state.agentState = koe
            state.thread.append(ThreadMessage(
                at: now.addingTimeInterval(-2 * 3600), author: .coach,
                text: "Am I moving toward the life I fear or the life I want?", kind: .interrupt(promptID: "in3")
            ))
            if let first = state.active.first {
                let approval = Approval(kind: .shrink(commitmentID: first.id), createdAt: now)
                state.koe.approvals.append(approval)
                state.thread.append(ThreadMessage(
                    at: now, author: .coach, text: KoeVoice.shrink(first, misses: 3), kind: .proposal(approvalID: approval.id)
                ))
            }
            return state
        }

        /// Long, real-world data (made up): paragraph-long to-dos, goal and identity, the vision and
        /// identity written to you ("You want…"), three days behind autopilot, no path, and an old
        /// morning message from before the wordiness budget. For screenshot evals.
        private static func realisticLongState() -> LifeState {
            let calendar = Calendar.current
            let today = DayKey(now, calendar: calendar)
            let started = now.addingTimeInterval(-4 * 86400)
            var state = LifeState()
            state.settings.onboardingDone = true
            state.direction = Direction(
                identity: "You are a patient, curious builder who finishes what you start, ships something every week "
                    + "and keeps your evenings free for the people you love",
                vision: "You want to run a small product studio with two friends, building tools people happily pay for, from a house near the coast",
                antiVision: "In ten years, you could still be sitting in the same weekly meetings, waiting for a permission that never comes",
                yearGoal: "Launch a paid product with at least one hundred customers who renew without being chased by email",
                currentFocus: "Ship the beta of the field guide app to twenty testers and collect honest feedback every Friday afternoon"
            )
            let titles = [
                ("Send five personalised outreach emails to founders, each with a concrete example of a problem I solved last year", 9),
                ("Write a one-page memo on why my operations background and product sense fit a senior role at a fast-growing startup", 18),
                ("Draft the first chapter of the field guide and share it with three readers who will tell me the truth", 19),
            ]
            for (index, (title, hour)) in titles.enumerated() {
                var commitment = Commitment(title: title, schedule: .daily, checkInTime: TimeOfDay(hour: hour), createdAt: started)
                // Behind autopilot: the last few days slipped (three in a row for the first, so Koe nudges).
                for offset in 1 ... (index == 0 ? 3 : 2) {
                    let day = today.adding(days: -offset, calendar: calendar)
                    commitment.history.append(CheckIn(day: day, outcome: .notToday, at: day.date(calendar: calendar)))
                }
                state.commitments.append(commitment)
            }
            state.reset = ResetSession(startedAt: started, phase: .done, finishedAt: started)
            // A morning message saved before the wordiness budget: it stays as it was written.
            state.thread.append(ThreadMessage(
                at: now.addingTimeInterval(-9 * 3600), author: .coach,
                text: "Morning. 3 things today. Start with: \(titles[0].0).\nRemember: \(state.direction.identity)."
            ))
            state.coach.lastBriefing = today
            CoachEngine.refresh(&state, at: now, calendar: calendar)
            return state
        }

        @MainActor
        private static func seeded(_ state: LifeState) -> LifeStore {
            LifeStore.seeded(state, now: now)
        }
    }
#endif

# 0004 · What your AI knows: "Copy this into ChatGPT or Claude"

Asked by Dylan, 2026-12-07: ChatGPT already knows everything about me. We can't pull from it, "but we could have them paste a prompt that pulls all the info and feeds it to the app. Like 'copy this into chat or Claude'."

## Problem
People who use ChatGPT or Claude every day have already told them years of context: work, goals, what they complain about. Koelife starts from zero. Third-party apps can't read another assistant's memory, so the person has to carry it over.

## What we're building
1. **The prompt** (`Core/AboutYou.swift`, `AboutYouImport.prompt`). It asks the assistant to use its memory and past chats, to be honest and brutal, to say "Not sure" rather than guess, and to answer under fixed headings that follow the reset's ideas: who you are now, what you keep tolerating, what your behavior says you want, the life you're drifting into, the life you want, goals and projects, what gets in your way, what you won't sacrifice, and three moves for the next 24 hours.
   - **Fixed format** (2026-12-08, after the same prompt in one ChatGPT chat gave a profile once and "pick one of four outcomes" the next time): the reply is a filled-in template in one code block, one `LABEL: answer` line per part, moves as `time — action`, ending `END KOELIFE`. The prompt forbids questions, options and text outside the block, says to start fresh even in a chat with earlier messages, and asks for one year goal, not a list. Koe drops code fences and anything after the end marker, and a move's time becomes its check-in time (due today, or tomorrow if that time has passed).
2. **The sheet** (`FeatureReset/AboutYouSheet.swift`): the prompt, Copy the prompt, Send (share sheet, so it can go straight into the ChatGPT or Claude app), Open ChatGPT / Open Claude links, a PasteButton (no "Allow Paste" prompt) and a field for the answer. "Use this" saves it. Once saved, the sheet shows the parts Koe read, with Redo it and Forget it.
3. **Onboarding**: an optional row under the jump's first question ("Use ChatGPT or Claude a lot?"). After an import, the first-move step lists the import's first two moves before the picks' suggestions, the first one preselected.
4. **Later**: a toolbar button in the coach (`coach.aboutYou`) opens the same sheet to redo or forget it. Saving after onboarding posts a short line from Koe.
5. **Use**: the evening "Help me write it" plan agent (on device) gets a short excerpt (≤1,200 characters) as background, after the person's own answers.

## Not doing
- No ChatGPT or OpenAI API, no account linking: the person copies and pastes.
- No prefilling the reset's morning questions. The method says not to outsource that contemplation, and the import stays background.
- The raw import is never sent to the Claude proxy. Once "Set up Koe with this" applies it, the vision, identity and year goal are the person's plan like any typed answer, and Map my path sends those three fields as ADR 0003 already lists; the sheet's privacy line (`about.privacy`) says so up front.
- No share extension yet (a later step: share the reply straight from ChatGPT into Koelife).
- Imported moves never appear on the share card.

## Acceptance
- The prompt contains every heading the parser reads (`AboutYouTests.prompt`) and pins the format (`RigidImportTests.promptRules`).
- ChatGPT- and Claude-shaped fixed-format replies fill every part, set up Koe with the given times, and drop a follow-up question after the block (`RigidImportTests`).
- Replies split under the headings with loose markup (##, bold, numbered, "I"/"you", text after a colon); preamble and "Not sure" are dropped (`AboutYouTests.sections`, `.looseHeadings`).
- Moves: up to three, markers removed, and the parser understands them (`AboutYouTests.moves`).
- A paste under 80 characters saves nothing and says so; long pastes are cut at 8,000 characters (`AboutYouTests.clean`, UI `testImportFromJumpRefusesShortPaste`).
- Before onboarding the import saves quietly; after, Koe posts one line; redo replaces; forget removes; older saved data decodes (`AboutYouTests.importFlow`, `.oldDataDecodes`, `LifeStoreTests.aboutYouImport`, UI `testAboutYouFromCoachCanBeForgotten`).
- The plan agent's prompt includes the excerpt after the person's own words, and leaves it out with no import (`AgentTests.planBackground`).
- Stored only in the on-device `LifeState`; the sheet says so (`about.privacy`).

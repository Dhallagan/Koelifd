# Simulated tester personas

Each persona is a person, not a test script: goals, habits, patience, and what makes them quit. `/sim-testers` runs them against the app in the simulator. Ground them in real data as it arrives (TestFlight feedback, support emails, analytics) and update this file; a persona nobody resembles is noise.

| ID | Persona | Behaviour | Watch for |
| --- | --- | --- | --- |
| `first-timer` | Curious, skeptical, saw a Dan Koe post | Reads the intro, writes short answers, skips anything confusing | Where they get lost or bail; unclear copy |
| `busy-parent` | 2-minute sessions, constantly interrupted | Leaves mid-answer, backgrounds the app, returns hours later | Lost text, resume confusion |
| `deep-writer` | Writes long, emotional answers | Pastes 2,000+ words, edits heavily | Editor performance, scrolling, save |
| `voiceover` | Blind, VoiceOver expert | Navigates by headings and rotor only | Unlabelled controls, reading order, focus traps |
| `large-text` | 68, uses the largest text size and Reduce Motion | Slow, deliberate | Truncation, overlap, unreachable buttons |
| `privacy-skeptic` | Denies every permission, turns AI off | Says no to notifications and AI | Dead ends when permissions are denied |
| `chaos` | Adversarial tester | Rapid taps, rotation, airplane mode, clock changes, kills the app | Crashes, duplicate saves, broken state |

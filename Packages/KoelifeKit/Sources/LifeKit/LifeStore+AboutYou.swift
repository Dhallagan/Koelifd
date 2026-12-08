import Core
import Foundation

// MARK: What your assistant knows (spec 0004)

public extension LifeStore {
    /// Saves a reply pasted from ChatGPT or Claude. Returns false when it's too short to be a profile.
    @discardableResult
    func importAboutYou(_ pasted: String) -> Bool {
        var imported = false
        mutate(reschedule: false) { imported = ResetFlow.importAboutYou(pasted, into: &$0, at: self.now) }
        return imported
    }

    func removeAboutYou() {
        mutate(reschedule: false) { ResetFlow.removeAboutYou(from: &$0) }
    }

    /// What "Set up Koe with this" would write, for the sheet's review. Nil without an import.
    var importPlan: ResetFlow.ImportPlan? {
        state.aboutYou.map { ResetFlow.importPlan($0, for: state, at: now, calendar: calendar) }
    }

    /// "Set up Koe with this": the import fills the direction and its moves become commitments.
    /// Before onboarding this finishes it, so check-ins need permission, asked right after.
    @discardableResult
    func setUpFromImport() -> Int {
        let wasStarted = state.hasStarted
        var added = 0
        mutate(reschedule: false) { added = ResetFlow.setUpFromImport(&$0, at: self.now, calendar: self.calendar).count }
        refresh()
        reschedule(askingPermission: !wasStarted)
        return added
    }
}

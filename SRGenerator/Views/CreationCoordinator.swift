import Foundation
import Observation

/// Drives presentation of the multi-step character-creation wizard.
///
/// Holds the in-progress draft separately from the saved library so a half-built
/// character is never persisted until the user finishes (or explicitly saves a
/// draft). The wizard reads/writes `draft`; `RootView` presents the sheet while
/// `isPresented` is true.
@Observable
@MainActor
final class CreationCoordinator {
    /// The character currently being built, or `nil` when the wizard is closed.
    var draft: Character?
    var isPresented = false

    /// Index of the active wizard step within the ruleset's `creationSteps`.
    var stepIndex = 0

    /// Begin a brand-new character and open the wizard.
    func startNewCharacter(edition: EditionID = .shadowrun1e,
                           role: CharacterRole = .pc,
                           campaignID: UUID? = nil) {
        let ruleset = RulesetRegistry.shared.ruleset(for: edition) ?? SR1eRuleset()
        var character = ruleset.makeBlankCharacter(name: "", role: role)
        character.campaignID = campaignID
        draft = character
        stepIndex = 0
        isPresented = true
    }

    /// Re-open the wizard to keep editing an existing character's build.
    func resume(_ character: Character) {
        draft = character
        let ruleset = character.ruleset
        if let stepID = character.creation.currentStepID,
           let index = ruleset.creationSteps.firstIndex(where: { $0.id == stepID }) {
            stepIndex = index
        } else {
            stepIndex = 0
        }
        isPresented = true
    }

    func cancel() {
        draft = nil
        isPresented = false
        stepIndex = 0
    }
}

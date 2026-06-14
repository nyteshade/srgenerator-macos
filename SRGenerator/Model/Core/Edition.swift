import Foundation

/// Identifies a game edition (ruleset version).
///
/// The whole app is written to be *version-portable*: nothing outside of an
/// edition's own `Ruleset` implementation should hard-code edition-specific
/// knowledge. A persisted `Character` only carries its `EditionID`; the matching
/// `Ruleset` is resolved at runtime from `RulesetRegistry`. Adding a future
/// edition (2nd, 3rd, …) means registering a new `Ruleset` — no changes to the
/// model, persistence, or UI layers.
struct EditionID: RawRepresentable, Hashable, Codable, CustomStringConvertible {
    let rawValue: String

    init(rawValue: String) { self.rawValue = rawValue }
    init(_ rawValue: String) { self.rawValue = rawValue }

    var description: String { rawValue }

    /// Shadowrun, First Edition (1989). The only edition implemented today.
    static let shadowrun1e = EditionID("shadowrun-1e")
}

/// Runtime registry mapping `EditionID` → concrete `Ruleset`.
///
/// This is the single seam through which n-editions are supported. The app asks
/// the registry for the ruleset that interprets a given character; new editions
/// register themselves here and everything else keeps working unchanged.
final class RulesetRegistry {
    static let shared = RulesetRegistry()

    private var rulesets: [EditionID: any Ruleset] = [:]

    private init() {
        register(SR1eRuleset())
    }

    func register(_ ruleset: any Ruleset) {
        rulesets[ruleset.editionID] = ruleset
    }

    /// All registered editions, ready to populate an edition picker.
    var availableEditions: [any Ruleset] {
        rulesets.values.sorted { $0.displayName < $1.displayName }
    }

    /// The ruleset for an edition, or `nil` if that edition isn't installed.
    func ruleset(for edition: EditionID) -> (any Ruleset)? {
        rulesets[edition]
    }

    /// The ruleset for a character. Falls back to the default edition so an
    /// unknown/older document still opens in a usable (if approximate) state.
    func ruleset(for character: Character) -> any Ruleset {
        rulesets[character.editionID] ?? rulesets[.shadowrun1e] ?? SR1eRuleset()
    }
}

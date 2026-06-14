import SwiftUI

/// The multi-step character-creation wizard.
///
/// The step *sequence* comes from the character's `Ruleset.creationSteps`, so
/// each edition can present its own flow. The wizard edits the live draft held by
/// `CreationCoordinator`; on completion it stamps the character complete and hands
/// it back via `onFinish` for the library to persist.
struct CreationWizardView: View {
    @Environment(CreationCoordinator.self) private var creation
    @Environment(\.dismiss) private var dismiss

    /// Called with the finished character when the user taps Finish.
    let onFinish: (Character) -> Void

    var body: some View {
        @Bindable var creation = creation

        if let draft = Binding($creation.draft) {
            wizard(draft, coordinator: creation)
        } else {
            // No draft — nothing to show; close.
            Color.clear.onAppear { dismiss() }
        }
    }

    @ViewBuilder
    private func wizard(_ character: Binding<Character>, coordinator: CreationCoordinator) -> some View {
        let ruleset = character.wrappedValue.ruleset
        let steps = ruleset.creationSteps
        let index = min(coordinator.stepIndex, steps.count - 1)
        let step = steps[index]
        let issues = ruleset.validate(character.wrappedValue)
        let stepIssues = issues.filter { $0.stepID == step.id }
        let blockingErrors = issues.contains { $0.severity == .error }

        VStack(spacing: 0) {
            header(steps: steps, currentIndex: index, ruleset: ruleset, character: character.wrappedValue)
            Divider()

            HStack(alignment: .top, spacing: 0) {
                StepRail(steps: steps, currentIndex: index) { coordinator.stepIndex = $0 }
                    .frame(width: 200)
                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(step.title).font(.title2.weight(.semibold))
                            Text(step.subtitle).foregroundStyle(.secondary)
                        }

                        stepContent(step.id, character: character, ruleset: ruleset)

                        if !stepIssues.isEmpty {
                            SectionCard(title: "Check", systemImage: "exclamationmark.triangle") {
                                ValidationListView(issues: stepIssues)
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Divider()
            footer(character: character, coordinator: coordinator, steps: steps,
                   index: index, blockingErrors: blockingErrors)
        }
        .frame(minWidth: 980, idealWidth: 1040, minHeight: 600)
    }

    // MARK: Header

    private func header(steps: [CreationStepDescriptor], currentIndex: Int,
                        ruleset: any Ruleset, character: Character) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("Create Character").font(.headline)
                Text("\(ruleset.displayName) · Step \(currentIndex + 1) of \(steps.count)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Cancel") { creation.cancel(); dismiss() }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: Footer

    private func footer(character: Binding<Character>, coordinator: CreationCoordinator,
                        steps: [CreationStepDescriptor], index: Int,
                        blockingErrors: Bool) -> some View {
        HStack {
            Button("Back") { coordinator.stepIndex = max(0, index - 1) }
                .disabled(index == 0)

            Spacer()

            // Persist progress so a closed wizard can be resumed later.
            Button("Save Draft") {
                character.wrappedValue.creation.currentStepID = steps[index].id
                onFinish(character.wrappedValue)
                creation.cancel()
                dismiss()
            }

            if index < steps.count - 1 {
                Button("Next") {
                    character.wrappedValue.creation.currentStepID = steps[min(index + 1, steps.count - 1)].id
                    coordinator.stepIndex = min(steps.count - 1, index + 1)
                }
                .keyboardShortcut(.defaultAction)
            } else {
                Button("Finish") {
                    var finished = character.wrappedValue
                    finished.creation.isComplete = true
                    finished.creation.currentStepID = nil
                    onFinish(finished)
                    creation.cancel()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(blockingErrors)
                .help(blockingErrors ? "Resolve the errors before finishing." : "")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: Step content router

    @ViewBuilder
    private func stepContent(_ stepID: String, character: Binding<Character>, ruleset: any Ruleset) -> some View {
        switch stepID {
        case "priorities":
            PriorityStep(character: character, ruleset: ruleset)
        case "metatype":
            MetatypeStep(character: character, ruleset: ruleset)
        case "magic":
            MagicStep(character: character, ruleset: ruleset)
        case "attributes":
            AttributesSection(character: character, ruleset: ruleset)
        case "skills":
            SkillsSection(character: character, ruleset: ruleset)
        case "resources":
            ResourcesSection(character: character, ruleset: ruleset)
        case "identity":
            IdentityStep(character: character)
        case "review":
            ReviewStep(character: character.wrappedValue, ruleset: ruleset)
        default:
            Text("Unknown step.").foregroundStyle(.secondary)
        }
    }
}

// MARK: - Step rail

private struct StepRail: View {
    let steps: [CreationStepDescriptor]
    let currentIndex: Int
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { offset, step in
                Button {
                    onSelect(offset)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: offset < currentIndex ? "checkmark.circle.fill" : step.systemImage)
                            .foregroundStyle(offset == currentIndex ? Color.accentColor : (offset < currentIndex ? .green : .secondary))
                            .frame(width: 20)
                        Text(step.title)
                            .foregroundStyle(offset == currentIndex ? .primary : .secondary)
                        Spacer()
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(offset == currentIndex ? Color.accentColor.opacity(0.12) : .clear,
                                in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(12)
    }
}

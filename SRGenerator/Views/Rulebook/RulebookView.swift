import SwiftUI
import AppKit

/// The rulebook assistant: a semantic search panel over the embedded SR1e
/// rulebook index. Shown as an inspector beside the character sheet so rules
/// look-ups sit next to the character you're editing.
struct RulebookView: View {
    @Environment(RulebookService.self) private var rulebook

    @State private var query = ""
    @State private var showingSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            searchBar
            Divider()
            resultsList
            Divider()
            footer
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            Label("Rulebook", systemImage: "books.vertical.fill")
                .font(.headline)
            Spacer()
            Button {
                showingSettings.toggle()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help("Rulebook source settings")
            .popover(isPresented: $showingSettings, arrowEdge: .bottom) {
                RulebookSettingsView()
            }
        }
        .padding(12)
    }

    // MARK: Search

    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search the rulebook…", text: $query)
                .textFieldStyle(.plain)
                .onSubmit { Task { await rulebook.search(query) } }
            if rulebook.isBusy {
                ProgressView().controlSize(.small)
            } else if !query.isEmpty {
                Button {
                    query = ""
                    Task { await rulebook.search("") }
                } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                    .buttonStyle(.borderless)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: Results

    private var resultsList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if rulebook.results.isEmpty {
                    emptyState
                } else {
                    ForEach(rulebook.results) { hit in
                        RulebookHitCard(hit: hit)
                    }
                }
            }
            .padding(12)
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 6) {
            if rulebook.lastQuery.isEmpty {
                Text("Ask about attributes, metatypes, magic, gear, or creation.")
                    .foregroundStyle(.secondary)
                suggestionChips
            } else {
                Text("No matches for “\(rulebook.lastQuery)”.")
                    .foregroundStyle(.secondary)
                Text("Try importing the full rulebook text for richer results.")
                    .font(.caption).foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private var suggestionChips: some View {
        let suggestions = ["Troll attributes", "Combat Pool", "Essence and Magic", "Priority system"]
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(suggestions, id: \.self) { suggestion in
                Button {
                    query = suggestion
                    Task { await rulebook.search(suggestion) }
                } label: {
                    Label(suggestion, systemImage: "sparkle.magnifyingglass").font(.callout)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.top, 4)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                importRulebook()
            } label: {
                Label("Import Rulebook…", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(.borderless)
            Spacer()
            Text(rulebook.status)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @MainActor
    private func importRulebook() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.plainText, .text]
        panel.allowsOtherFileTypes = true
        panel.prompt = "Import"
        panel.message = "Choose a plain-text or Markdown rulebook file to index."
        if panel.runModal() == .OK, let url = panel.url {
            Task { await rulebook.ingestFile(at: url) }
        }
    }
}

/// One search result.
private struct RulebookHitCard: View {
    let hit: RulebookHit

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(hit.chunk.title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if hit.chunk.source == .seed {
                    TagChip(text: "mechanics", tint: .secondary)
                }
                Text(String(format: "%.0f%%", max(0, hit.score) * 100))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            Text(hit.chunk.text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let category = hit.chunk.category {
                TagChip(text: category, tint: .accentColor)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator, lineWidth: 0.5))
    }
}

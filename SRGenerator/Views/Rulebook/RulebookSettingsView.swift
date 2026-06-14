import SwiftUI

/// Settings popover for the rulebook backend: choose the on-device vector index
/// or a SurrealDB instance, and configure the SurrealDB connection.
struct RulebookSettingsView: View {
    @Environment(RulebookService.self) private var rulebook

    var body: some View {
        @Bindable var rulebook = rulebook

        Form {
            Section("Index Backend") {
                Picker("Source", selection: Binding(
                    get: { rulebook.backend },
                    set: { newValue in Task { await rulebook.setBackend(newValue) } }
                )) {
                    Text("On-device vector index").tag(RulebookService.Backend.local)
                    Text("SurrealDB").tag(RulebookService.Backend.surreal)
                }
                .pickerStyle(.radioGroup)

                Text(rulebook.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if rulebook.backend == .surreal {
                Section("SurrealDB Connection") {
                    TextField("Host", text: $rulebook.surrealConfig.host)
                    TextField("Port", value: $rulebook.surrealConfig.port, format: .number)
                    TextField("Namespace", text: $rulebook.surrealConfig.namespace)
                    TextField("Database", text: $rulebook.surrealConfig.database)
                    TextField("Username", text: $rulebook.surrealConfig.username)
                    SecureField("Password", text: $rulebook.surrealConfig.password)
                    Button("Apply & Reconnect") {
                        rulebook.persistSurrealConfig()
                        Task { await rulebook.setBackend(.surreal) }
                    }
                }

                Section {
                    Text("Run a local instance, e.g.:\nsurreal start --user root --pass root rocksdb:~/SRGenerator/rulebook.db")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.tertiary)
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 340)
        .frame(maxHeight: 460)
    }
}

import AgenticCore
import SwiftUI

/// Hooks for Claude Code and Codex, and the custom agents that can be chosen for a tab.
struct AgentSettings: View {
    @AppStorage("tab.agent1") private var agent1 = "claude"
    @AppStorage("tab.agent2") private var agent2 = "codex"
    @State private var customAgents = CustomAgent.saved
    @State private var editing: EditedAgent?
    @State private var codexRules = CodexAllowRuleStore().load()

    /// The sheet's subject: a new agent or an existing one.
    private struct EditedAgent: Identifiable {
        var agent: CustomAgent
        var isNew: Bool
        var id: String { isNew ? "" : agent.id }
    }

    var body: some View {
        Form {
            Section {
                HookRow(dialect: .claude)
                HookRow(dialect: .codex)
            } header: {
                Text("Hooks")
            } footer: {
                Text("Codex: neue Hooks einmal unter /hooks bestätigen.")
                    .help("Bei Zeitüberschreitung lehnt Agentic für Codex ab.")
            }

            Section {
                if codexRules.isEmpty {
                    Text("Keine").foregroundStyle(.secondary)
                }
                ForEach(codexRules) { rule in
                    HStack {
                        Text(rule.title)
                        Spacer()
                        Button {
                            try? CodexAllowRuleStore().remove(rule)
                            codexRules = CodexAllowRuleStore().load()
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Freigabe entfernen")
                    }
                    .help(rule.directory)
                }
            } header: {
                Text("Codex: immer erlaubt")
            }

            Section("Eigene Agents") {
                ForEach(customAgents) { agent in
                    HStack {
                        Circle().fill(agent.swiftUIColor).frame(width: 9, height: 9)
                        Text(agent.name)
                        Text(agent.id).foregroundStyle(.secondary).font(.callout.monospaced())
                        Spacer()
                        Menu {
                            Button("Bearbeiten …") { editing = EditedAgent(agent: agent, isNew: false) }
                            Button("Entfernen", role: .destructive) { remove(agent) }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                }
                Button {
                    let color = CustomAgent.palette[customAgents.count % CustomAgent.palette.count]
                    editing = EditedAgent(agent: CustomAgent(id: "", name: "", color: color), isNew: true)
                } label: {
                    Label("Agent hinzufügen …", systemImage: "plus")
                }
            }
        }
        .formStyle(.grouped)
        .frame(height: 460)
        .onAppear { codexRules = CodexAllowRuleStore().load() }
        .sheet(item: $editing) { edited in
            CustomAgentEditor(
                agent: edited.agent, isNew: edited.isNew,
                others: customAgents.filter { $0.id != edited.agent.id || edited.isNew },
                onSave: { save($0, replacing: edited.isNew ? nil : edited.agent.id) },
                onCancel: { editing = nil }
            )
        }
    }

    private func save(_ agent: CustomAgent, replacing oldID: String?) {
        if let oldID, let index = customAgents.firstIndex(where: { $0.id == oldID }) {
            customAgents[index] = agent
            if agent1 == oldID { agent1 = agent.id }
            if agent2 == oldID { agent2 = agent.id }
        } else {
            customAgents.append(agent)
        }
        CustomAgent.save(customAgents)
        editing = nil
    }

    private func remove(_ agent: CustomAgent) {
        customAgents.removeAll { $0.id == agent.id }
        CustomAgent.save(customAgents)
        if agent1 == agent.id { agent1 = IslandTab.agent1.defaultAgent ?? "claude" }
        if agent2 == agent.id { agent2 = IslandTab.agent2.defaultAgent ?? "codex" }
    }
}

/// Which agent a tab shows.
struct AgentPicker: View {
    let title: String
    let systemImage: String
    @Binding var agent: String
    let customAgents: [CustomAgent]

    var body: some View {
        Picker(selection: $agent) {
            Text("Claude").tag("claude")
            Text("Codex").tag("codex")
            if !customAgents.isEmpty {
                Divider()
                ForEach(customAgents) { Text($0.name).tag($0.id) }
            }
            // A value from an older version, e.g. a typed name without a saved agent.
            if !CustomAgent.builtInIDs.contains(agent), !customAgents.contains(where: { $0.id == agent }) {
                Text(agent).tag(agent)
            }
        } label: {
            Label(title, systemImage: systemImage)
        }
    }
}

/// Creates or edits one custom agent and shows how to connect it.
private struct CustomAgentEditor: View {
    @State var agent: CustomAgent
    let isNew: Bool
    let others: [CustomAgent]
    let onSave: (CustomAgent) -> Void
    let onCancel: () -> Void

    private var idProblem: String? {
        agent.id.isEmpty && !isNew ? nil : CustomAgent.problem(withID: agent.id, existing: others)
    }

    private var color: Binding<Color> {
        Binding {
            agent.swiftUIColor
        } set: { color in
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
            agent.color = CustomAgent.hex(red: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isNew ? "Eigener Agent" : agent.name).font(.headline)
            Form {
                TextField("Name", text: $agent.name, prompt: Text("z. B. Deploy-Bot"))
                TextField("Kennung", text: $agent.id, prompt: Text("z. B. deploy-bot"))
                    .font(.body.monospaced())
                if let idProblem, !agent.id.isEmpty {
                    Text(idProblem).font(.caption).foregroundStyle(.orange)
                }
                ColorPicker("Farbe", selection: color, supportsOpacity: false)
            }
            .formStyle(.columns)

            Text("Anbindung").font(.subheadline.bold())
            Text("Der Agent meldet sich mit seiner Kennung über agentic-bridge (mehr in docs/protocol.md).")
                .font(.caption)
                .foregroundStyle(.secondary)
            ConnectionSnippet(text: snippet)

            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel, action: onCancel).keyboardShortcut(.cancelAction)
                Button("Sichern") {
                    agent.name = agent.name.trimmingCharacters(in: .whitespaces)
                    if agent.name.isEmpty { agent.name = agent.id }
                    onSave(agent)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(CustomAgent.problem(withID: agent.id, existing: others) != nil)
            }
        }
        .padding()
        .frame(width: 560)
    }

    private var snippet: String {
        let bridge = Bundle.main.executableURL!.deletingLastPathComponent().appending(path: "agentic-bridge").path
        let id = agent.id.isEmpty ? "deploy-bot" : agent.id
        return """
            BRIDGE='\(bridge)'

            # Anfrage stellen, wartet auf die Antwort
            "$BRIDGE" request --agent \(id) --session "$$" --cwd "$PWD" \\
              --title "Deploy" --detail "Produktion aktualisieren?"

            # Status melden: started, promptSubmitted, toolStarted, stopped, ended
            "$BRIDGE" event --agent \(id) --session "$$" --cwd "$PWD" --kind started

            # Socket für direkte Anbindung: \(BridgeSocket.defaultPath)
            """
    }
}

private struct ConnectionSnippet: View {
    let text: String

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            ScrollView(.horizontal) {
                Text(text)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary, in: .rect(cornerRadius: 6))
            Button("Aufrufe kopieren") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
            .controlSize(.small)
        }
    }
}

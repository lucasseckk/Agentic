import AgenticCore
import EventKit
import SwiftUI

/// Music source and the calendars the Home tab shows.
struct HomeSettings: View {
    @AppStorage(MusicSource.defaultsKey) private var musicSource = MusicSource.automatic

    var body: some View {
        Form {
            Section {
                Picker("Musikquelle", selection: $musicSource) {
                    ForEach(MusicSource.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            } footer: {
                Text("Automatisch zeigt die App, die gerade spielt; spielen beide, die zuletzt gestartete.")
            }
            CalendarSelection()
        }
        .formStyle(.grouped)
    }
}

private struct CalendarSelection: View {
    @State private var hiddenIDs = Set(UserDefaults.standard.stringArray(forKey: CalendarService.hiddenCalendarIDsKey) ?? [])

    private var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    var body: some View {
        let calendars = CalendarService.eventStore.calendars(for: .event)
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        let sources = Array(Set(calendars.map(\.source.title))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        Group {
            if hasAccess {
                ForEach(sources, id: \.self) { source in
                    Section(calendars.count == sources.count ? "Kalender" : source) {
                        ForEach(calendars.filter { $0.source.title == source }, id: \.calendarIdentifier) { calendar in
                            Toggle(isOn: binding(for: calendar.calendarIdentifier)) {
                                Label {
                                    Text(calendar.title)
                                } icon: {
                                    Circle().fill(Color(nsColor: calendar.color)).frame(width: 9, height: 9)
                                }
                            }
                        }
                    }
                }
            } else {
                Section("Kalender") {
                    Text("Agentic hat keinen Zugriff auf deine Kalender.")
                        .foregroundStyle(.secondary)
                    Button("Systemeinstellungen öffnen …") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }
            }
        }
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding {
            !hiddenIDs.contains(id)
        } set: { visible in
            if visible { hiddenIDs.remove(id) } else { hiddenIDs.insert(id) }
            UserDefaults.standard.set(hiddenIDs.sorted(), forKey: CalendarService.hiddenCalendarIDsKey)
        }
    }
}

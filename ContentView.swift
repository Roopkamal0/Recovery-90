import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var store: RecoveryStore
    @State private var draft = DayLog(date: RecoveryStore.key(Date()))
    @State private var showingExporter = false
    @State private var showingImporter = false
    @State private var backupDocument: BackupDocument?
    @State private var alertMessage: String?
    @State private var reminderEnabled = false

    private let green = Color(red: 0.48, green: 0.88, blue: 0.61)
    private let symptomsList = ["Headache", "Irritability", "Insomnia", "Anxiety",
                                "Restlessness", "Low appetite", "Vivid dreams"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    dashboard
                    calendar
                    journal
                    milestones
                    backupSection
                    Text("A slip is information, not failure. Record it honestly and return to your plan.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
                .padding()
            }
            .background(Color(red: 0.055, green: 0.085, blue: 0.065))
            .navigationBarHidden(true)
            .onAppear(perform: loadDraft)
            .fileExporter(isPresented: $showingExporter,
                          document: backupDocument,
                          contentType: .json,
                          defaultFilename: "Recovery90-Backup") { result in
                if case .failure(let error) = result { alertMessage = error.localizedDescription }
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    try store.importBackup(from: url)
                    loadDraft()
                    alertMessage = "Backup restored successfully."
                } catch { alertMessage = "Could not restore backup: \(error.localizedDescription)" }
            }
            .alert("Recovery90", isPresented: Binding(
                get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } }
            )) { Button("OK", role: .cancel) {} } message: {
                Text(alertMessage ?? "")
            }
        }
        .tint(green)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("90 DAYS").font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundStyle(green)
            Text("WEED-FREE • CIGARETTE-FREE • STRONGER")
                .font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
            Text("Your recovery, one day at a time.")
                .font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dashboard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Recovery progress").font(.headline)
                Spacer()
                Text("\(Int(Double(store.completedDays) / 90 * 100))%")
                    .font(.headline).foregroundStyle(green)
            }
            ProgressView(value: min(Double(store.completedDays) / 90, 1))
                .tint(green)
            Text("Day \(store.currentDay) of 90 • \(store.completedDays) logged days")
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                stat("Cannabis-free", value: "\(store.cannabisStreak)", unit: "day streak")
                stat("Cigarette-free", value: "\(store.nicotineStreak)", unit: "day streak")
            }
            stat("Money saved", value: "₹\(Int(store.moneySaved))", unit: "based on your entries")
        }.padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    private func stat(_ title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold()).foregroundStyle(green)
            Text(unit).font(.caption2).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var calendar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("90-day calendar").font(.headline)
            DatePicker("Start date", selection: Binding(
                get: { store.startDate }, set: { store.setStartDate($0); loadDraft() }
            ), displayedComponents: .date)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 7) {
                ForEach(1...90, id: \.self) { day in
                    let date = Calendar.current.date(byAdding: .day, value: day - 1, to: store.startDate)!
                    let log = store.logs[RecoveryStore.key(date)]
                    Button {
                        store.selectedDate = date
                        loadDraft()
                    } label: {
                        Text("\(day)")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .background(dayColor(log), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8)
                                .stroke(store.selectedDate == date ? green : .clear, lineWidth: 2))
                    }.buttonStyle(.plain)
                }
            }
            HStack(spacing: 12) {
                legend(green, "Clean day")
                legend(.orange, "Use logged")
                legend(.gray.opacity(0.3), "Not logged")
            }.font(.caption2).foregroundStyle(.secondary)
        }.padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    private func dayColor(_ log: DayLog?) -> Color {
        guard let log else { return .gray.opacity(0.22) }
        return (log.cannabisUsed || log.cigarettesUsed) ? .orange.opacity(0.75) : green.opacity(0.65)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) { Circle().fill(color).frame(width: 8, height: 8); Text(text) }
    }

    private var journal: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Daily recovery journal").font(.headline)
            DatePicker("Log date", selection: Binding(
                get: { store.selectedDate }, set: { store.selectedDate = $0; loadDraft() }
            ), displayedComponents: .date)
            Toggle("Used cannabis today", isOn: $draft.cannabisUsed)
            Toggle("Smoked cigarettes today", isOn: $draft.cigarettesUsed)
            slider("Cannabis cravings", value: $draft.cannabisCraving)
            slider("Nicotine cravings", value: $draft.nicotineCraving)
            Picker("Mood", selection: $draft.mood) {
                ForEach(["Good", "Normal", "Anxious", "Irritated", "Sad", "Low motivation"], id: \.self) {
                    Text($0)
                }
            }
            HStack {
                Text("Sleep").foregroundStyle(.secondary)
                Spacer()
                Stepper("\(draft.sleepHours, specifier: "%.1f") hours",
                        value: $draft.sleepHours, in: 0...16, step: 0.5)
            }
            Picker("Energy", selection: $draft.energy) {
                ForEach(["High", "Normal", "Low"], id: \.self) { Text($0) }
            }
            VStack(alignment: .leading, spacing: 7) {
                Text("Withdrawal symptoms").font(.subheadline)
                ForEach(symptomsList, id: \.self) { symptom in
                    Toggle(symptom, isOn: Binding(
                        get: { draft.symptoms.contains(symptom) },
                        set: { on in
                            if on && !draft.symptoms.contains(symptom) { draft.symptoms.append(symptom) }
                            if !on { draft.symptoms.removeAll { $0 == symptom } }
                        }))
                }
            }
            Picker("Exercise", selection: $draft.exercise) {
                ForEach(["Yes", "No", "Light walk"], id: \.self) { Text($0) }
            }
            field("Money saved today (₹)", text: Binding(
                get: { String(Int(draft.moneySaved)) },
                set: { draft.moneySaved = Double($0) ?? 0 }
            ), keyboard: .numberPad)
            field("Craving triggers", text: $draft.trigger)
            VStack(alignment: .leading) {
                Text("Notes / wins").font(.subheadline).foregroundStyle(.secondary)
                TextEditor(text: $draft.notes).frame(minHeight: 90)
                    .scrollContentBackground(.hidden)
                    .padding(6).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            }
            Button {
                draft.date = RecoveryStore.key(store.selectedDate)
                store.save(draft)
                alertMessage = "Daily recovery log saved."
            } label: {
                Label("Save today's log", systemImage: "checkmark.circle.fill")
                    .frame(maxWidth: .infinity).padding()
                    .background(green, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(.black).fontWeight(.bold)
            }
        }.padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    private func slider(_ title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading) {
            HStack { Text(title); Spacer(); Text("\(value.wrappedValue)/10").foregroundStyle(green) }
                .font(.subheadline)
            Slider(value: Binding(get: { Double(value.wrappedValue) },
                                  set: { value.wrappedValue = Int($0) }), in: 0...10, step: 1)
        }
    }

    private func field(_ title: String, text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            TextField(title, text: text).keyboardType(keyboard)
                .padding(11).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
        }
    }

    private var milestones: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Milestones").font(.headline)
            ForEach([(1,"First day"),(3,"Three days"),(7,"One week"),(14,"Two weeks"),
                     (30,"One month"),(60,"Two months"),(90,"90 days!")], id: \.0) { n, name in
                Label(name, systemImage: store.completedDays >= n ? "checkmark.circle.fill" : "lock.circle")
                    .foregroundStyle(store.completedDays >= n ? green : .secondary)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
            .padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    private var backupSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Privacy & backup").font(.headline)
            Text("Your journal stays on this iPhone unless you export a backup. Keep the backup somewhere private.")
                .font(.caption).foregroundStyle(.secondary)
            Button { makeBackup() } label: {
                Label("Export backup", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity).padding()
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }
            Button { showingImporter = true } label: {
                Label("Restore backup", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity).padding()
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }
            Button {
                Task {
                    do {
                        try await store.requestDailyReminder()
                        alertMessage = "Reminder permission requested. You can manage it in iPhone Settings."
                    } catch { alertMessage = error.localizedDescription }
                }
            } label: {
                Label("Enable 8 PM daily reminder", systemImage: "bell")
                    .frame(maxWidth: .infinity).padding()
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }
        }.padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    private func loadDraft() {
        draft = store.log(for: store.selectedDate)
    }

    private func makeBackup() {
        do {
            let url = try store.exportURL()
            backupDocument = BackupDocument(url: url)
            showingExporter = true
        } catch { alertMessage = error.localizedDescription }
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(url: URL) { data = (try? Data(contentsOf: url)) ?? Data() }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws { FileWrapper(regularFileWithContents: data) }
}

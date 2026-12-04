import SwiftUI

/// 13c Review: today's mixed review of learned signs, per-lesson review, review stats.
struct ReviewView: View {
    @EnvironmentObject private var progress: CourseProgress
    let onPractice: (CourseLesson) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenTitle(title: "Ulang", subtitle: "Supaya isyarat yang sudah dipelajari tetap teringat.")
                    .padding(.horizontal, 20)

                if learned.isEmpty {
                    locked.padding(.top, 24)
                } else {
                    daily.padding(.top, 24)
                    sectionLabel("Ulang per pelajaran").padding(.top, 32)
                    perLesson.padding(.top, 12)
                    sectionLabel("Kemajuan ulangan").padding(.top, 32)
                    HStack(spacing: 12) {
                        StatTile(value: "\(progress.completed.count)", label: "Pelajaran selesai")
                        StatTile(value: "\(progress.signsLearned)", label: "Isyarat dipelajari")
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
    }

    private var learned: [CourseLesson] { CourseLesson.all.filter(progress.isDone) }

    private var daily: some View {
        let words = Array(Set(learned.flatMap(\.words))).sorted()
        return PaperCard(kicker: "Ulangan harian · \(Date.now.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).locale(Locale(identifier: "id_ID"))))") {
            Text("\(words.count) isyarat").font(.system(size: 12)).foregroundStyle(Paper.secondary)
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Text("Isyarat dari \(learned.map(\.unit).first ?? "Perkenalan"), diacak.")
                        .font(.system(size: 28, weight: .bold)).tracking(-0.6)
                    Spacer()
                    HandSketch(size: 60)
                }
                SignWords(words: words)
                InkButton(title: "Mulai", fullWidth: false) { if let l = learned.first { onPractice(l) } }
                    .padding(.top, 6)
            }
            .foregroundStyle(Paper.ink)
        }
        .padding(.horizontal, 20)
    }

    private var perLesson: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(CourseLesson.all) { l in
                    let done = progress.isDone(l)
                    Button { onPractice(l) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(l.kicker).font(.system(size: 12, weight: .semibold)).foregroundStyle(Paper.secondary)
                            Text(l.sentence).font(.system(size: 17, weight: .semibold)).multilineTextAlignment(.leading)
                                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                                .frame(maxHeight: .infinity, alignment: .top)
                            HStack {
                                Text(done ? "Siap diulang" : "Selesaikan dulu").font(.system(size: 13)).foregroundStyle(Paper.secondary)
                                Spacer()
                                if done { Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                                        .frame(width: 28, height: 28).background(Paper.ink.opacity(0.06), in: Circle()) }
                            }
                        }
                        .foregroundStyle(Paper.ink)
                        .padding(14)
                        .frame(width: 216, height: 140, alignment: .topLeading)
                        .background(.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .opacity(done ? 1 : 0.5)
                    }
                    .buttonStyle(.plain)
                    .disabled(!done)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
    }

    private var locked: some View {
        PaperCard(kicker: "Ulangan harian") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Selesaikan satu pelajaran untuk membuka ulangan.")
                    .font(.system(size: 24, weight: .bold)).tracking(-0.5)
                Text("Isyarat yang sudah Anda pelajari akan diacak di sini setiap hari.")
                    .font(.system(size: 14)).foregroundStyle(Paper.secondary)
            }
            .foregroundStyle(Paper.ink)
        }
        .padding(.horizontal, 20)
    }

    private func sectionLabel(_ s: String) -> some View {
        Text(s).font(.system(size: 17, weight: .semibold)).foregroundStyle(Paper.ink).padding(.horizontal, 20)
    }
}

private struct StatTile: View {
    let value: String
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.system(size: 22, weight: .semibold))
            Text(label).font(.system(size: 13)).foregroundStyle(Paper.secondary)
        }
        .foregroundStyle(Paper.ink)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// 11 Progress: this month as a sheet of bubble wrap, one popped bubble per day practised.
struct ProgressScreen: View {
    @EnvironmentObject private var progress: CourseProgress
    let onPractice: () -> Void

    private let cal = Calendar(identifier: .gregorian)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenTitle(title: "Kemajuan", subtitle: "Satu gelembung pecah untuk tiap hari Anda berlatih.")
                    .padding(.horizontal, 20)

                bubbles.padding(.top, 20)

                HStack(spacing: 14) {
                    Image(systemName: "circle.grid.3x3.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Paper.deepGreen)
                        .frame(width: 46, height: 46)
                        .background(Paper.done.opacity(0.2), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(progress.streak)").font(.system(size: 22, weight: .semibold))
                        Text("hari berturut-turut").font(.system(size: 13)).foregroundStyle(Paper.secondary)
                    }
                    Spacer()
                    InkButton(title: "Latihan", prominent: false, fullWidth: false, action: onPractice)
                }
                .foregroundStyle(Paper.ink)
                .padding(16)
                .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .modifier(PaperShadow())
                .padding(.horizontal, 20)
                .padding(.top, -30)

                VStack(spacing: 0) {
                    row("Pelajaran selesai", "\(progress.completed.count) dari \(CourseLesson.all.count)")
                    Divider()
                    row("Isyarat dipelajari", "\(progress.signsLearned) dari \(Set(CourseLesson.all.flatMap(\.words)).count)")
                    Divider()
                    row("Hari berlatih bulan ini", "\(daysThisMonth.filter(isPractised).count)")
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
            }
            .padding(.top, 20)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack { Text(k); Spacer(); Text(v).fontWeight(.semibold) }
            .font(.system(size: 16))
            .foregroundStyle(Paper.ink)
            .padding(.vertical, 13)
    }

    private var daysThisMonth: [Date] {
        let start = cal.date(from: cal.dateComponents([.year, .month], from: .now))!
        let n = cal.range(of: .day, in: .month, for: start)!.count
        return (0..<n).map { cal.date(byAdding: .day, value: $0, to: start)! }
    }

    private func isPractised(_ d: Date) -> Bool { progress.practiceDays.contains(CourseProgress.dayKey(d)) }

    /// Monday-first grid with blanks before the 1st.
    private var bubbles: some View {
        let days = daysThisMonth
        let lead = (cal.component(.weekday, from: days[0]) + 5) % 7
        let cells: [Date?] = Array(repeating: nil, count: lead) + days.map { Optional($0) }
        let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        return VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"], id: \.self) {
                    Text($0).font(.system(size: 12, weight: .semibold)).foregroundStyle(Paper.secondary).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: cols, spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                    Bubble(day: d.map { cal.component(.day, from: $0) }, popped: d.map(isPractised) ?? false)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 40)
        .background(Paper.ink.opacity(0.03))
    }
}

private struct Bubble: View {
    let day: Int?
    let popped: Bool

    var body: some View {
        ZStack {
            if popped {
                Circle().fill(Paper.ink.opacity(0.06))
                Circle().strokeBorder(Paper.ink.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            } else {
                Circle().fill(RadialGradient(colors: [.white, Color(white: 0.9)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 1, endRadius: 30))
                Circle().strokeBorder(.white, lineWidth: 1.5)
            }
            if let day {
                Text("\(day)").font(.system(size: 13, weight: popped ? .bold : .regular))
                    .foregroundStyle(popped ? Paper.ink : Paper.faint)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .shadow(color: .black.opacity(popped ? 0 : 0.08), radius: 2, y: 1)
    }
}

/// 12 Settings.
struct SettingsView: View {
    @EnvironmentObject private var progress: CourseProgress
    @Environment(\.dismiss) private var dismiss
    @AppStorage("reminderOn") private var reminderOn = true
    @AppStorage("dailyMinutes") private var dailyMinutes = 5
    let onShowWelcome: () -> Void
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Latihan") {
                    Stepper("Target harian: \(dailyMinutes) menit", value: $dailyMinutes, in: 3...30, step: 1)
                    Toggle("Pengingat harian", isOn: $reminderOn)
                }
                Section("Privasi") {
                    Text("Video kamera diproses di iPhone ini dan tidak disimpan atau dikirim ke mana pun.")
                        .font(.footnote).foregroundStyle(Paper.secondary)
                }
                Section {
                    Button("Tampilkan layar sambutan") { dismiss(); onShowWelcome() }
                    Button("Hapus kemajuan", role: .destructive) { confirmReset = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.ground)
            .navigationTitle("Pengaturan")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Selesai") { dismiss() } } }
            .confirmationDialog("Hapus semua pelajaran yang sudah selesai?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Hapus kemajuan", role: .destructive) { progress.reset() }
            }
        }
    }
}

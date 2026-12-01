import SwiftUI

struct HomeView: View {
    var onNavigateToMeasure: () -> Void = {}

    @StateObject private var authService = AuthService.shared
    @State private var weekPostOp = 0
    @State private var daysUntilSurgery = 0
    @State private var userName = ""
    @State private var latestExtension: Measurement?
    @State private var latestFlexion: Measurement?
    @State private var isLoading = true
    @State private var isRefreshing = false
    @State private var showProfile = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.lg) {
                // Header
                header

                // Week Card
                weekCard

                // Latest Measurements Section
                measurementsSection

                // Measure Now Button
                Button(action: onNavigateToMeasure) {
                    Text("Measure Now")
                }
                .buttonStyle(PrimaryButtonStyle())

                // Last Updated
                if let timestamp = latestExtension?.timestamp ?? latestFlexion?.timestamp {
                    Text("Last updated: \(formatLastUpdate(timestamp))")
                        .font(AppTypography.caption1)
                        .foregroundColor(AppColors.textTertiary)
                }
            }
            .padding(AppSpacing.lg)
        }
        .background(AppColors.background)
        .refreshable {
            await loadData()
        }
        .task {
            await loadData()
        }
        .sheet(isPresented: $showProfile) {
            ProfileView()
        }
        .onChange(of: showProfile) { _, isShowing in
            if !isShowing {
                Task { await loadData() }
            }
        }
        .alert("Error", isPresented: .init(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Header
    private var header: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(userName.isEmpty ? String(localized: "Today") : String(localized: "Hey, \(userName)"))
                    .font(AppTypography.largeTitle)
                    .foregroundColor(AppColors.text)

                Text(DateHelpers.todayFormatted)
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textSecondary)
            }

            Spacer()

            // Avatar
            Button { showProfile = true } label: {
                Circle()
                    .fill(AppColors.surfaceLight)
                    .frame(width: 44, height: 44)
                    .overlay(
                        Text(verbatim: userName.isEmpty ? "?" : String(userName.prefix(1)).uppercased())
                            .font(AppTypography.headline)
                            .foregroundColor(AppColors.text)
                    )
            }
            .accessibilityLabel("Profile")
        }
    }

    // MARK: - Week Card
    private var weekCard: some View {
        VStack(spacing: 0) {
            if daysUntilSurgery > 0 {
                // Surgery is in the future
                Text("Surgery in")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.background.opacity(0.8))

                Text(verbatim: "\(daysUntilSurgery)")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundColor(AppColors.background)

                Text(Self.daysLabel(daysUntilSurgery))
                    .font(AppTypography.headline)
                    .foregroundColor(AppColors.background.opacity(0.9))
            } else if daysUntilSurgery == 0 && weekPostOp == 0 {
                // Surgery day
                Text("Week")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.background.opacity(0.8))

                Text(verbatim: "0")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundColor(AppColors.background)

                Text("Surgery Day")
                    .font(AppTypography.headline)
                    .foregroundColor(AppColors.background.opacity(0.9))
            } else {
                // Post-op
                Text("Week")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.background.opacity(0.8))

                Text(verbatim: "\(weekPostOp)")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundColor(AppColors.background)

                Text("Post-Op Recovery")
                    .font(AppTypography.headline)
                    .foregroundColor(AppColors.background.opacity(0.9))
            }
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: .infinity)
        .background(AppColors.success)
        .cornerRadius(AppRadius.lg)
    }

    // MARK: - Measurements Section
    private var measurementsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("Latest Measurements")
                .font(AppTypography.title3)
                .foregroundColor(AppColors.text)

            HStack(spacing: AppSpacing.md) {
                MeasurementCard(
                    label: MeasurementType.extension.displayName,
                    value: latestExtension.map { "\($0.angle)°" },
                    goal: String(localized: "Goal: \(MeasurementType.extension.goalAngle)°")
                )

                MeasurementCard(
                    label: MeasurementType.flexion.displayName,
                    value: latestFlexion.map { "\($0.angle)°" },
                    goal: String(localized: "Goal: \(MeasurementType.flexion.goalAngle)°")
                )
            }
        }
    }

    // MARK: - Data Loading
    private func loadData() async {
        guard let uid = authService.currentUserId else {
            isLoading = false
            return
        }

        do {
            // Get profile
            if let profile = try await FirestoreService.shared.getUserProfile(uid: uid) {
                await MainActor.run {
                    userName = profile.name
                    weekPostOp = DateHelpers.calculateWeekPostOp(from: profile.surgeryDate)
                    daysUntilSurgery = DateHelpers.daysUntilSurgery(from: profile.surgeryDate)
                }
            }

            #if DEBUG
            // UI tests and screenshots: `-testDaysUntilSurgery 5` shows the countdown card for that many days.
            if let raw = UserDefaults.standard.string(forKey: "testDaysUntilSurgery"), let days = Int(raw) {
                await MainActor.run { daysUntilSurgery = days }
            }
            #endif

            // Get measurements
            let measurements = try await FirestoreService.shared.getMeasurements(uid: uid)
            await MainActor.run {
                latestExtension = measurements.first { $0.type == .extension }
                latestFlexion = measurements.first { $0.type == .flexion }
                isLoading = false
            }
        } catch {
            print("Error loading home data: \(error)")
            await MainActor.run {
                errorMessage = String(localized: "Failed to load data. Pull to refresh to try again.")
                isLoading = false
            }
        }
    }

    /// "Day" or "Days" under the big number. The number is shown on its own line above, so this
    /// is only the word, in the form the number calls for (Russian has three forms).
    static func daysLabel(_ count: Int) -> String {
        if AppLanguage.backendCode == "ru" {
            let lastTwo = count % 100, last = count % 10
            if last == 1 && lastTwo != 11 { return String(localized: "Day") }
            if (2...4).contains(last) && !(12...14).contains(lastTwo) {
                return String(localized: "days.few", defaultValue: "Days", comment: "The word for days after a number ending in 2, 3 or 4 (Russian: \"дня\"). Same as \"Days\" in languages without this form.")
            }
            return String(localized: "Days")
        }
        return count == 1 ? String(localized: "Day") : String(localized: "Days")
    }

    private func formatLastUpdate(_ date: Date) -> String {
        let formatter = AppLanguage.dateFormatter(english: "MMM d, h:mm a", template: "MMMdjmm")
        return formatter.string(from: date)
    }
}

// MARK: - Measurement Card
struct MeasurementCard: View {
    let label: String
    let value: String?
    let goal: String

    var body: some View {
        VStack(spacing: AppSpacing.xs) {
            Text(label.uppercased())
                .font(AppTypography.footnote)
                .foregroundColor(AppColors.textSecondary)
                .tracking(1)

            Text(verbatim: value ?? "--")
                .font(.system(size: 36, weight: .bold))
                .foregroundColor(value != nil ? AppColors.text : AppColors.textTertiary)

            Text(goal)
                .font(AppTypography.caption1)
                .foregroundColor(AppColors.textTertiary)
        }
        .padding(AppSpacing.lg)
        .frame(maxWidth: .infinity)
        .background(AppColors.surface)
        .cornerRadius(AppRadius.lg)
    }
}

#Preview {
    HomeView(onNavigateToMeasure: {})
}

import SwiftUI

/// The row on the Measure tab that shows which method is in use and opens the chooser.
struct MeasureModeRow: View {
    let mode: MeasureMode
    /// True in the China mainland store, where there is nothing to choose: the row then opens
    /// the explanation of how measuring works.
    var isOnlyMethod = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: mode.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(mode == .accurate ? AppColors.primary : AppColors.textSecondary)
                    .frame(width: 22)
                    .accessibilityHidden(true)

                // With one method only, its name is enough; the word "Method" would crowd the row.
                if !isOnlyMethod {
                    Text("Method")
                        .font(AppTypography.subhead)
                        .foregroundColor(AppColors.textSecondary)
                }

                Text(mode.shortTitle)
                    .font(AppTypography.subhead.weight(.semibold))
                    .foregroundColor(AppColors.text)
                    .lineLimit(1)
                    .minimumScaleFactor(AppLanguage.isEnglish ? 0.8 : 0.7)

                if mode.isBeta { BetaTag() }

                Spacer(minLength: AppSpacing.sm)

                Text(isOnlyMethod ? String(localized: "How it works") : String(localized: "Change"))
                    .font(AppTypography.subhead)
                    .foregroundColor(AppColors.primary)
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm + 2)
            .background(AppColors.surface)
            .cornerRadius(AppRadius.md)
        }
        .accessibilityLabel("Measuring method: \(mode.spokenTitle)")
        .accessibilityHint(isOnlyMethod ? String(localized: "Shows how measuring works") : String(localized: "Opens the method chooser"))
        .accessibilityIdentifier("measureMode.row")
    }
}

/// Lets the user pick a measuring method and explains, briefly, what each one does.
struct MeasureModeSheet: View {
    /// True in the China mainland store: no choice, only the explanation.
    var onlyWholeBody = false
    @Binding var selection: MeasureMode
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                MeasureModeChooser(selection: $selection, onlyWholeBody: onlyWholeBody, onDone: { dismiss() })
                    .padding(AppSpacing.lg)
            }
            .background(AppColors.background)
            .navigationTitle("Measuring method")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
    }
}

/// The chooser's content, without the sheet around it, so it can also be rendered on its own.
struct MeasureModeChooser: View {
    @Binding var selection: MeasureMode
    /// True in the China mainland store: Whole-body mode is the one method, so there are no
    /// cards to pick from and nothing mentions Standard photo.
    var onlyWholeBody = false
    var onDone: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            if onlyWholeBody {
                Text("How measuring works")
                    .font(AppTypography.title2)
                    .foregroundColor(AppColors.text)
            } else {
                Text("How do you want to measure?")
                    .font(AppTypography.title2)
                    .foregroundColor(AppColors.text)

                Text("Both methods save to the same history. You can switch any time.")
                    .font(AppTypography.subhead)
                    .foregroundColor(AppColors.textSecondary)

                ForEach(MeasureMode.allCases) { mode in
                    modeCard(mode)
                }
            }

            howItWorks

            Button(action: onDone) {
                Text("Done")
            }
            .buttonStyle(PrimaryButtonStyle(isEnabled: true))
            .padding(.top, AppSpacing.sm)
            .accessibilityIdentifier("measureMode.done")
        }
    }

    private func modeCard(_ mode: MeasureMode) -> some View {
        let isSelected = selection == mode
        return Button(action: { selection = mode }) {
            HStack(alignment: .top, spacing: AppSpacing.md) {
                Image(systemName: mode.icon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundColor(isSelected ? AppColors.primary : AppColors.textSecondary)
                    .frame(width: 30)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    // On one line when the name and its tags fit (always, in English); otherwise
                    // the tags go under the name instead of squeezing it onto two lines.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: AppSpacing.sm) {
                            cardTitle(mode)
                            cardTags(mode)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            cardTitle(mode)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: AppSpacing.sm) {
                                cardTags(mode)
                            }
                        }
                    }
                    Text(mode.summary)
                        .font(AppTypography.subhead)
                        .foregroundColor(AppColors.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(isSelected ? AppColors.primary : AppColors.border)
                    .accessibilityHidden(true)
            }
            .padding(AppSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.surface)
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.lg)
                    .stroke(isSelected ? AppColors.primary : Color.clear, lineWidth: 2)
            )
            .cornerRadius(AppRadius.lg)
        }
        .accessibilityLabel(Text(verbatim: "\(mode.spokenTitle). \(mode.summary)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("measureMode.\(mode.rawValue)")
    }

    private func cardTitle(_ mode: MeasureMode) -> some View {
        Text(mode.title)
            .font(AppTypography.headline)
            .foregroundColor(AppColors.text)
    }

    @ViewBuilder
    private func cardTags(_ mode: MeasureMode) -> some View {
        if mode == .standard {
            tag(String(localized: "Default"))
        }
        if mode.isBeta { BetaTag() }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(AppTypography.caption2.weight(.semibold))
            .foregroundColor(AppColors.textSecondary)
            .padding(.vertical, 2)
            .padding(.horizontal, 6)
            .background(AppColors.surfaceLight)
            .cornerRadius(AppRadius.sm)
    }

    /// The "AI checks the photo" step. Never in the China mainland store, where no AI is used.
    private var showsPhotoCheckStep: Bool { KneeAnalyzer.photoCheckEnabled && !onlyWholeBody }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                Text("HOW WHOLE-BODY MODE WORKS")
                    .font(AppTypography.footnote)
                    .foregroundColor(AppColors.textSecondary)
                    .tracking(1)
                BetaTag()
            }
            .accessibilityElement(children: .combine)

            step(1, icon: "figure.stand",
                 title: String(localized: "Whole body, side-on"),
                 detail: String(localized: "Prop your phone up or ask someone to take the photo. Head to feet in the picture, with the camera looking at the side of your leg."))
            if showsPhotoCheckStep {
                step(2, icon: "checkmark.shield",
                     title: String(localized: "AI checks the photo"),
                     detail: String(localized: "It only decides whether the photo is usable, for example that your leg isn't cut off. If not, it tells you what to change."))
            }
            step(showsPhotoCheckStep ? 3 : 2, icon: "iphone",
                 title: String(localized: "Your phone measures the angle"),
                 detail: String(localized: "It marks your hip, knee and ankle and measures the angle between the lines. You see the lines on your photo and can drag a dot if one is off. Pinch the photo to zoom in."))

            Text(onlyWholeBody
                 ? String(localized: "A close-up of just your knee won't work. Get your whole body in the photo, from the side. This is for personal tracking and is not a medical device.")
                 : String(localized: "A close-up of just your knee won't work in this mode. Use Standard photo for those. Either way, this is for personal tracking and is not a medical device."))
                .font(AppTypography.footnote)
                .foregroundColor(AppColors.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.surface)
        .cornerRadius(AppRadius.lg)
        .accessibilityIdentifier("measureMode.explainer")
    }

    private func step(_ number: Int, icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(AppColors.primary)
                .frame(width: 30, alignment: .center)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "\(number). \(title)")
                    .font(AppTypography.headline)
                    .foregroundColor(AppColors.text)
                Text(detail)
                    .font(AppTypography.subhead)
                    .foregroundColor(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The small "Beta" tag shown next to the Whole-body mode name.
struct BetaTag: View {
    var body: some View {
        Text(verbatim: "Beta")
            .font(AppTypography.caption2.weight(.semibold))
            .foregroundColor(AppColors.primary)
            .padding(.vertical, 2)
            .padding(.horizontal, 6)
            .background(AppColors.primary.opacity(0.15))
            .cornerRadius(AppRadius.sm)
            .fixedSize()
            .accessibilityLabel(Text(verbatim: "Beta"))
    }
}

/// Small capsule buttons that sit on top of the camera preview.
struct CameraPillStyle: ButtonStyle {
    let isOn: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTypography.footnote.weight(.semibold))
            .foregroundColor(.white)
            .lineLimit(1)
            .fixedSize()
            .padding(.vertical, 7)
            .padding(.horizontal, 11)
            .background(isOn ? AppColors.primary : Color.black.opacity(0.55))
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

#Preview {
    MeasureModeSheet(selection: .constant(.accurate))
}

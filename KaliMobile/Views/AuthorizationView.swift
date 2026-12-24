import SwiftUI

struct AuthorizationView: View {
    @EnvironmentObject private var app: AppViewModel
    @State private var acknowledged = false

    var body: some View {
        ZStack {
            KaliBackground()
            ScrollView {
                VStack(spacing: 22) {
                    hero
                    noticeCard
                    confirmCard
                }
                .padding(.horizontal, 22)
                .padding(.top, 28)
                .padding(.bottom, 34)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var hero: some View {
        VStack(spacing: 13) {
            KaliMark(size: 88)
                .shadow(color: KaliTheme.accent.opacity(0.45), radius: 24, y: 8)
            VStack(spacing: 6) {
                Text("KALI LINUX MOBILE")
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .tracking(3.4)
                    .foregroundStyle(KaliTheme.accentBright)
                Text("Your Kali lab,\nin your pocket.")
                    .font(.system(size: 31, weight: .heavy, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(1)
                Text("A native iOS console and tool launcher for the Kali Linux host you control.")
                    .font(.system(size: 14))
                    .foregroundStyle(KaliTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            }
        }
        .padding(.top, 12)
    }

    private var noticeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 9) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(KaliTheme.success)
                Text(SafetyText.heading)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
            }

            Text(SafetyText.summary)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(KaliTheme.textPrimary.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 11) {
                ForEach(Array(SafetyText.points.enumerated()), id: \.offset) { _, point in
                    HStack(alignment: .top, spacing: 9) {
                        Circle()
                            .fill(KaliTheme.accent)
                            .frame(width: 5, height: 5)
                            .padding(.top, 6)
                        Text(point)
                            .font(.system(size: 13))
                            .foregroundStyle(KaliTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .kaliCard(padding: 18, cornerRadius: 24, glow: true)
    }

    private var confirmCard: some View {
        VStack(spacing: 14) {
            Button {
                acknowledged.toggle()
            } label: {
                HStack(alignment: .top, spacing: 11) {
                    Image(systemName: acknowledged ? "checkmark.square.fill" : "square")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(acknowledged ? KaliTheme.accentBright : KaliTheme.textTertiary)
                        .padding(.top, 1)
                    Text("I will use Kali Linux Mobile only on systems and networks I own or am explicitly authorized to test.")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(KaliTheme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(KaliTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            acknowledged ? KaliTheme.borderBright : KaliTheme.border,
                            lineWidth: 1
                        )
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Authorized use acknowledgment")
            .accessibilityValue(acknowledged ? "Checked" : "Unchecked")

            Button {
                app.acceptAuthorization()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "lock.open.fill")
                    Text("I Understand — Continue")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(KaliPrimaryButtonStyle())
            .disabled(!acknowledged)
            .opacity(acknowledged ? 1 : 0.4)

            Text("You can read this notice again at any time from Servers → Legal & safety.")
                .font(.system(size: 11))
                .foregroundStyle(KaliTheme.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 2)
    }
}

/// Compact legal notice sheet opened from the Servers tab.
struct SafetyNoticeSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                KaliBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(SafetyText.heading)
                                .font(.system(size: 22, weight: .heavy, design: .rounded))
                                .foregroundStyle(KaliTheme.textPrimary)
                            Text(SafetyText.summary)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(KaliTheme.textPrimary.opacity(0.9))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .kaliCard(padding: 18, cornerRadius: 22, glow: true)

                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(SafetyText.points.enumerated()), id: \.offset) { _, point in
                                HStack(alignment: .top, spacing: 9) {
                                    Circle()
                                        .fill(KaliTheme.accent)
                                        .frame(width: 5, height: 5)
                                        .padding(.top, 6)
                                    Text(point)
                                        .font(.system(size: 13))
                                        .foregroundStyle(KaliTheme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .kaliCard(padding: 16, cornerRadius: 20)

                        Text("This notice is a summary, not legal advice. When in doubt, get written authorization before you test.")
                            .font(.system(size: 12))
                            .foregroundStyle(KaliTheme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 2)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("Authorized Use Notice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(KaliTheme.backgroundElevated, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(KaliTheme.accentBright)
                }
            }
        }
    }
}

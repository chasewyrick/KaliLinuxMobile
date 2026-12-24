import SwiftUI
import UIKit

struct ToolDetailView: View {
    @EnvironmentObject private var app: AppViewModel
    @Environment(\.dismiss) private var dismiss

    let tool: Tool

    @State private var values: [String: String]
    @State private var errorMessage: String?
    @State private var copied = false

    init(tool: Tool) {
        self.tool = tool
        _values = State(initialValue: tool.initialValues())
    }

    // MARK: Derived command

    private var commandResult: Result<String, CommandBuildError> {
        do {
            return .success(try CommandBuilder.build(tool: tool, values: values))
        } catch let error as CommandBuildError {
            return .failure(error)
        } catch {
            return .failure(.invalid(error.localizedDescription))
        }
    }

    private var previewCommand: String? {
        if case .success(let command) = commandResult {
            return command
        }
        return nil
    }

    private var validationMessage: String? {
        if case .failure(let error) = commandResult {
            return error.errorDescription
        }
        return nil
    }

    private func currentValue(_ parameter: ToolParameter) -> String {
        values[parameter.key] ?? parameter.defaultValue
    }

    private func binding(for parameter: ToolParameter) -> Binding<String> {
        Binding(
            get: { values[parameter.key] ?? parameter.defaultValue },
            set: { values[parameter.key] = $0 }
        )
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            ZStack {
                KaliBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        heroCard
                        missingToolNotice
                        parametersCard
                        commandCard
                        examplesCard
                        notesCard
                        cautionCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
            }
            .navigationTitle(tool.name)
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
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
        }
    }

    // MARK: Hero

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(tool.category.tint.opacity(0.15))
                    Image(systemName: tool.icon)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(tool.category.tint)
                }
                .frame(width: 54, height: 54)

                VStack(alignment: .leading, spacing: 5) {
                    Text(tool.name)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                    Text(tool.summary)
                        .font(.system(size: 13))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    KaliPill(text: tool.binary, icon: "terminal.fill", color: KaliTheme.accentBright)
                    KaliPill(text: tool.category.rawValue, icon: tool.category.icon, color: tool.category.tint)
                    if tool.usesSudo {
                        KaliPill(text: "Runs with sudo", icon: "lock.fill", color: KaliTheme.warning)
                    }
                    availabilityPill
                }
                .padding(.vertical, 1)
            }
        }
        .kaliCard(padding: 16, cornerRadius: 22, glow: true)
    }

    @ViewBuilder
    private var availabilityPill: some View {
        if let availability = app.availability(for: tool.binary), app.isConnected {
            if availability.installed {
                KaliPill(text: "Installed on Kali", icon: "checkmark.circle.fill", color: KaliTheme.success)
            } else {
                KaliPill(text: "Not installed", icon: "minus.circle.fill", color: KaliTheme.textSecondary)
            }
        }
    }

    @ViewBuilder
    private var missingToolNotice: some View {
        if app.isConnected,
           let availability = app.availability(for: tool.binary),
           !availability.installed {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(KaliTheme.warning)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(tool.binary) was not detected on this host")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                    Text("You can still launch the command, but Kali will report \"command not found\" until the package is installed. Try: sudo apt install kali-linux-headless — or install the specific package for \(tool.name).")
                        .font(.system(size: 12))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(13)
            .background(KaliTheme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(KaliTheme.warning.opacity(0.26), lineWidth: 1)
            )
        }
    }

    // MARK: Parameters

    private var parametersCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader("Parameters", subtitle: "Fields marked * are required.") {
                EmptyView()
            }
            ForEach(tool.parameters) { parameter in
                parameterField(parameter)
            }
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func parameterField(_ parameter: ToolParameter) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(parameter.label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(KaliTheme.textSecondary)
                if parameter.isRequired {
                    Text("*")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(KaliTheme.accentBright)
                }
                Spacer(minLength: 4)
                if case .extra = parameter.kind {
                    Text("raw flags")
                        .font(KaliTheme.mono(9, .medium))
                        .foregroundStyle(KaliTheme.textTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.05), in: Capsule())
                }
            }

            inputView(for: parameter)

            if let help = parameter.help, !help.isEmpty {
                Text(help)
                    .font(.system(size: 11))
                    .foregroundStyle(KaliTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func inputView(for parameter: ToolParameter) -> some View {
        switch parameter.kind {
        case .choice(let options):
            choiceMenu(parameter, options: options)
        default:
            styledTextField(parameter)
        }
    }

    private func styledTextField(_ parameter: ToolParameter) -> some View {
        let axis: Axis = parameter.kind == .extra ? .vertical : .horizontal
        return TextField(parameter.placeholder, text: binding(for: parameter), axis: axis)
            .keyboardType(parameter.kind == .target ? .URL : .default)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(KaliTheme.mono(13, .medium))
            .foregroundStyle(KaliTheme.textPrimary)
            .tint(KaliTheme.accentBright)
            .lineLimit(parameter.kind == .extra ? 1...4 : 1...1)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(KaliTheme.backgroundElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(KaliTheme.border, lineWidth: 1)
            )
    }

    private func choiceMenu(_ parameter: ToolParameter, options: [String]) -> some View {
        let current = currentValue(parameter)
        return Menu {
            ForEach(options, id: \.self) { option in
                Button {
                    values[parameter.key] = option
                    errorMessage = nil
                } label: {
                    if option == current {
                        Label(option, systemImage: "checkmark")
                    } else {
                        Text(option)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(current.isEmpty ? "Select…" : current)
                    .font(KaliTheme.mono(13, .medium))
                    .foregroundStyle(KaliTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(KaliTheme.accentBright)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(KaliTheme.backgroundElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(KaliTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Command preview

    private var commandCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("COMMAND PREVIEW")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(KaliTheme.textSecondary)
                Spacer()
                Button {
                    copyCommand()
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(copied ? KaliTheme.success : KaliTheme.accentBright)
                }
                .buttonStyle(.plain)
                .disabled(previewCommand == nil)
            }

            if let command = previewCommand {
                HStack(alignment: .top, spacing: 8) {
                    Text("$")
                        .font(KaliTheme.mono(13, .bold))
                        .foregroundStyle(KaliTheme.accentBright)
                    Text(command)
                        .font(KaliTheme.mono(13, .medium))
                        .foregroundStyle(KaliTheme.textPrimary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(KaliTheme.warning)
                        .padding(.top, 1)
                    Text(validationMessage ?? "Complete the fields to build a command.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(KaliTheme.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .background(KaliTheme.consoleBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    previewCommand == nil ? KaliTheme.warning.opacity(0.35) : KaliTheme.accent.opacity(0.3),
                    lineWidth: 1
                )
        )
    }

    // MARK: Examples

    @ViewBuilder
    private var examplesCard: some View {
        if !tool.examples.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader("Examples", subtitle: "Tap one to fill in the parameters.") {
                    EmptyView()
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tool.examples) { example in
                            Button {
                                apply(example)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "wand.and.stars")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(example.name)
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(KaliTheme.accentBright)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(KaliTheme.accent.opacity(0.10), in: Capsule())
                                .overlay(
                                    Capsule().stroke(KaliTheme.accent.opacity(0.28), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .kaliCard(padding: 16, cornerRadius: 20)
        }
    }

    // MARK: Notes & caution

    @ViewBuilder
    private var notesCard: some View {
        if !tool.notes.isEmpty {
            VStack(alignment: .leading, spacing: 11) {
                SectionHeader("Field notes") {
                    EmptyView()
                }
                ForEach(Array(tool.notes.enumerated()), id: \.offset) { _, note in
                    HStack(alignment: .top, spacing: 9) {
                        Circle()
                            .fill(KaliTheme.accent)
                            .frame(width: 5, height: 5)
                            .padding(.top, 6)
                        Text(note)
                            .font(.system(size: 13))
                            .foregroundStyle(KaliTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .kaliCard(padding: 16, cornerRadius: 20)
        }
    }

    @ViewBuilder
    private var cautionCard: some View {
        if let caution = tool.caution {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(KaliTheme.warning)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Authorization reminder")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.warning)
                    Text(caution)
                        .font(.system(size: 13))
                        .foregroundStyle(KaliTheme.textPrimary.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .background(KaliTheme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(KaliTheme.warning.opacity(0.28), lineWidth: 1)
            )
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if let errorMessage {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 12))
                    Text(errorMessage)
                        .font(.system(size: 12, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(KaliTheme.danger)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if app.isConnected {
                HStack(spacing: 10) {
                    Button {
                        copyCommand()
                    } label: {
                        Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(KaliSecondaryButtonStyle())
                    .disabled(previewCommand == nil)

                    Button {
                        launch()
                    } label: {
                        Label("Run in Terminal", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(KaliPrimaryButtonStyle())
                    .disabled(previewCommand == nil)
                    .opacity(previewCommand == nil ? 0.5 : 1)
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        copyCommand()
                    } label: {
                        Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(KaliSecondaryButtonStyle())
                    .disabled(previewCommand == nil)

                    Button {
                        app.selectedTab = .settings
                        dismiss()
                    } label: {
                        Label("Connect a Server", systemImage: "server.rack")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(KaliPrimaryButtonStyle())
                }
                Text("Connect to a Kali server from the Servers tab to launch commands. You can copy the command now and run it later.")
                    .font(.system(size: 11))
                    .foregroundStyle(KaliTheme.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(KaliTheme.backgroundElevated.opacity(0.97))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(KaliTheme.border)
                .frame(height: 1)
        }
    }

    // MARK: Actions

    private func apply(_ example: ToolExample) {
        var updated = tool.initialValues()
        for (key, value) in example.values {
            updated[key] = value
        }
        values = updated
        errorMessage = nil
    }

    private func copyCommand() {
        guard let command = previewCommand else { return }
        UIPasteboard.general.string = command
        copied = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            copied = false
        }
    }

    private func launch() {
        switch commandResult {
        case .failure(let error):
            errorMessage = error.errorDescription ?? "Complete the required fields first."
        case .success(let command):
            errorMessage = nil
            app.launchInTerminal(command: command)
            dismiss()
        }
    }
}

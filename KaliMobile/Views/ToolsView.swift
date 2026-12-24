import SwiftUI

struct ToolsView: View {
    @EnvironmentObject private var app: AppViewModel
    @State private var query = ""
    @State private var selectedCategory: ToolCategory?
    @State private var selectedTool: Tool?

    init() {
#if DEBUG
        // Debug-only hook for simulator screenshots of a specific tool sheet.
        if let toolID = ProcessInfo.processInfo.environment["KALI_UI_TEST_TOOL_ID"],
           let tool = ToolCatalog.tool(id: toolID) {
            _selectedTool = State(initialValue: tool)
        }
#endif
    }

    private struct ToolGroup: Identifiable {
        let category: ToolCategory
        let tools: [Tool]
        var id: String { category.id }
    }

    private var filteredGroups: [ToolGroup] {
        let base: [Tool]
        if let selectedCategory {
            base = ToolCatalog.tools(in: selectedCategory)
        } else {
            base = ToolCatalog.all
        }
        let matches = base.filter { $0.matches(query) }

        if let selectedCategory {
            return matches.isEmpty ? [] : [ToolGroup(category: selectedCategory, tools: matches)]
        }
        return ToolCatalog.categories.compactMap { category in
            let tools = matches.filter { $0.category == category }
            return tools.isEmpty ? nil : ToolGroup(category: category, tools: tools)
        }
    }

    private var resultCount: Int {
        filteredGroups.reduce(0) { $0 + $1.tools.count }
    }

    var body: some View {
        ZStack {
            KaliBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    header
                    searchField
                    categoryStrip
                    if !app.isConnected {
                        connectNotice
                    }
                    if filteredGroups.isEmpty {
                        emptyState
                    } else {
                        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("\(resultCount) matching \(resultCount == 1 ? "tool" : "tools")")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(KaliTheme.textSecondary)
                                .padding(.horizontal, 2)
                        }
                        ForEach(filteredGroups) { group in
                            groupSection(group)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
        }
        .sheet(item: $selectedTool) { tool in
            ToolDetailView(tool: tool)
                .environmentObject(app)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ARSENAL")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(1.8)
                        .foregroundStyle(KaliTheme.accentBright)
                    Text("Tools")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                }
                Spacer()
                if app.isConnected {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(app.installedToolCount)/\(app.toolCount)")
                            .font(KaliTheme.mono(18, .bold))
                            .foregroundStyle(KaliTheme.success)
                        Text("tools ready")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(KaliTheme.textSecondary)
                    }
                    .padding(.top, 4)
                }
            }
            Text("Launch profiles for real Kali Linux tools. Commands run on your connected Kali host, never on the iPhone.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(KaliTheme.textTertiary)
            TextField("Search tools, commands, or categories", text: $query)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(KaliTheme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(KaliTheme.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .background(KaliTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(KaliTheme.border, lineWidth: 1)
        )
    }

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryChip(
                    title: "All",
                    icon: "square.grid.2x2.fill",
                    count: ToolCatalog.all.count,
                    tint: KaliTheme.accent,
                    isSelected: selectedCategory == nil
                ) {
                    selectedCategory = nil
                }
                ForEach(ToolCatalog.categories) { category in
                    categoryChip(
                        title: category.rawValue,
                        icon: category.icon,
                        count: ToolCatalog.count(in: category),
                        tint: category.tint,
                        isSelected: selectedCategory == category
                    ) {
                        selectedCategory = (selectedCategory == category) ? nil : category
                    }
                }
            }
            .padding(.horizontal, 1)
            .padding(.vertical, 2)
        }
    }

    private func categoryChip(
        title: String,
        icon: String,
        count: Int,
        tint: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        isSelected ? Color.black.opacity(0.18) : Color.white.opacity(0.07),
                        in: Capsule()
                    )
            }
            .foregroundStyle(isSelected ? Color(hex: 0x04111F) : KaliTheme.textSecondary)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(isSelected ? tint : KaliTheme.surface, in: Capsule())
            .overlay(
                Capsule().stroke(isSelected ? Color.clear : KaliTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var connectNotice: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(KaliTheme.accent.opacity(0.14))
                Image(systemName: "bolt.horizontal.circle.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(KaliTheme.accentBright)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text("Connect to see what is installed")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                Text("You can browse and copy commands now. Connect from Servers to launch them.")
                    .font(.system(size: 11))
                    .foregroundStyle(KaliTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button {
                app.selectedTab = .settings
            } label: {
                Text("Servers")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: 0x04111F))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(KaliTheme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .kaliCard(padding: 12, cornerRadius: 18)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(KaliTheme.textTertiary)
            Text("No matching tools")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
            Text("Try a different name, command, or category.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .multilineTextAlignment(.center)
            Button("Clear filters") {
                query = ""
                selectedCategory = nil
            }
            .buttonStyle(KaliSecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 18)
        .kaliCard(padding: 0, cornerRadius: 20)
    }

    // MARK: Groups

    private func groupSection(_ group: ToolGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(group.category.tint.opacity(0.15))
                    Image(systemName: group.category.icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(group.category.tint)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(group.category.rawValue)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                    Text(group.category.tagline)
                        .font(.system(size: 11))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("\(group.tools.count)")
                    .font(KaliTheme.mono(12, .bold))
                    .foregroundStyle(group.category.tint)
            }
            .padding(.top, 6)
            .padding(.horizontal, 2)

            ForEach(group.tools) { tool in
                toolCard(tool)
            }
        }
    }

    private func toolCard(_ tool: Tool) -> some View {
        Button {
            selectedTool = tool
        } label: {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(tool.category.tint.opacity(0.14))
                    Image(systemName: tool.icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tool.category.tint)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(tool.name)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(KaliTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if tool.usesSudo {
                            Text("sudo")
                                .font(KaliTheme.mono(9, .bold))
                                .foregroundStyle(KaliTheme.warning)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(KaliTheme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
                        }
                        Spacer(minLength: 0)
                        installBadge(for: tool)
                    }

                    Text(tool.summary)
                        .font(.system(size: 12))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Text(tool.binary)
                            .font(KaliTheme.mono(11, .medium))
                            .foregroundStyle(KaliTheme.accentBright)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))

                        if tool.caution != nil {
                            Label("Authorized use", systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(KaliTheme.warning.opacity(0.9))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(KaliTheme.textTertiary)
                    }
                }
            }
            .kaliCard(padding: 12, cornerRadius: 18)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func installBadge(for tool: Tool) -> some View {
        if let availability = app.availability(for: tool.binary) {
            if availability.installed {
                KaliPill(text: "Ready", icon: "checkmark.circle.fill", color: KaliTheme.success)
            } else {
                KaliPill(text: "Missing", icon: "minus.circle.fill", color: KaliTheme.textTertiary)
            }
        } else if app.isConnected {
            KaliPill(text: "Checking", icon: "clock.fill", color: KaliTheme.textSecondary)
        }
    }
}

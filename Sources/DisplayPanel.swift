import AppKit
import SwiftUI

private enum PanelRoute: Equatable {
    case home
    case scale
    case allModes
    case colorHDR
    case arrangement
    case profiles
    case audioCEC
    case history

    var title: String {
        switch self {
        case .home: "BestDisplay"
        case .scale: "Масштаб"
        case .allModes: "Все режимы"
        case .colorHDR: "Цвет и HDR"
        case .arrangement: "Расположение"
        case .profiles: "Профили"
        case .audioCEC: "Звук, входы и ТВ"
        case .history: "История"
        }
    }

    var usesSelectedDisplay: Bool {
        switch self {
        case .scale, .allModes, .colorHDR, .arrangement: true
        case .home, .profiles, .audioCEC, .history: false
        }
    }

    var needsMonitorScan: Bool {
        self == .home || self == .colorHDR
    }

    var parent: Self {
        self == .allModes ? .scale : .home
    }
}

struct DisplayPanel: View {
    let manager: DisplayManager
    let dismiss: () -> Void
    let startLivePreview: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var route: PanelRoute = .home
    @State private var showHiDPIOnly = false
    @State private var filterText = ""
    @State private var virtualEditor = false
    @State private var virtualWidth = "1600"
    @State private var virtualHeight = "900"
    @State private var virtualHiDPI = true
    @State private var audio: SystemAudio?
    @State private var hdrBusy = false
    @State private var draggedDisplayID: CGDirectDisplayID?
    @State private var dragOffset: CGSize = .zero
    @State private var dragPlacement: Placement?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        GeometryReader { viewport in
            content
                .frame(width: viewport.size.width, height: viewport.size.height)
                .background(.ultraThinMaterial, in: shape)
                .overlay {
                    shape.strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.78),
                        lineWidth: 0.75
                    )
                }
                .clipShape(shape)
        }
        .onAppear {
            refreshVisibleData()
        }
        .onChange(of: manager.panelOpenCount) {
            refreshVisibleData()
        }
        .onChange(of: manager.selectedID) {
            filterText = ""
            if route == .allModes { route = .scale }
            if route.needsMonitorScan { manager.scanMonitor() }
        }
        .onChange(of: route) {
            filterText = ""
            manager.message = nil
            refreshVisibleData()
        }
        .onChange(of: manager.selected.flatMap { manager.hdrModes[$0.id] }) {
            guard !manager.isTuningHDR, route.needsMonitorScan else { return }
            manager.clearMonitor()
            manager.scanMonitor()
        }
    }

    private func refreshVisibleData() {
        if route.needsMonitorScan { manager.scanMonitor() }
        if route == .home || route == .audioCEC { readAudio() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar
            if let preview = manager.preview {
                previewBanner(preview)
                    .padding(.top, 2)
            }
            if route == .allModes, let display = manager.selected {
                modes(for: display)
            } else if route.usesSelectedDisplay && manager.selected == nil {
                ContentUnavailableView("Нет доступных дисплеев", systemImage: "display",
                                       description: Text("Подключи дисплей или открой BestDisplay после входа в macOS."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 11) {
                        switch route {
                        case .home:
                            homeView
                        case .scale:
                            if let display = manager.selected { scale(for: display) }
                        case .allModes:
                            EmptyView()
                        case .colorHDR:
                            if let display = manager.selected { colorAndHDR(for: display) }
                        case .arrangement:
                            if let display = manager.selected { arrangement(for: display) }
                        case .profiles:
                            DisplayProfilesView(manager: manager)
                        case .audioCEC:
                            audioAndDevicesView
                        case .history:
                            DisplayHistoryView(manager: manager)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 4)
                    .padding(.bottom, 14)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.top)
            }
            if let message = manager.message {
                messageToast(message)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
        .background {
            Button("") {
                if manager.preview != nil {
                    manager.revertPreview()
                } else if route != .home {
                    withAnimation(.easeOut(duration: 0.16)) { route = route.parent }
                } else {
                    dismiss()
                }
            }
            .keyboardShortcut(.escape, modifiers: [])
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: - Top Bar

    @ViewBuilder
    private var topBar: some View {
        if route == .home {
            HStack(spacing: 8) {
                if manager.screens.isEmpty {
                    Label("BestDisplay", systemImage: "display")
                        .font(.system(size: 14, weight: .semibold))
                } else {
                    displayPills
                }
                Spacer(minLength: 4)
                topIconButton("pip", label: "Картинка в картинке", help: "Выбери окно или дисплей для просмотра поверх остальных.", action: startLivePreview)
                topIconButton("clock.arrow.circlepath", label: "История", help: "Открой историю подключений и восстановления режимов.") {
                    navigate(to: .history)
                }
                settingsMenu
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)
        } else {
            HStack(spacing: 8) {
                Button {
                    navigate(to: route.parent)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Назад")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(pillBackground(selected: false), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Назад")

                Text(route.title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 4)

                if route.usesSelectedDisplay, let display = manager.selected {
                    if manager.screens.count > 1 {
                        Menu {
                            ForEach(manager.screens) { screen in
                                Button {
                                    manager.select(screen.id)
                                } label: {
                                    if screen.id == display.id {
                                        Label(screen.title, systemImage: "checkmark")
                                    } else {
                                        Text(screen.title)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: display.builtIn ? "laptopcomputer" : "display")
                                    .font(.system(size: 11))
                                Text(display.title)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 9))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(pillBackground(selected: false), in: Capsule())
                        .accessibilityLabel("Выбранный дисплей, \(display.title)")
                    } else {
                        Text(display.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
    }

    private var displayPills: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(manager.screens) { screen in
                    let selected = screen.id == manager.selectedID
                    Button {
                        manager.select(screen.id)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: screen.builtIn ? "laptopcomputer" : "display")
                                .font(.system(size: 11, weight: .semibold))
                            Text(screen.builtIn ? "Retina" : screen.title)
                                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(selected ? (colorScheme == .dark ? Color(white: 0.1) : .white) : .primary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(pillBackground(selected: selected), in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(screen.title)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .help("Выбери дисплей «\(screen.title)».")
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func pillBackground(selected: Bool) -> Color {
        if selected {
            return colorScheme == .dark ? Color.white.opacity(0.92) : Color(white: 0.14)
        }
        return colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.065)
    }

    private func topIconButton(_ symbol: String, label: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: 28, height: 28)
                .background(pillBackground(selected: false), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(help)
    }

    private var settingsMenu: some View {
        Menu {
            Button("Скопировать отчёт о дисплеях", systemImage: "doc.on.doc") {
                manager.refresh()
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(displayReport(manager.screens), forType: .string)
                manager.message = "Отчёт о дисплеях скопирован."
            }
            Button("Картинка в картинке…", systemImage: "pip", action: startLivePreview)
            if let disconnected = manager.disconnectedDisplayName {
                Button("Подключить \(disconnected)", systemImage: "display") {
                    Task { await manager.reconnectDisplay() }
                }
                .disabled(!manager.canChangeDisplayConfiguration)
            }
            Divider()
            Toggle("Запускать при входе в macOS", isOn: Binding(get: { manager.launchAtLogin }, set: { manager.setLogin($0) }))
            Button("Настройки дисплеев macOS", systemImage: "gear") { openDisplaySettings() }
                .keyboardShortcut(",", modifiers: .command)
            Divider()
            Button("Выйти из BestDisplay", systemImage: "power") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 28, height: 28)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .frame(width: 28, height: 28)
        .background(pillBackground(selected: false), in: Circle())
        .accessibilityLabel("Настройки BestDisplay")
        .help("Открой команды BestDisplay и настройки запуска.")
    }

    private func navigate(to target: PanelRoute) {
        withAnimation(.easeOut(duration: 0.16)) {
            route = target
        }
    }

    // MARK: - Home (Control Center Tiles)

    @ViewBuilder
    private var homeView: some View {
        if let display = manager.selected {
            brightnessHomeCard(for: display)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ControlTile(
                    title: "Масштаб",
                    subtitle: display.current.key.label,
                    symbol: "viewfinder",
                    tint: .cyan,
                    badge: manager.remembered[display.identity] == display.current.key ? "Запомнен" : nil
                ) { navigate(to: .scale) }

                ControlTile(
                    title: "Цвет и HDR",
                    subtitle: colorSubtitle(for: display),
                    symbol: "sparkles",
                    tint: .orange,
                    badge: manager.hdrModes[display.id] == true ? "HDR" : nil
                ) { navigate(to: .colorHDR) }

                ControlTile(
                    title: "Расположение",
                    subtitle: arrangementSubtitle(for: display),
                    symbol: "rectangle.on.rectangle",
                    tint: .purple,
                    badge: display.isMain ? "Основной" : nil
                ) { navigate(to: .arrangement) }

                let activeProfile = manager.currentProfile
                let profileApplied = activeProfile.map { $0.isApplied(to: manager.screens) } == true
                ControlTile(
                    title: "Профили",
                    subtitle: activeProfile?.name ?? "Сохранить набор",
                    symbol: "square.stack.3d.up",
                    tint: .green,
                    badge: profileApplied ? "Активен" : nil
                ) { navigate(to: .profiles) }
            }

            soundHomeCard
        } else {
            ContentUnavailableView("Нет доступных дисплеев", systemImage: "display",
                                   description: Text("Подключи дисплей или открой BestDisplay после входа в macOS."))
        }
    }

    private func brightnessHomeCard(for display: Display) -> some View {
        let brightness = manager.monitorValues[.brightness]
        let hdrEnabled = manager.hdrModes[display.id]
        let showGroup = !display.isVirtual && !display.identity.hasPrefix("session-")
            && (manager.screens.count > 1 || manager.brightnessGroup.contains(display.identity))
        let inGroup = manager.brightnessGroup.contains(display.identity)
        let dimAmount = manager.dimming[display.identity] ?? 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("Яркость")
                    .font(.system(size: 13, weight: .semibold))
                if let brightness {
                    Text(brightness.value.formatted(.percent.precision(.fractionLength(0))))
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if let hdrEnabled {
                    StatusPillToggle(
                        title: hdrEnabled ? "HDR Вкл" : "HDR",
                        isOn: hdrEnabled,
                        tint: .orange,
                        isDisabled: hdrBusy || manager.isWritingMonitor || !manager.canChangeDisplayConfiguration
                    ) { toggleHDR(to: !hdrEnabled, on: display) }
                }
                if showGroup {
                    StatusPillToggle(
                        title: "Группа",
                        isOn: inGroup,
                        tint: .green,
                        isDisabled: manager.isWritingMonitor
                    ) { manager.setBrightnessGroupMember(display, enabled: !inGroup) }
                }
                if manager.isReadingMonitor || manager.isWritingMonitor {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(manager.isReadingMonitor ? "Чтение настроек" : "Запись настроек")
                } else {
                    Button {
                        manager.scanMonitor()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Прочитать настройки")
                    .help("Обнови текущие значения яркости и DDC.")
                }
            }

            if let brightness {
                CapsuleSlider(
                    label: "Яркость \(display.title)",
                    symbol: "sun.max.fill",
                    value: brightness.value,
                    range: 0.01...1,
                    isDisabled: manager.isWritingMonitor || manager.isTuningHDR
                ) { value in
                    manager.setMonitor(.brightness, value: value)
                }
            } else if manager.isReadingMonitor {
                Text("Чтение яркости дисплея…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text(display.builtIn || display.isVirtual
                     ? "Аппаратная яркость недоступна для этого дисплея."
                     : "DDC/CI не ответил. Включи DDC/CI в меню монитора или нажми обновление.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider().opacity(0.45)

            HStack(spacing: 8) {
                Text("Затемнение")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                if dimAmount > 0 {
                    Text(dimAmount.formatted(.percent.precision(.fractionLength(0))))
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if dimAmount > 0 {
                    Button("Сбросить") { manager.dim(display.identity, by: 0) }
                        .buttonStyle(.link)
                        .font(.caption)
                }
            }
            CapsuleSlider(
                label: "Затемнение \(display.title)",
                symbol: "moon.fill",
                value: dimAmount,
                range: 0...0.8,
                liveCommit: true,
                isDisabled: display.mirrors != 0
            ) { manager.dim(display.identity, by: $0) }
        }
        .panelCardStyle()
    }

    private var soundHomeCard: some View {
        let soft = manager.softwareVolume
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text("Звук")
                    .font(.system(size: 13, weight: .semibold))
                if soft.active, let name = soft.outputName {
                    Text("\(name) · программно")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if let audio {
                    Text(audio.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Button {
                    navigate(to: .audioCEC)
                } label: {
                    HStack(spacing: 3) {
                        Text("Входы и ТВ")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Звук, видеовходы и телевизор")
            }

            if soft.active {
                HStack(spacing: 8) {
                    CapsuleSlider(
                        label: "Программная громкость",
                        symbol: "waveform",
                        value: soft.level,
                        liveCommit: true
                    ) { soft.setLevel($0) }
                    Text(soft.level.formatted(.percent.precision(.fractionLength(0))))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }
            } else if let audio {
                HStack(spacing: 8) {
                    CapsuleSlider(
                        label: "Громкость аудиовыхода",
                        symbol: audio.value < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        value: audio.value
                    ) { applyAudio(audio, level: $0) }
                    Text(audio.value.formatted(.percent.precision(.fractionLength(0))))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }
            } else {
                HStack {
                    Text("macOS не меняет громкость этого выхода.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if #available(macOS 14.2, *) {
                        Button(soft.waiting ? "Ожидание…" : "Программная") {
                            if soft.waiting { soft.stop() } else { soft.start() }
                        }
                        .controlSize(.small)
                    }
                }
            }
        }
        .panelCardStyle()
    }

    private func colorSubtitle(for display: Display) -> String {
        let icc = display.color?.title ?? "Заводской"
        let range: String
        if let hdr = manager.hdrModes[display.id] {
            range = hdr ? "HDR" : "SDR"
        } else if let edr = display.edr, edr > 1 {
            range = "EDR"
        } else {
            range = "SDR"
        }
        return "\(icc) · \(range)"
    }

    private func arrangementSubtitle(for display: Display) -> String {
        let count = manager.screens.count
        if count == 1 { return "1 дисплей" }
        let role = display.isMain ? "Основной" : "Дополнительный"
        return "\(role) · \(count) экр."
    }

    private func toggleHDR(to value: Bool, on display: Display) {
        hdrBusy = true
        Task {
            defer { hdrBusy = false }
            do { try await manager.setHDR(value, on: display) }
            catch { manager.message = error.localizedDescription }
        }
    }

    // MARK: - Preview Banner & Toast

    private func previewBanner(_ preview: DisplayPreview) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "timer")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text("Возврат через \(manager.secondsLeft) с")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                Text(preview.title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Button("Вернуть") { manager.revertPreview() }
                .controlSize(.small)
            Button("Оставить") { manager.keepPreview() }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
        }
        .padding(10)
        .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }

    private func messageToast(_ message: String) -> some View {
        HStack(spacing: 8) {
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            Button {
                manager.message = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Скрыть уведомление")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(colorScheme == .dark ? Color.black.opacity(0.24) : Color.white.opacity(0.5))
    }

    // MARK: - Scale & All Modes

    @ViewBuilder
    private func scale(for display: Display) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(display.current.key.label, systemImage: "viewfinder")
                .font(.system(size: 16, weight: .semibold))
                .monospacedDigit()
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 8) { metrics(for: display) }
                VStack(alignment: .leading, spacing: 8) { metrics(for: display) }
            }
            if let panel = display.panel, panel != display.current.key.rendering {
                Text("macOS рисует изображение в другом разрешении. Сравни, как читается текст в разных режимах.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .panelCardStyle()

        if !display.recommendations.isEmpty {
            PanelCard(title: "Сравнить масштаб") {
                ForEach(display.recommendations, id: \.1.id) { label, mode in
                    modeRow(mode, for: display, label: label)
                }
                Text("Образец текста: Размер меняется при смене масштаба. 0123456789")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }

        HStack(spacing: 8) {
            Button("Все режимы (\(display.modes.count))", systemImage: "list.bullet") {
                navigate(to: .allModes)
            }
            .help("Открой список всех разрешений и частот для выбранного дисплея.")
            .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 4)

            rememberedModeButton(for: display)
        }
        .buttonStyle(.bordered)
        .disabled(!manager.canChangeDisplayConfiguration)

        if let profile = manager.currentProfile, profile.automaticallyApplies {
            Text("При подключении применяется профиль «\(profile.name)».")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        if let saved = manager.remembered[display.identity] {
            HStack {
                Text("Сохранённый режим: \(saved.label)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if saved != display.current.key {
                    Button("Забыть режим") { manager.setRemembered(false, for: display.identity) }
                        .buttonStyle(.link)
                        .font(.caption)
                        .disabled(!manager.canChangeDisplayConfiguration)
                }
            }
        }
    }

    private func rememberedModeButton(for display: Display) -> some View {
        let saved = manager.remembered[display.identity]
        let isRemembered = saved == display.current.key
        let title = isRemembered ? "Забыть режим" : (saved == nil ? "Запомнить" : "Обновить")
        return Button(title, systemImage: isRemembered ? "pin.slash" : "pin") {
            manager.setRemembered(!isRemembered, for: display.identity)
        }
        .help(isRemembered ? "Удали сохранённый режим для этого дисплея."
            : "Сохрани текущий режим для запуска BestDisplay, подключения и пробуждения.")
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder
    private func metrics(for display: Display) -> some View {
        if display.panelSizeOptions.isEmpty {
            metric("Панель", display.panel?.label ?? "Нет данных")
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("Панель").font(.caption).foregroundStyle(.secondary)
                Menu {
                    Picker("Панель", selection: Binding(
                        get: { display.panelOverride },
                        set: { manager.setPanelSize($0, for: display.identity) }
                    )) {
                        ForEach(display.panelSizeOptions, id: \.self) { size in
                            Text(size.label).tag(Optional(size))
                        }
                        Text("Автоматически").tag(nil as Dimensions?)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    Text(display.panel?.label ?? "Нет данных")
                        .font(.callout.monospacedDigit().weight(.medium))
                }
                .menuStyle(.borderlessButton)
                .menuOrder(.fixed)
                .controlSize(.small)
                .padding(.leading, -4)
                .help("Выбери физическое разрешение дисплея для подсказок о масштабе.")
                .accessibilityLabel("Панель, \(display.panel?.label ?? "Нет данных")")
                if display.panelIsInferred {
                    Text("оценка по частоте").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        metric("Рендер macOS", display.current.key.rendering.label)
        if let edr = display.edr {
            metric("Диапазон", edr > 1 ? "EDR" : "SDR")
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.callout.monospacedDigit().weight(.medium))
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func modeRow(_ mode: ScreenMode, for display: Display, label: String? = nil) -> some View {
        let active = mode.key == display.current.key
        return HStack(spacing: 8) {
            Image(systemName: active ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(active ? Color.cyan : .secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                if let label { Text(label).font(.callout.weight(.medium)) }
                Text(mode.key.label)
                    .foregroundStyle(label == nil ? .primary : .secondary)
                    .font(label == nil ? .callout : .caption)
                    .monospacedDigit()
            }
            Spacer()
            if active {
                Text("Активен").font(.caption).foregroundStyle(.secondary)
            } else {
                Button("Проверить") { manager.tryMode(mode.key, display: display.identity) }
                    .controlSize(.small)
                    .disabled(!manager.canChangeDisplayConfiguration || display.mirrors != 0)
                    .help("Включи режим на время. Подтверди его, чтобы оставить.")
                    .accessibilityLabel("Проверить \(mode.key.label)")
            }
        }
        .padding(.vertical, 3)
    }

    private func modes(for display: Display) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("Разрешение или частота", text: $filterText)
                    .textFieldStyle(.roundedBorder)
                    .help("Введи размер, например 1920×1080, или частоту, например 60 Гц.")
                Toggle("HiDPI", isOn: $showHiDPIOnly)
                    .toggleStyle(.checkbox)
                    .help("Покажи режимы, в которых macOS рисует больше пикселей для чёткого текста.")
            }
            .padding(.horizontal, 14)

            let query = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
                .replacingOccurrences(of: "x", with: "×")
                .replacingOccurrences(of: "х", with: "×")
            let available = display.modes.filter {
                (!showHiDPIOnly || $0.key.isHiDPI) && (query.isEmpty || $0.key.label.localizedCaseInsensitiveContains(query))
            }
            if available.isEmpty {
                ContentUnavailableView("Режимы не найдены", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(available) { mode in
                            modeRow(mode, for: display)
                            Divider().opacity(0.4)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
            }
        }
    }

    // MARK: - Color & HDR

    @ViewBuilder
    private func colorAndHDR(for display: Display) -> some View {
        PanelCard(title: "HDR и XDR", detail: "Переключение HDR, тест яркости и профили XDR.") {
            DisplayHDRView(manager: manager, display: display)
        }
        .disabled(!manager.canChangeDisplayConfiguration)

        ddcDetailsCard(for: display)

        DisplayColorCard(manager: manager, display: display)
            .id(display.identity)
    }

    private func ddcDetailsCard(for display: Display) -> some View {
        let hdrEnabled = manager.hdrModes[display.id] == true
        let secondaryControls = MonitorControl.allCases.filter { $0 != .brightness && manager.monitorValues[$0] != nil }

        return PanelCard(
            title: "Настройки монитора (DDC)",
            detail: "Контраст, громкость и каналы цвета монитора. Яркость и затемнение вынесены на главный экран."
        ) {
            HStack(spacing: 8) {
                Button("Прочитать настройки", systemImage: "arrow.clockwise") { manager.scanMonitor() }
                    .disabled(manager.isReadingMonitor || manager.isWritingMonitor)
                if manager.isReadingMonitor || manager.isWritingMonitor {
                    ProgressView().controlSize(.small)
                }
            }
            if hdrEnabled {
                Text("Выключи HDR, чтобы менять контраст и цвет монитора.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if secondaryControls.isEmpty && !manager.isReadingMonitor {
                Text(display.builtIn || display.isVirtual
                     ? "Дополнительные настройки DDC недоступны для этого дисплея."
                     : "Дополнительные параметры DDC (контраст, громкость, RGB) не найдены.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(secondaryControls, id: \.self) { control in
                if let current = manager.monitorValues[control] {
                    HardwareSlider(control: control, current: current, isWriting: manager.isWritingMonitor) { value in
                        manager.setMonitor(control, value: value)
                    }
                    .id("\(display.identity)-\(control.rawValue)")
                    .disabled(manager.isTuningHDR || (control.locksInHDR && (hdrEnabled || !manager.canChangeDisplayConfiguration)))
                }
            }
            if manager.screens.count > 1, manager.monitorValues[.brightness] != nil {
                Button("Передать яркость другим дисплеям", systemImage: "sun.max") {
                    Task { await manager.syncBrightness(from: display.id) }
                }
                .disabled(manager.isWritingMonitor || manager.preview != nil)
            }
        }
    }

    // MARK: - Audio, Inputs & TV

    @ViewBuilder
    private var audioAndDevicesView: some View {
        if let audio {
            PanelCard(title: "Системная громкость", detail: audio.name) {
                HStack(spacing: 8) {
                    CapsuleSlider(
                        label: "Громкость аудиовыхода",
                        symbol: audio.value < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill",
                        value: audio.value
                    ) { applyAudio(audio, level: $0) }
                    Text(audio.value.formatted(.percent.precision(.fractionLength(0))))
                        .font(.caption.monospacedDigit())
                        .frame(width: 36, alignment: .trailing)
                }
            }
        }
        DisplaySoftwareAudioCard(manager: manager)
        if let display = manager.selected, !display.builtIn, display.location != nil {
            DisplayHardwareOptionsCard(manager: manager, display: display)
                .id(display.identity)
        }
        PanelCard(title: "HDMI-CEC") {
            HDMICECView()
        }
    }

    // MARK: - Arrangement (with Drag-and-Drop)

    @ViewBuilder
    private func arrangement(for display: Display) -> some View {
        PanelCard(title: "Схема", detail: "Нажми дисплей или перетащи дополнительный экран к нужному краю основного.") {
            layoutMap
            if let dragPlacement {
                Text("Отпусти, чтобы поставить: \(dragPlacement.rawValue.lowercased()) от основного")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if !display.isMain {
                Menu("Положение относительно основного") {
                    ForEach(Placement.allCases, id: \.self) { place in
                        Button(place.rawValue) { manager.placeSelected(place) }
                    }
                }
                .help("Укажи, через какой край основного дисплея указатель перейдёт на выбранный.")
                .disabled(!manager.canChangeDisplayConfiguration || display.mirrors != 0)
            }
            if manager.canDisconnect(display) {
                Button("Отключить дисплей", systemImage: "display") { manager.disconnect(display.id) }
                    .help("Убери выбранный дисплей из схемы, не отсоединяя кабель.")
            }
            if let disconnected = manager.disconnectedDisplayName {
                Button {
                    Task { await manager.reconnectDisplay() }
                } label: {
                    Label("Подключить \(disconnected)", systemImage: "display")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .disabled(!manager.canChangeDisplayConfiguration)
            }
            if manager.remembersCurrentLayout {
                HStack {
                    Text("Расположение запомнено.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Забыть расположение") { manager.forgetCurrentLayout() }
                        .buttonStyle(.link)
                        .font(.caption)
                        .disabled(!manager.canChangeDisplayConfiguration)
                }
            }
        }

        PanelCard(title: "Основной и поворот", detail: "Выбери основной дисплей или поверни изображение.") {
            if display.isMain {
                Label("Основной дисплей", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
                    .font(.callout)
            } else {
                Button("Сделать основным") { manager.makeSelectedMain() }
                    .disabled(!manager.canChangeDisplayConfiguration || display.mirrors != 0)
            }
            if !display.builtIn, !display.isVirtual, display.location != nil,
               BDCanRequestDisplayOrientation(), let orientation = DisplayOrientation.current(display.id) {
                Menu("Поворот: \(orientation.title)") {
                    ForEach(DisplayOrientation.allCases, id: \.self) { angle in
                        Button(angle.title) { manager.tryOrientation(angle, on: display) }
                            .disabled(angle == orientation)
                    }
                }
                .disabled(display.isInMirrorSet || !manager.canChangeDisplayConfiguration)
            }
        }

        if manager.screens.count > 1 || manager.canProtectTopology {
            PanelCard(title: "Видеоповтор", detail: "Показывает одно изображение на нескольких дисплеях.") {
                if manager.screens.count > 1 {
                    if display.isInMirrorSet {
                        Button("Отключить видеоповтор", systemImage: "display.2") { manager.stopMirroring(display.id) }
                            .disabled(!manager.canChangeDisplayConfiguration)
                    } else {
                        Menu("Выбрать источник") {
                            ForEach(manager.screens.filter { $0.id != display.id && !$0.isInMirrorSet }) { source in
                                Button(source.title) { manager.tryMirror(display.id, of: source.id) }
                            }
                        }
                        .disabled(!manager.canChangeDisplayConfiguration)
                    }
                }
                if manager.canProtectTopology {
                    Toggle("Восстанавливать поворот и видеоповтор", isOn: Binding(
                        get: { manager.protectsCurrentTopology },
                        set: { manager.setTopologyProtection($0) }
                    ))
                    .disabled(!manager.canChangeDisplayConfiguration)
                }
            }
        }

        PanelCard(title: "Виртуальный дисплей", detail: "Добавляет рабочий стол без физического дисплея. Частота 60 Гц.") {
            if manager.virtualID != nil {
                Button("Отключить виртуальный дисплей") { manager.removeVirtual() }
            } else {
                Button(virtualEditor ? "Скрыть параметры" : "Создать…") { virtualEditor.toggle() }
            }
            if virtualEditor && manager.virtualID == nil {
                HStack(spacing: 6) {
                    TextField("Ширина", text: $virtualWidth).accessibilityLabel("Ширина")
                    Text("×")
                    TextField("Высота", text: $virtualHeight).accessibilityLabel("Высота")
                    Toggle("HiDPI", isOn: $virtualHiDPI).toggleStyle(.checkbox)
                    Button("Создать") {
                        guard let width = Int(virtualWidth), let height = Int(virtualHeight) else {
                            manager.message = "Введи ширину и высоту целыми числами."
                            return
                        }
                        manager.createVirtual(width: width, height: height, hiDPI: virtualHiDPI)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .textFieldStyle(.roundedBorder)
            }
        }
        .disabled(!manager.canChangeDisplayConfiguration)
    }

    private var layoutMap: some View {
        let independent = manager.screens.filter { $0.mirrors == 0 }
        let canvas = independent.reduce(CGRect.null) { $0.union($1.bounds) }
        let mainScreen = independent.first(where: \.isMain)
        return GeometryReader { geometry in
            let scale = min((geometry.size.width - 20) / max(1, canvas.width),
                            (geometry.size.height - 20) / max(1, canvas.height))
            if !canvas.isNull, scale > 0 {
                let mainPoint: CGPoint? = mainScreen.map { screen in
                    CGPoint(x: geometry.size.width / 2 + (screen.bounds.midX - canvas.midX) * scale,
                            y: geometry.size.height / 2 + (screen.bounds.midY - canvas.midY) * scale)
                }
                ForEach(independent) { screen in
                    layoutTile(screen, canvas: canvas, scale: scale, container: geometry.size, mainPoint: mainPoint)
                }
            }
        }
        .frame(height: 118)
        .background(colorScheme == .dark ? Color.black.opacity(0.24) : Color.black.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func layoutTile(
        _ screen: Display, canvas: CGRect, scale: CGFloat, container: CGSize, mainPoint: CGPoint?
    ) -> some View {
        let selected = screen.id == manager.selectedID
        let dragging = draggedDisplayID == screen.id
        let fill: Color = selected
            ? (colorScheme == .dark ? Color.white.opacity(0.24) : Color.black.opacity(0.14))
            : (colorScheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.7))
        let stroke: Color = dragging ? .orange : (selected ? .primary.opacity(0.6) : .primary.opacity(0.18))
        let width: CGFloat = max(1, screen.bounds.width * scale - 2)
        let height: CGFloat = max(1, screen.bounds.height * scale - 2)
        let baseX: CGFloat = container.width / 2 + (screen.bounds.midX - canvas.midX) * scale
        let baseY: CGFloat = container.height / 2 + (screen.bounds.midY - canvas.midY) * scale
        let x: CGFloat = baseX + (dragging ? dragOffset.width : 0)
        let y: CGFloat = baseY + (dragging ? dragOffset.height : 0)
        let canDrag = !screen.isMain && screen.mirrors == 0 && manager.canChangeDisplayConfiguration

        return Button {
            manager.select(screen.id)
        } label: {
            VStack(spacing: 1) {
                if screen.isMain { Image(systemName: "menubar.rectangle") }
                ViewThatFits(in: .vertical) {
                    Text(screen.builtIn ? "Retina" : screen.title)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: screen.builtIn ? "laptopcomputer" : "display")
                }
            }
            .font(.caption2.weight(selected ? .semibold : .regular))
            .padding(4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(stroke, lineWidth: dragging ? 1.5 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(screen.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .frame(width: width, height: height)
        .position(x: x, y: y)
        .zIndex(dragging ? 10 : 0)
        .gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { value in
                    guard canDrag, let mainPoint else { return }
                    if draggedDisplayID != screen.id {
                        manager.select(screen.id)
                        draggedDisplayID = screen.id
                    }
                    dragOffset = value.translation
                    let dx = (baseX + value.translation.width) - mainPoint.x
                    let dy = (baseY + value.translation.height) - mainPoint.y
                    dragPlacement = abs(dx) >= abs(dy) ? (dx < 0 ? .left : .right) : (dy < 0 ? .above : .below)
                }
                .onEnded { value in
                    guard draggedDisplayID == screen.id else { return }
                    let target = dragPlacement
                    let moved = hypot(value.translation.width, value.translation.height) > 18
                    draggedDisplayID = nil
                    dragOffset = .zero
                    dragPlacement = nil
                    if moved, let target {
                        manager.placeSelected(target)
                    }
                }
        )
    }

    // MARK: - Helpers

    private func readAudio() {
        audio = SystemAudio.current()
    }

    private func applyAudio(_ audio: SystemAudio, level: Double) {
        do {
            try audio.set(level)
            readAudio()
        } catch {
            manager.message = error.localizedDescription
        }
    }

    private func openDisplaySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct HardwareSlider: View {
    let control: MonitorControl
    let current: ControlValue
    let isWriting: Bool
    let commit: (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: control.symbol)
                    .font(.system(size: 11))
                    .foregroundStyle(iconColor)
                    .accessibilityHidden(true)
                Text(control.label)
                    .font(.caption.weight(.medium))
                Spacer()
                Text(current.value.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            CapsuleSlider(
                label: control.label,
                symbol: control.symbol,
                symbolColor: sliderSymbolColor,
                value: current.value,
                isDisabled: isWriting
            ) { newValue in
                if abs(current.value - newValue) > 0.005 { commit(newValue) }
            }
        }
    }

    private var iconColor: Color {
        switch control {
        case .redGain: .red
        case .greenGain: .green
        case .blueGain: .blue
        default: .secondary
        }
    }

    private var sliderSymbolColor: Color {
        switch control {
        case .redGain: .red
        case .greenGain: .green
        case .blueGain: .blue
        default: Color(white: 0.14)
        }
    }
}

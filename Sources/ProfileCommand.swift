import AppKit

enum ProfileCommand {
    static let scheme = ProfileURL.scheme

    static func readName(from url: URL) -> String? { ProfileURL.readName(from: url) }

    @MainActor
    static func run(_ arguments: [String]) -> Int32 {
        switch arguments.first {
        case "--version" where arguments.count == 1:
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
            print("BestDisplay \(version)")
            return 0
        case "--report" where arguments.count == 1:
            let screens = displays(panelOverrides: StoredDisplaySettings.load().panelOverrides)
            print(displayReport(screens))
            return screens.isEmpty ? 1 : 0
        case "--profiles" where arguments.count == 1:
            for profile in StoredDisplaySettings.load().profiles { print(profile.name) }
            return 0
        case "--preview-profile" where arguments.count == 2:
            let name = arguments[1]
            guard StoredDisplaySettings.load().profiles.contains(where: { $0.name == name }) else {
                FileHandle.standardError.write(Data("Профиль с таким названием не найден.\n".utf8))
                return 1
            }
            var components = URLComponents()
            components.scheme = scheme
            components.host = "profile"
            components.queryItems = [URLQueryItem(name: "name", value: name)]
            guard let url = components.url, NSWorkspace.shared.open(url) else { return 1 }
            return 0
        case "--brightness":
            return runBrightness(Array(arguments.dropFirst()))
        case "--help" where arguments.count == 1:
            print(usage)
            return 0
        default:
            FileHandle.standardError.write(Data((usage + "\n").utf8))
            return 2
        }
    }

    @MainActor
    private static func runBrightness(_ args: [String]) -> Int32 {
        var percent: Int?
        var displayName: String?
        var index = 0
        while index < args.count {
            if args[index] == "--display", index + 1 < args.count {
                displayName = args[index + 1]
                index += 2
            } else if percent == nil, let value = Int(args[index]), (1...100).contains(value) {
                percent = value
                index += 1
            } else {
                FileHandle.standardError.write(Data((usage + "\n").utf8))
                return 2
            }
        }
        let screens = displays(panelOverrides: StoredDisplaySettings.load().panelOverrides)
        let targetDisplay: Display?
        if let displayName {
            targetDisplay = screens.first { $0.title.localizedCaseInsensitiveCompare(displayName) == .orderedSame }
                ?? screens.first { $0.title.localizedCaseInsensitiveContains(displayName) }
        } else {
            targetDisplay = screens.first(where: \.isMain) ?? screens.first
        }
        guard let display = targetDisplay else {
            FileHandle.standardError.write(Data("Дисплей не найден.\n".utf8))
            return 1
        }
        let title = display.title
        let target = MonitorTarget(id: display.id, identity: display.identity, location: display.location)
        let controls = MonitorControls()
        let semaphore = DispatchSemaphore(value: 0)
        final class Box: @unchecked Sendable { var status: Int32 = 1; var out = ""; var err = "" }
        let box = Box()
        Task.detached { [percent] in
            defer { semaphore.signal() }
            guard let current = await controls.brightness(of: target) else {
                box.err = "Яркость недоступна для «\(title)».\n"
                return
            }
            guard let percent else {
                box.out = "\(title): \(Int((current.value * 100).rounded()))%\n"
                box.status = 0
                return
            }
            do {
                let updated = try await controls.set(Double(percent) / 100.0, for: .brightness,
                                                     current: current, target: target)
                box.out = "\(title): \(Int((updated.value * 100).rounded()))%\n"
                box.status = 0
            } catch {
                box.err = "\(error.localizedDescription)\n"
            }
        }
        semaphore.wait()
        if !box.out.isEmpty { print(box.out, terminator: "") }
        if !box.err.isEmpty { FileHandle.standardError.write(Data(box.err.utf8)) }
        return box.status
    }

    private static let usage = """
    BestDisplay --report
    BestDisplay --profiles
    BestDisplay --preview-profile "Название профиля"
    BestDisplay --brightness [1..100] [--display "Название"]
    BestDisplay --version
    """
}

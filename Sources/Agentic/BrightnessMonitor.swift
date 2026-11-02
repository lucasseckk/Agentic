import CoreGraphics
import Foundation

/// Reads the built-in display's brightness every few seconds. macOS posts no public
/// notification for brightness changes, so it polls the private DisplayServices call;
/// if that is missing the brightness stays unknown and the island keeps its classic look.
@MainActor
final class BrightnessMonitor {
    private typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32

    private static let getBrightness: GetBrightness? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let symbol = dlsym(handle, "DisplayServicesGetBrightness")
        else { return nil }
        return unsafeBitCast(symbol, to: GetBrightness.self)
    }()

    private var timer: Timer?
    private let onChange: (Double?) -> Void
    private(set) var brightness: Double?

    init(onChange: @escaping (Double?) -> Void) {
        self.onChange = onChange
    }

    /// Polls only while the adaptive look needs it.
    var isRunning = false {
        didSet {
            guard isRunning != oldValue else { return }
            timer?.invalidate()
            timer = nil
            if isRunning {
                timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.read() }
                }
                timer?.tolerance = 0.5
                read()
            }
        }
    }

    private func read() {
        let value = Self.builtInBrightness()
        guard value != brightness else { return }
        brightness = value
        onChange(value)
    }

    /// `AGENTIC_BRIGHTNESS=0…1` fixes the brightness, e.g. to check the adaptive look.
    private static let override = ProcessInfo.processInfo.environment["AGENTIC_BRIGHTNESS"].flatMap(Double.init)

    private static func builtInBrightness() -> Double? {
        if let override { return override }
        guard let getBrightness else { return nil }
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &ids, &count) == .success,
              let builtIn = ids.prefix(Int(count)).first(where: { CGDisplayIsBuiltin($0) != 0 })
        else { return nil }
        var value: Float = 0
        guard getBrightness(builtIn, &value) == 0 else { return nil }
        return Double(value)
    }
}

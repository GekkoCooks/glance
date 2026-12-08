import Foundation

/// Delayed work, injectable so tests can run timers by hand.
@MainActor
public protocol Scheduling {
    func after(_ seconds: TimeInterval, _ work: @escaping @MainActor () -> Void)
}

public struct MainQueueScheduler: Scheduling {
    nonisolated public init() {}

    public func after(_ seconds: TimeInterval, _ work: @escaping @MainActor () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            MainActor.assumeIsolated { work() }
        }
    }
}

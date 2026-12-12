import Foundation

/// Runs one action later. Asking again while it is waiting keeps whichever time comes first, so
/// an urgent request is never held up by a leisurely one, and repeated requests run it once.
@MainActor
public final class EarliestTimer {
    private let scheduler: Scheduling
    private var pending: (job: Cancellable, time: TimeInterval)?

    public init(scheduler: Scheduling) { self.scheduler = scheduler }

    public func schedule(after delay: TimeInterval, _ action: @escaping @MainActor () -> Void) {
        let time = scheduler.now + delay
        if let pending {
            guard time < pending.time else { return }
            pending.job.cancel()
        }
        let job = scheduler.after(delay) { [weak self] in
            self?.pending = nil
            action()
        }
        pending = (job, time)
    }

    public func cancel() {
        pending?.job.cancel()
        pending = nil
    }
}

import LocalAuthentication
import SwiftUI

/// Blocco con Touch ID (o la password del Mac): all'apertura e dopo 5 minuti senza
/// toccare l'app. Copre tutte le finestre, anche i fogli aperti. Si accende in Profilo.
@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()
    private static let key = "appLock"
    private static let idleSeconds: TimeInterval = 5 * 60

    var isEnabled = UserDefaults.standard.bool(forKey: key) {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.key) }
    }
    private(set) var isLocked = false
    @ObservationIgnored private var isAsking = false
    @ObservationIgnored private var lastTouch = Date.now
    @ObservationIgnored private var covers: [NSView] = []
    @ObservationIgnored private var hasStarted = false

    static var isAvailable: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel, .mouseMoved]) { [weak self] event in
            guard let self else { return event }
            // Bloccata: la tastiera non arriva ai campi che stanno sotto.
            if isLocked { return event.type == .keyDown && !event.modifierFlags.contains(.command) ? nil : event }
            lastTouch = .now
            return event
        }
        Task {
            while true {
                try? await Task.sleep(for: .seconds(15))
                if Date.now.timeIntervalSince(lastTouch) > Self.idleSeconds { lock() }
            }
        }
        // Una finestra aperta mentre è bloccata si copre anche lei.
        Task {
            for await _ in NotificationCenter.default.notifications(named: NSWindow.didBecomeKeyNotification).map({ _ in () }) where isLocked { cover() }
        }
    }

    func lock() {
        guard isEnabled, !isLocked, Account.shared.isLive, Account.shared.state == .ready else { return }
        isLocked = true
        cover()
        if NSApp.isActive { unlock() }
    }

    func unlock() {
        guard isLocked, !isAsking else { return }
        isAsking = true
        Task {
            let context = LAContext()
            context.localizedCancelTitle = "Annulla"
            let isMe = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "sbloccare i tuoi preventivi")) ?? false
            isAsking = false
            guard isMe else { return }
            lastTouch = .now
            open()
        }
    }

    /// Anche uscendo dall'account: sotto non c'è più niente da coprire.
    func open() {
        isLocked = false
        let old = covers
        covers = []
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            old.forEach { $0.animator().alphaValue = 0 }
        } completionHandler: {
            MainActor.assumeIsolated { old.forEach { $0.removeFromSuperview() } }
        }
    }

    private func cover() {
        for window in NSApp.windows where window.isVisible {
            // Sopra a tutta la finestra, barra compresa: da lì si aprono ricerca e notifiche.
            guard let frame = window.contentView?.superview, !(window is NSSavePanel), !covers.contains(where: { $0.superview === frame }) else { continue }
            window.makeFirstResponder(nil)
            let view = NSHostingView(rootView: LockCover())
            view.frame = frame.bounds
            view.autoresizingMask = [.width, .height]
            frame.addSubview(view, positioned: .above, relativeTo: nil)
            covers.append(view)
        }
    }
}

private struct LockCover: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThickMaterial).ignoresSafeArea()
            ViewThatFits {
                VStack(spacing: 18) {
                    Image("Logo").resizable().scaledToFit().frame(width: 60, height: 60).accessibilityHidden(true)
                    Text("Dieffe è bloccata").font(.dfSerif(size: 24))
                    Button("Sblocca", systemImage: "touchid") { AppLock.shared.unlock() }
                        .buttonStyle(.glassProminent)
                        .controlSize(.extraLarge)
                }
                .padding(20)
                Image(systemName: "lock.fill").foregroundStyle(.secondary)
            }
            .buttonBorderShape(.capsule)
        }
        // Niente clic su quello che c'è sotto.
        .contentShape(.rect)
        .onTapGesture {}
    }
}

import Foundation

@MainActor
final class PlayerPresentation {
    enum MiniPlayerMode: Equatable {
        case auxiliary
        case switchFromMainWindow
    }

    enum MiniPlayerPanel: Equatable {
        case compact
        case expanded
        case lyrics
        case micro
    }

    static let videoWindowGracePeriod: Duration = .seconds(3)

    private unowned let player: PlayerService
    private var panelBeforeMicro: MiniPlayerPanel = .compact
    private var restoreMainWindowRequested = false
    private var videoWindowOpenedAt: ContinuousClock.Instant?

    init(player: PlayerService) {
        self.player = player
    }

    func openMiniPlayer(mode: MiniPlayerMode = .auxiliary) {
        if self.player.miniPlayerPanel == .micro {
            self.player.miniPlayerPanel = self.panelBeforeMicro
        }
        self.player.miniPlayerMode = mode
        self.player.isMiniPlayerVisible = true
        self.player.shouldRestoreMainWindowWhenMiniPlayerCloses = mode == .switchFromMainWindow
        self.restoreMainWindowRequested = false
    }

    func openMicroPlayer() {
        if self.player.miniPlayerPanel != .micro {
            self.panelBeforeMicro = self.player.miniPlayerPanel
        }
        self.player.miniPlayerPanel = .micro
        self.player.miniPlayerMode = .switchFromMainWindow
        self.player.isMiniPlayerVisible = true
        self.player.shouldRestoreMainWindowWhenMiniPlayerCloses = true
        self.restoreMainWindowRequested = false
    }

    @discardableResult
    func toggleMicroPlayer() -> Bool {
        guard self.player.isMiniPlayerVisible, self.player.miniPlayerPanel == .micro else {
            self.openMicroPlayer()
            return false
        }
        return self.closeMiniPlayer()
    }

    @discardableResult
    func toggleMiniPlayer(mode: MiniPlayerMode = .auxiliary) -> Bool {
        guard self.player.isMiniPlayerVisible, self.player.miniPlayerMode == mode else {
            self.openMiniPlayer(mode: mode)
            return false
        }
        return self.closeMiniPlayer()
    }

    @discardableResult
    func closeMiniPlayer() -> Bool {
        self.closeMiniPlayer(restoringMainWindow: self.player.shouldRestoreMainWindowWhenMiniPlayerCloses)
    }

    @discardableResult
    func closeMiniPlayer(restoringMainWindow: Bool) -> Bool {
        self.player.isMiniPlayerVisible = false
        self.player.isMiniPlayerMiniaturized = false
        self.player.miniPlayerMode = .auxiliary
        self.player.shouldRestoreMainWindowWhenMiniPlayerCloses = false
        self.restoreMainWindowRequested = restoringMainWindow
        return restoringMainWindow
    }

    func consumeMiniPlayerMainWindowRestoreRequest() -> Bool {
        defer { self.restoreMainWindowRequested = false }
        return self.restoreMainWindowRequested
    }

    func toggleMiniPlayerPanel() {
        self.player.miniPlayerPanel = switch self.player.miniPlayerPanel {
        case .expanded: .compact
        case .micro: self.panelBeforeMicro
        case .compact, .lyrics: .expanded
        }
    }

    func toggleQueueDisplayMode() {
        self.player.queueDisplayMode = self.player.queueDisplayMode == .popup ? .sidepanel : .popup
        self.player.session.savePreferences()
    }

    func requestArtistNavigation() {
        self.player.artistNavigationRequest = UUID()
    }

    func consumeArtistNavigationRequest(_ request: UUID) -> Bool {
        guard self.player.artistNavigationRequest == request else { return false }
        self.player.artistNavigationRequest = nil
        return true
    }

    func videoWindowDidOpen() {
        self.videoWindowOpenedAt = .now
    }

    func videoWindowDidClose() {
        self.videoWindowOpenedAt = nil
    }

    func trackDidChange() {
        let inGracePeriod = self.videoWindowOpenedAt.map { .now - $0 < Self.videoWindowGracePeriod } ?? false
        if self.player.showVideo, !inGracePeriod {
            self.player.showVideo = false
        }
    }

    func reset() {
        self.player.isMiniPlayerVisible = false
        self.player.showLyrics = false
        self.player.showQueue = false
        self.player.showVideo = false
        self.player.currentTrackHasVideo = false
    }
}

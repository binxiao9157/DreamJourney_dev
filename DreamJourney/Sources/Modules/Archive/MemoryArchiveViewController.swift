import UIKit
import UniformTypeIdentifiers

private enum ArchiveLayout {
    static let contentTopMargin: CGFloat = 8
    static let contentBottomMargin: CGFloat = 32
    static let contentStackSpacing: CGFloat = 18
    static let headerStackSpacing: CGFloat = 6
    static let headerTitleFontSize: CGFloat = 32
    static let headerSubtitleFontSize: CGFloat = 14
    static let afterHeaderSpacing: CGFloat = 24
    static let afterFeatureGridSpacing: CGFloat = 8
    static let afterRemoteCaptionSpacing: CGFloat = 24
    static let afterListSpacing: CGFloat = 32
    static let bookEntryCornerRadius: CGFloat = 26
    static let materialsHeaderSpacing: CGFloat = 6
    static let featureGridHeight: CGFloat = 140
    static let featureGridGap: CGFloat = 16
    static let featureLargeIconSize: CGFloat = 38
    static let featureSmallIconSize: CGFloat = 32
    static let featureLargePadding: CGFloat = 18
    static let featureSmallPadding: CGFloat = 14
    static let featureTileStackSpacing: CGFloat = 12
    static let primaryCTAHeight: CGFloat = 120
    static let primaryCTAIconSize: CGFloat = 56
    static let primaryCTAIconSymbolSize: CGFloat = 26
    static let primaryCTAHorizontalSafety: CGFloat = 24
    static let primaryCTAStackSpacing: CGFloat = 10
    static let primaryCTATextSpacing: CGFloat = 4
    static let primaryCTATitleFontSize: CGFloat = 17
    static let primaryCTASubtitleFontSize: CGFloat = 13
    static let timelineItemSpacing: CGFloat = 18
    static let timelineCardRadius: CGFloat = DJDesignTokens.Radius.extraLarge
    static let timelineCardInset: CGFloat = 18
    static let timelineCardTextSpacing: CGFloat = 8
    static let timelineCardBodySpacing: CGFloat = 14
    static let timelineMediaHeight: CGFloat = 132
    static let timelineMediaScrimHeight: CGFloat = 72
    static let timelinePreviewWidth: CGFloat = 54
    static let timelinePreviewHeight: CGFloat = 64
    static let timelineAudioIconSize: CGFloat = 40
    static let timelineAudioPlayerHeight: CGFloat = 44
    static let timelineAudioPlayButtonSize: CGFloat = 28
    static let timelineAudioPlayIconSize: CGFloat = 12
    static let timelinePlayerTrackHeight: CGFloat = 4
    static let timelineBadgeSpacing: CGFloat = 6
    static let chapterHeaderSpacing: CGFloat = 10
    static let chapterPlaceholderHeight: CGFloat = 96
}

private enum ArchiveKindFilter {
    case photo
    case audio
    case text
    case timeLetter
    case video

    var kind: MemoryArchiveItemKind {
        switch self {
        case .photo:
            return .photo
        case .audio:
            return .audio
        case .text:
            return .text
        case .timeLetter:
            return .timeLetter
        case .video:
            return .video
        }
    }

    var title: String {
        switch self {
        case .photo:
            return "相册影像"
        case .audio:
            return "语音档案"
        case .text:
            return "文字记忆"
        case .timeLetter:
            return "时间信件"
        case .video:
            return "视频片段"
        }
    }

    var emptyTitle: String {
        switch self {
        case .photo:
            return "还没有相册影像"
        case .audio:
            return "还没有语音档案"
        case .text:
            return "还没有文字记忆"
        case .timeLetter:
            return "还没有时间信件"
        case .video:
            return "还没有视频片段"
        }
    }

    var emptyDetail: String {
        switch self {
        case .photo:
            return "点按封存新记忆，再选择照片。"
        case .audio:
            return "语音档案入口已就位，录音创建会在真机录音验收后开放。"
        case .text:
            return "点按封存新记忆，写下一段文字描述。"
        case .timeLetter:
            return "点按封存新记忆，选择时间信件，写给未来的自己或家人。"
        case .video:
            return "视频片段仍在确认压缩、缩略图和存储策略。"
        }
    }
}

private struct OwnerTruthMediaPickerOperation {
    let mediaKind: OwnerTruthMediaKind
    let accountLease: AccountLease
    let archiveContext: DigitalHumanContext
    let allowExternalProcessing: Bool
}

final class InAppMessageCenterViewController: UIViewController {
    private enum Section: Int, CaseIterable {
        case messages
    }

    private let accountLease: AccountLease
    private let store: AuthoritativeInAppMessageCenterStore
    private let onOpenMessage: (InAppMessage, AccountLease) -> Void
    private var snapshot = AuthoritativeInAppMessageCenterSnapshot.idle

    private let tableView = UITableView(frame: .zero, style: .plain)
    private let headerStack = UIStackView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let emptyStateLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private let loadMoreButton = UIButton(type: .system)
    private lazy var markAllReadButton = UIBarButtonItem(
        image: UIImage(systemName: "checkmark.circle"),
        style: .plain,
        target: self,
        action: #selector(markAllReadTapped)
    )
    private lazy var deleteReadButton = UIBarButtonItem(
        image: UIImage(systemName: "trash"),
        style: .plain,
        target: self,
        action: #selector(deleteReadTapped)
    )

    init(
        accountLease: AccountLease,
        store: AuthoritativeInAppMessageCenterStore = .shared,
        onOpenMessage: @escaping (InAppMessage, AccountLease) -> Void
    ) {
        self.accountLease = accountLease
        self.store = store
        self.onOpenMessage = onOpenMessage
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "消息中心"
        view.backgroundColor = DJDesignTokens.Color.background
        markAllReadButton.accessibilityLabel = "全部标为已读"
        deleteReadButton.accessibilityLabel = "删除已读消息"
        navigationItem.rightBarButtonItems = [deleteReadButton, markAllReadButton]
        configureHeader()
        configureTableView()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(messageCenterDidUpdate),
            name: .djInAppMessageCenterDidUpdate,
            object: store
        )
        render(store.snapshot(for: accountLease))
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
        refreshMessages()
    }

    private func configureHeader() {
        headerStack.axis = .vertical
        headerStack.alignment = .fill
        headerStack.spacing = 6
        headerStack.isLayoutMarginsRelativeArrangement = true
        headerStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 18,
            leading: DJDesignTokens.Spacing.page,
            bottom: 14,
            trailing: DJDesignTokens.Spacing.page
        )

        titleLabel.text = "全部消息"
        titleLabel.font = DJDesignTokens.Font.title(24)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary

        subtitleLabel.font = DJDesignTokens.Font.body(14)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        headerStack.addArrangedSubview(titleLabel)
        headerStack.addArrangedSubview(subtitleLabel)
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.alwaysBounceVertical = true
        tableView.showsVerticalScrollIndicator = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(InAppMessageCell.self, forCellReuseIdentifier: InAppMessageCell.reuseIdentifier)
        tableView.accessibilityIdentifier = "in-app-message-center-list"

        emptyStateLabel.text = "还没有新的应用内提醒"
        emptyStateLabel.font = DJDesignTokens.Font.body(15)
        emptyStateLabel.textColor = DJDesignTokens.Color.textTertiary
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0

        retryButton.setTitle("重新加载", for: .normal)
        retryButton.titleLabel?.font = DJDesignTokens.Font.label(14)
        retryButton.setTitleColor(DJDesignTokens.Color.accentDeep, for: .normal)
        retryButton.accessibilityIdentifier = "in-app-message-center-retry"
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.isHidden = true

        loadMoreButton.setTitle("加载更多", for: .normal)
        loadMoreButton.titleLabel?.font = DJDesignTokens.Font.label(14)
        loadMoreButton.setTitleColor(DJDesignTokens.Color.accentDeep, for: .normal)
        loadMoreButton.accessibilityIdentifier = "in-app-message-center-load-more"
        loadMoreButton.addTarget(self, action: #selector(loadMoreTapped), for: .touchUpInside)
        loadMoreButton.frame = CGRect(x: 0, y: 0, width: 1, height: 52)
        tableView.tableFooterView = loadMoreButton

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(self, action: #selector(retryTapped), for: .valueChanged)
        tableView.refreshControl = refreshControl

        view.addSubview(headerStack)
        view.addSubview(tableView)
        view.addSubview(emptyStateLabel)
        view.addSubview(retryButton)

        headerStack.translatesAutoresizingMaskIntoConstraints = false
        tableView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
        retryButton.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            tableView.topAnchor.constraint(equalTo: headerStack.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyStateLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor, constant: -24),
            emptyStateLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            emptyStateLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -DJDesignTokens.Spacing.page),

            retryButton.topAnchor.constraint(equalTo: emptyStateLabel.bottomAnchor, constant: 14),
            retryButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            retryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
        ])
    }

    private func refreshMessages() {
        guard AccountLeaseRuntime.shared.validate(accountLease, at: .request).allowed else {
            failClosedForStaleAccountLease()
            return
        }
        store.refresh(accountLease: accountLease) { [weak self] _ in
            DispatchQueue.main.async {
                self?.tableView.refreshControl?.endRefreshing()
            }
        }
    }

    private func failClosedForStaleAccountLease() {
        snapshot = .idle
        tableView.reloadData()
        updateViewState()
        subtitleLabel.text = "账号状态已变化，请重新打开消息中心。"
        emptyStateLabel.text = "当前消息已停止显示"
    }

    @objc private func messageCenterDidUpdate() {
        guard AccountLeaseRuntime.shared.validate(accountLease, at: .ui).allowed else {
            failClosedForStaleAccountLease()
            return
        }
        render(store.snapshot(for: accountLease))
    }

    private func render(_ snapshot: AuthoritativeInAppMessageCenterSnapshot) {
        self.snapshot = snapshot
        tableView.reloadData()
        updateViewState()
    }

    private func updateViewState() {
        let hasMessages = !snapshot.messages.isEmpty
        switch snapshot.loadState {
        case .idle:
            emptyStateLabel.text = "正在准备消息中心"
        case .loading:
            emptyStateLabel.text = "正在加载消息..."
        case .loaded:
            emptyStateLabel.text = "还没有新的应用内提醒"
        case .failed(let message):
            emptyStateLabel.text = message
        }
        subtitleLabel.text = snapshot.unreadCount > 0
            ? "\(snapshot.unreadCount) 条未读，点按消息查看对应功能。"
            : "当前没有未读消息。"
        emptyStateLabel.isHidden = hasMessages
        tableView.isHidden = !hasMessages
        if case .failed = snapshot.loadState {
            retryButton.isHidden = false
        } else {
            retryButton.isHidden = true
        }
        markAllReadButton.isEnabled = snapshot.unreadCount > 0
        deleteReadButton.isEnabled = snapshot.hasReadMessages
        loadMoreButton.isHidden = snapshot.nextCursor == nil
    }

    @objc private func retryTapped() {
        refreshMessages()
    }

    @objc private func loadMoreTapped() {
        loadMoreButton.isEnabled = false
        store.loadNextPage(accountLease: accountLease) { [weak self] result in
            DispatchQueue.main.async {
                self?.loadMoreButton.isEnabled = true
                if case .failure = result {
                    self?.showToast("加载更多失败，请稍后重试", type: .info)
                }
            }
        }
    }

    @objc private func markAllReadTapped() {
        store.markAllRead(accountLease: accountLease) { [weak self] result in
            DispatchQueue.main.async {
                if case .failure = result {
                    self?.showToast("全部已读失败，请稍后重试", type: .info)
                }
            }
        }
    }

    @objc private func deleteReadTapped() {
        guard snapshot.hasReadMessages else {
            showToast("暂无已读消息可删除", type: .info)
            return
        }
        let alert = UIAlertController(
            title: "删除已读消息？",
            message: "只会删除当前账户已经读过的消息，未读消息不会受影响。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            guard let self else { return }
            store.deleteRead(accountLease: accountLease) { result in
                DispatchQueue.main.async {
                    if case .failure = result {
                        self.showToast("删除失败，请稍后重试", type: .info)
                    }
                }
            }
        })
        present(alert, animated: true)
    }

    private func messages(in section: Section) -> [InAppMessage] {
        snapshot.messages
    }

    private func message(at indexPath: IndexPath) -> InAppMessage {
        let section = Section(rawValue: indexPath.section) ?? .messages
        return messages(in: section)[indexPath.row]
    }

    private func markMessageReadAndOpen(_ message: InAppMessage) {
        guard AccountLeaseRuntime.shared.validate(accountLease, at: .ui).allowed else {
            failClosedForStaleAccountLease()
            showToast("账号已切换，请重新打开消息中心", type: .info)
            return
        }
        guard message.isUnread else {
            store.refresh(accountLease: accountLease) { [weak self] result in
                guard let self,
                      case .success(let refreshed) = result,
                      let current = refreshed.messages.first(where: { $0.id == message.id }) else {
                    DispatchQueue.main.async {
                        self?.showToast("消息状态已变化，请刷新后重试", type: .info)
                    }
                    return
                }
                DispatchQueue.main.async {
                    self.onOpenMessage(current, self.accountLease)
                }
            }
            return
        }

        store.markRead(message: message, accountLease: accountLease) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                guard AccountLeaseRuntime.shared.validate(self.accountLease, at: .ui).allowed else {
                    self.failClosedForStaleAccountLease()
                    return
                }
                switch result {
                case .success(let updated):
                    self.onOpenMessage(updated, self.accountLease)
                case .failure:
                    self.showToast("标记已读失败，请稍后重试", type: .info)
                }
            }
        }
    }
}

extension InAppMessageCenterViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        messages(in: Section(rawValue: section) ?? .messages).count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: InAppMessageCell.reuseIdentifier,
            for: indexPath
        ) as? InAppMessageCell ?? InAppMessageCell(style: .default, reuseIdentifier: InAppMessageCell.reuseIdentifier)
        cell.configure(with: message(at: indexPath))
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard AccountLeaseRuntime.shared.validate(accountLease, at: .ui).allowed else {
            failClosedForStaleAccountLease()
            showToast("账号已切换，请重新打开消息中心", type: .info)
            return
        }
        let message = message(at: indexPath)
        markMessageReadAndOpen(message)
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let message = message(at: indexPath)
        guard message.isUnread else {
            return nil
        }
        let readAction = UIContextualAction(style: .normal, title: "已读") { [weak self] _, _, completion in
            guard let self else {
                completion(false)
                return
            }
            self.store.markRead(message: message, accountLease: self.accountLease) { result in
                DispatchQueue.main.async {
                    completion((try? result.get()) != nil)
                }
            }
        }
        readAction.backgroundColor = DJDesignTokens.Color.accentDeep
        readAction.image = UIImage(systemName: "checkmark")
        return UISwipeActionsConfiguration(actions: [readAction])
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {
        92
    }
}

private final class InAppMessageCell: UITableViewCell {
    static let reuseIdentifier = "InAppMessageCell"

    private let cardView = UIView()
    private let statusLabel = PaddingLabel(horizontalInset: 8, verticalInset: 4)
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()
    private let chevronImageView = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        configure()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with message: InAppMessage) {
        titleLabel.text = message.title
        metaLabel.text = [
            message.kindLabel,
            message.summary,
            Self.formattedDeliveredAt(message.deliveredAt),
        ]
        .filter { !$0.isEmpty }
        .joined(separator: " · ")
        statusLabel.text = message.isUnread ? "未读" : "已读"
        if message.isArchived {
            statusLabel.text = "已归档"
        }
        statusLabel.backgroundColor = message.isUnread
            ? DJDesignTokens.Color.accent.withAlphaComponent(0.18)
            : DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.8)
        statusLabel.textColor = message.isUnread
            ? DJDesignTokens.Color.accentDeep
            : DJDesignTokens.Color.textTertiary
        titleLabel.textColor = message.isUnread
            ? DJDesignTokens.Color.textPrimary
            : DJDesignTokens.Color.textSecondary
        accessibilityIdentifier = "in-app-message-row-\(message.kind.rawValue)-\(message.id)"
    }

    private func configure() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.backgroundColor = DJDesignTokens.Color.surface
        cardView.layer.cornerRadius = DJDesignTokens.Radius.large
        cardView.layer.borderWidth = 0.6
        cardView.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.42).cgColor
        DJDesignTokens.applySoftShadow(to: cardView)

        titleLabel.font = DJDesignTokens.Font.title(17)
        titleLabel.numberOfLines = 2

        metaLabel.font = DJDesignTokens.Font.body(13)
        metaLabel.textColor = DJDesignTokens.Color.textTertiary
        metaLabel.numberOfLines = 1

        statusLabel.font = DJDesignTokens.Font.label(12)
        statusLabel.layer.cornerRadius = 12
        statusLabel.layer.masksToBounds = true

        chevronImageView.image = UIImage(systemName: "chevron.right")
        chevronImageView.tintColor = DJDesignTokens.Color.textTertiary.withAlphaComponent(0.55)
        chevronImageView.contentMode = .scaleAspectFit

        contentView.addSubview(cardView)
        [statusLabel, titleLabel, metaLabel, chevronImageView].forEach {
            cardView.addSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        cardView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),

            statusLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),

            titleLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: chevronImageView.leadingAnchor, constant: -12),

            metaLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            metaLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            metaLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            metaLabel.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16),

            chevronImageView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            chevronImageView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            chevronImageView.widthAnchor.constraint(equalToConstant: 12),
            chevronImageView.heightAnchor.constraint(equalToConstant: 18),
        ])
    }

    private static func formattedDeliveredAt(_ rawValue: String) -> String {
        guard !rawValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let date = ISO8601DateFormatter().date(from: rawValue) else {
            return ""
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: date)
    }
}

final class OwnerTruthMediaTaskDetailViewController: UIViewController {
    private let presentation: OwnerTruthMediaTaskPresentation
    private let actionsEnabled: Bool
    private let onRetry: ((OwnerTruthMediaTaskPresentation) -> Void)?
    private let onCandidateHandoff: ((OwnerTruthMediaTaskPresentation) -> Void)?

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private weak var unavailableLabel: UILabel?
    private weak var retryButton: UIButton?

    init(
        presentation: OwnerTruthMediaTaskPresentation,
        actionsEnabled: Bool,
        onRetry: ((OwnerTruthMediaTaskPresentation) -> Void)? = nil,
        onCandidateHandoff: ((OwnerTruthMediaTaskPresentation) -> Void)? = nil
    ) {
        self.presentation = presentation
        self.actionsEnabled = actionsEnabled
        self.onRetry = onRetry
        self.onCandidateHandoff = onCandidateHandoff
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "素材状态"
        view.backgroundColor = DJDesignTokens.Color.background
        configureLayout()
        buildContent()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    func uiqaSnapshot() -> [String: Any] {
        [
            "detailVisible": viewIfLoaded?.window != nil,
            "stateTitle": presentation.stateTitle,
            "fileNameVisible": true,
            "providerIdentifierVisible": false,
            "retryVisible": retryButton?.isHidden == false && retryButton?.window != nil,
            "unavailableReasonVisible": unavailableLabel?.isHidden == false
                && unavailableLabel?.window != nil,
            "actionsEnabled": actionsEnabled,
        ]
    }

    private func configureLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.backgroundColor = .clear
        contentStack.axis = .vertical
        contentStack.spacing = 16
        contentStack.isLayoutMarginsRelativeArrangement = true
        contentStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 20,
            leading: DJDesignTokens.Spacing.page,
            bottom: 32,
            trailing: DJDesignTokens.Spacing.page
        )

        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func buildContent() {
        let heading = UILabel()
        heading.text = presentation.mediaTitle
        heading.font = DJDesignTokens.Font.title(26)
        heading.textColor = DJDesignTokens.Color.textPrimary
        heading.accessibilityIdentifier = "owner-truth-media-detail-title"
        contentStack.addArrangedSubview(heading)

        let card = DJComponentFactory.cardView(radius: DJDesignTokens.Radius.large)
        card.layer.borderWidth = 1
        card.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.5).cgColor
        let cardStack = UIStackView()
        cardStack.axis = .vertical
        cardStack.spacing = 14

        let stateLabel = PaddingLabel(horizontalInset: 10, verticalInset: 6)
        stateLabel.text = presentation.stateTitle
        stateLabel.font = DJDesignTokens.Font.label(12)
        stateLabel.textColor = statusTint
        stateLabel.backgroundColor = statusTint.withAlphaComponent(0.12)
        stateLabel.layer.cornerRadius = 11
        stateLabel.layer.masksToBounds = true
        stateLabel.accessibilityIdentifier = "owner-truth-media-detail-state"
        stateLabel.setContentHuggingPriority(.required, for: .horizontal)

        let stateRow = UIStackView(arrangedSubviews: [stateLabel, UIView()])
        stateRow.axis = .horizontal
        stateRow.alignment = .center
        cardStack.addArrangedSubview(stateRow)
        cardStack.addArrangedSubview(makeValueBlock(title: "文件", value: presentation.fileName))
        cardStack.addArrangedSubview(makeValueBlock(title: "当前状态", value: presentation.detail))
        cardStack.addArrangedSubview(
            makeValueBlock(title: "最近更新", value: Self.dateFormatter.string(from: presentation.updatedAt))
        )

        card.addSubview(cardStack)
        cardStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            cardStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            cardStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            cardStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            cardStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
        ])
        contentStack.addArrangedSubview(card)

        if presentation.retryAction != nil, !actionsEnabled {
            let label = UILabel()
            label.text = "当前服务暂不可用，状态已保留"
            label.font = DJDesignTokens.Font.body(13)
            label.textColor = DJDesignTokens.Color.textSecondary
            label.numberOfLines = 0
            label.accessibilityIdentifier = "owner-truth-media-detail-unavailable-reason"
            unavailableLabel = label
            contentStack.addArrangedSubview(label)
        }

        if actionsEnabled, presentation.retryAction != nil,
           let retryTitle = presentation.retryTitle {
            let button = makeActionButton(
                title: retryTitle,
                identifier: "owner-truth-media-detail-retry-button"
            )
            button.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
            retryButton = button
            contentStack.addArrangedSubview(button)
        }

        if presentation.candidateHandoffAvailable,
           let candidateTitle = presentation.candidateHandoffTitle {
            let button = makeActionButton(
                title: candidateTitle,
                identifier: "owner-truth-media-detail-candidate-button"
            )
            button.addTarget(self, action: #selector(candidateHandoffTapped), for: .touchUpInside)
            contentStack.addArrangedSubview(button)
        }
    }

    private var statusTint: UIColor {
        switch presentation.tone {
        case .neutral:
            return DJDesignTokens.Color.accentDeep
        case .progress:
            return .systemBlue
        case .warning:
            return .systemOrange
        case .failure:
            return DJDesignTokens.Color.danger
        }
    }

    private func makeValueBlock(title: String, value: String) -> UIView {
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = DJDesignTokens.Font.label(12)
        titleLabel.textColor = DJDesignTokens.Color.textTertiary

        let valueLabel = UILabel()
        valueLabel.text = value
        valueLabel.font = DJDesignTokens.Font.body(15)
        valueLabel.textColor = DJDesignTokens.Color.textPrimary
        valueLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        stack.axis = .vertical
        stack.spacing = 5
        return stack
    }

    private func makeActionButton(title: String, identifier: String) -> UIButton {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.filled()
        configuration.title = title
        configuration.baseBackgroundColor = DJDesignTokens.Color.accentDeep
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .medium
        button.configuration = configuration
        button.titleLabel?.font = DJDesignTokens.Font.label(15)
        button.accessibilityIdentifier = identifier
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        return button
    }

    @objc private func retryTapped() {
        onRetry?(presentation)
    }

    @objc private func candidateHandoffTapped() {
        onCandidateHandoff?(presentation)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }()
}

final class MemoryArchiveViewController: UIViewController {
    private let repository: MemoryArchiveRepository
    private let ownerTruthMediaTaskStore: OwnerTruthMediaTaskStore
    private let ownerTruthMediaTaskPresentationOverride: [OwnerTruthMediaTaskPresentation]?
    private let ownerTruthMediaTaskActionsEnabledOverride: Bool?
    private let accountLeaseRuntime = AccountLeaseRuntime.shared
    private let mediaStore = ArchiveMediaStore.shared
    private lazy var delayedReplyInboxAnswerReader = EchoDelayedReplyInboxAnswerReader(
        client: DreamJourneyBackendClient.shared,
        accountLeaseRuntime: accountLeaseRuntime
    )

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let mainStack = UIStackView()
    private let featureCardsStack = UIStackView()
    private let listStack = UIStackView()
    private let ownerTruthMediaTaskStatusStack = UIStackView()
    private let archiveFilterButton = UIButton(type: .system)

    private weak var headerTitleLabel: UILabel?
    private weak var headerSubtitleLabel: UILabel?
    private weak var bookEntryControl: UIControl?
    private weak var bookEntryTitleLabel: UILabel?
    private weak var primaryCTAControl: UIControl?
    private weak var primaryCTAEyebrowLabel: UILabel?
    private weak var primaryCTATitleLabel: UILabel?
    private weak var primaryCTASubtitleLabel: UILabel?
    private weak var materialsTitleLabel: UILabel?
    private weak var materialsSubtitleLabel: UILabel?

    private let summaryLabel = UILabel()
    private let progressLabel = UILabel()
    private let remoteSyncCaptionLabel = PaddingLabel(horizontalInset: 12, verticalInset: 8)
    private let analysisPrivacyDisclaimerLabel = PaddingLabel(horizontalInset: 12, verticalInset: 8)
    private let timeLetterReminderButton = UIButton(type: .system)
    private let candidateReviewQAButton = UIButton(type: .system)
    private let formalMemoryButton = UIButton(type: .system)
    private let sourceRecordsButton = UIButton(type: .system)
    private let messageCenterBellButton = InAppMessageBellButton(type: .system)
    private var isRefreshingFromBackend = false
    private var isRefreshingTimeLetterMailbox = false
    private var activeKindFilter: ArchiveKindFilter?
    private var photoPickerAccountLease: AccountLease?
    private var photoPickerArchiveContext: DigitalHumanContext?
    private var ownerTruthMediaPickerOperation: OwnerTruthMediaPickerOperation?
    private var ownerTruthMediaTaskPresentations: [OwnerTruthMediaTaskPresentation] = []
    private var ownerTruthMediaCandidateHandoffTaskIDs: [Int: UUID] = [:]
    private var ownerTruthMediaCandidateHandoffNextTag = 1
    private var ownerTruthMediaTaskRefreshGeneration: UInt64 = 0
    private var narrativeProjectCoordinator: NarrativeProjectCoordinator?
    private var isRefreshingNarrativeWritingPolicy = false
    private let ownerTruthMediaImportQueue = DispatchQueue(
        label: "com.dreamjourney.owner-truth-media-import",
        qos: .userInitiated
    )

    private var creationOptions: [MemoryArchiveCreationOption] {
        guard isSelfAutobiographyMode else {
            return []
        }
        return MemoryArchiveCreationOption.availableOptions(
            isAudioUploadEnabled: false,
            isVideoUploadEnabled: false,
            isTimeLettersEnabled: false,
            isOwnerTruthTextCaptureEnabled: isOwnerTruthTextCaptureEnabled,
            isOwnerTruthMediaCaptureEnabled: isOwnerTruthMediaCaptureEnabled,
            includesProductClosedMedia: isUIQAArchiveHiddenBranchesEnabled
        )
    }

    private var currentArchiveContext: DigitalHumanContext {
        DigitalHumanContextStore.shared.current
    }

    private var isSelfAutobiographyMode: Bool {
        currentArchiveContext.isSelfAssistant
    }

    private var isOwnerTruthTextCaptureEnabled: Bool {
        FeatureGateService.shared
            .isServerPolicyManagedRouteAllowed(.ownerTextCaptureV1)
            && isOwnerTruthCandidateReviewEnabled
    }

    private var isOwnerTruthCandidateReviewEnabled: Bool {
        FeatureGateService.shared
            .isServerPolicyManagedRouteAllowed(.ownerTruthCandidateReview)
    }

    private var isOwnerTruthMediaCaptureEnabled: Bool {
        let decision = FeatureGateService.shared.captureServerPolicyManagedRoute(
            .ownerMediaCaptureV1
        )
        return isOwnerTruthTextCaptureEnabled
            && decision.allowed
            && OwnerTruthMediaRuntimeCapability.isCaptureAllowed(
                snapshot: RuntimeCapabilitySnapshotStore.shared.snapshot(
                    for: .ownerTruthMediaStorage
                ),
                releasePolicyReason: decision.reason
            )
    }

    private var shouldShowOwnerTruthMediaTaskStatus: Bool {
        ownerTruthMediaTaskPresentationOverride != nil
            || isSelfAutobiographyMode
    }

    private var areOwnerTruthMediaTaskActionsEnabled: Bool {
        ownerTruthMediaTaskActionsEnabledOverride
            ?? isOwnerTruthMediaCaptureEnabled
    }

    private var archivePersonaName: String {
        currentArchiveContext.resolvedDisplayName
    }

    private var isArchiveAudioCreationEnabled: Bool {
        isArchiveCreationVisible(for: .audio)
    }

    private var isArchiveVideoCreationEnabled: Bool {
        isArchiveCreationVisible(for: .video)
    }

    private var isTimeLetterCreationEnabled: Bool {
        isArchiveCreationVisible(for: .timeLetter)
    }

    private var isPersonaSettingsVisible: Bool {
        if isUIQAArchiveHiddenBranchesEnabled {
            return FeatureGateService.shared.isRouteAllowed(
                .personaSettings,
                localEnabled: true,
                qaSyntheticOverride: true
            )
        }
        return FeatureGateService.shared
            .isServerPolicyManagedRouteAllowed(.personaSettings)
    }

    private var isUIQAArchiveHiddenBranchesEnabled: Bool {
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        return ProcessInfo.processInfo.arguments.contains(MemoryArchiveMediaReleaseReadiness.hiddenBranchesLaunchArgument)
        #else
        return false
        #endif
    }

    private func isArchiveCreationVisible(for kind: MemoryArchiveItemKind) -> Bool {
        MemoryArchiveMediaReleaseReadiness.isCreationVisible(
            for: kind,
            isAudioUploadEnabled: FeatureGateService.shared.isRouteAllowed(
                .archiveAudioUpload,
                localEnabled: FeatureFlagService.shared.isEnabled(.archiveAudioUpload),
                qaSyntheticOverride: isUIQAArchiveHiddenBranchesEnabled
            ),
            isVideoUploadEnabled: FeatureGateService.shared.isRouteAllowed(
                .archiveVideoUpload,
                localEnabled: FeatureFlagService.shared.isEnabled(.archiveVideoUpload),
                qaSyntheticOverride: isUIQAArchiveHiddenBranchesEnabled
            ),
            isTimeLettersEnabled: FeatureGateService.shared.isRouteAllowed(
                .timeLetters,
                localEnabled: FeatureFlagService.shared.isEnabled(.timeLetters),
                qaSyntheticOverride: isUIQAArchiveHiddenBranchesEnabled
            ),
            isHiddenBranchesEnabled: isUIQAArchiveHiddenBranchesEnabled
        )
    }

    private static let itemDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter
    }()

    private static let timelineDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter
    }()

    private static let warmTabBarFloatingBottomInset: CGFloat = 16
    private static let systemNoticeInboxOperationId = "compatibility-current-inbox"

    private static func archiveListBottomInset(safeAreaBottomInset: CGFloat) -> CGFloat {
        DJDesignTokens.Spacing.tabBarHeight + warmTabBarFloatingBottomInset + safeAreaBottomInset + DJDesignTokens.Spacing.page
    }

    init(
        repository: MemoryArchiveRepository = .shared,
        ownerTruthMediaTaskStore: OwnerTruthMediaTaskStore = .shared,
        ownerTruthMediaTaskPresentationOverride: [OwnerTruthMediaTaskPresentation]? = nil,
        ownerTruthMediaTaskActionsEnabledOverride: Bool? = nil
    ) {
        self.repository = repository
        self.ownerTruthMediaTaskStore = ownerTruthMediaTaskStore
        self.ownerTruthMediaTaskPresentationOverride = ownerTruthMediaTaskPresentationOverride
        self.ownerTruthMediaTaskActionsEnabledOverride = ownerTruthMediaTaskActionsEnabledOverride
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = nil
        view.backgroundColor = DJDesignTokens.Color.background
        observeDigitalHumanContext()
        setupLayout()
        observeAuthoritativeMessageCenter()
        refreshContent()
        refreshAuthoritativeMessageCenter()
        loadRuntimeCapabilitySnapshots()
        loadV4ProductionReleasePolicy()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        refreshContent()
        retryPendingPublicArchiveSyncIfNeeded()
        refreshRemoteArchiveIfNeeded()
        refreshTimeLetterMailboxRemindersIfNeeded()
        refreshAuthoritativeMessageCenter()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateArchiveListScrollInsets()
    }

    private func setupLayout() {
        scrollView.backgroundColor = DJDesignTokens.Color.background
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.keyboardDismissMode = .onDrag
        scrollView.showsVerticalScrollIndicator = false
        updateArchiveListScrollInsets()

        mainStack.axis = .vertical
        mainStack.spacing = ArchiveLayout.contentStackSpacing
        mainStack.layoutMargins = UIEdgeInsets(
            top: ArchiveLayout.contentTopMargin,
            left: DJDesignTokens.Spacing.page,
            bottom: ArchiveLayout.contentBottomMargin,
            right: DJDesignTokens.Spacing.page
        )
        mainStack.isLayoutMarginsRelativeArrangement = true

        featureCardsStack.axis = .vertical
        featureCardsStack.spacing = 0

        ownerTruthMediaTaskStatusStack.axis = .vertical
        ownerTruthMediaTaskStatusStack.spacing = 10
        ownerTruthMediaTaskStatusStack.isHidden = true

        listStack.axis = .vertical
        listStack.spacing = ArchiveLayout.timelineItemSpacing

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(mainStack)

        [scrollView, contentView, mainStack].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            mainStack.topAnchor.constraint(equalTo: contentView.topAnchor),
            mainStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            mainStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            mainStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])

        let header = makeHeader()
        configureAnalysisPrivacyDisclaimerLabel()
        configureRemoteSyncCaptionLabel()
        configureTimeLetterReminderButton()
        configureCandidateReviewQAButton()
        configureFormalMemoryButton()
        configureSourceRecordsButton()
        configureArchiveFilterButton()
        let bookEntry = makeBookEntryCard()
        let materialsHeader = makeMaterialsHeader()
        let primaryCTA = makePrimaryCTA()
        mainStack.addArrangedSubview(header)
        mainStack.addArrangedSubview(featureCardsStack)
        mainStack.addArrangedSubview(analysisPrivacyDisclaimerLabel)
        mainStack.addArrangedSubview(remoteSyncCaptionLabel)
        mainStack.addArrangedSubview(timeLetterReminderButton)
        mainStack.addArrangedSubview(candidateReviewQAButton)
        mainStack.addArrangedSubview(formalMemoryButton)
        mainStack.addArrangedSubview(sourceRecordsButton)
        mainStack.addArrangedSubview(bookEntry)
        mainStack.addArrangedSubview(materialsHeader)
        mainStack.addArrangedSubview(primaryCTA)
        mainStack.addArrangedSubview(ownerTruthMediaTaskStatusStack)
        mainStack.addArrangedSubview(archiveFilterButton)
        mainStack.addArrangedSubview(listStack)
        mainStack.setCustomSpacing(ArchiveLayout.afterHeaderSpacing, after: header)
        mainStack.setCustomSpacing(ArchiveLayout.afterFeatureGridSpacing, after: featureCardsStack)
        mainStack.setCustomSpacing(ArchiveLayout.afterFeatureGridSpacing, after: analysisPrivacyDisclaimerLabel)
        mainStack.setCustomSpacing(8, after: remoteSyncCaptionLabel)
        mainStack.setCustomSpacing(ArchiveLayout.afterRemoteCaptionSpacing, after: timeLetterReminderButton)
        mainStack.setCustomSpacing(ArchiveLayout.afterRemoteCaptionSpacing, after: candidateReviewQAButton)
        mainStack.setCustomSpacing(ArchiveLayout.afterRemoteCaptionSpacing, after: formalMemoryButton)
        mainStack.setCustomSpacing(ArchiveLayout.afterRemoteCaptionSpacing, after: sourceRecordsButton)
        mainStack.setCustomSpacing(22, after: bookEntry)
        mainStack.setCustomSpacing(10, after: materialsHeader)
        mainStack.setCustomSpacing(18, after: primaryCTA)
        mainStack.setCustomSpacing(14, after: ownerTruthMediaTaskStatusStack)
        mainStack.setCustomSpacing(8, after: archiveFilterButton)
        mainStack.setCustomSpacing(ArchiveLayout.afterListSpacing, after: listStack)
    }

    private func updateArchiveListScrollInsets() {
        let bottomInset = Self.archiveListBottomInset(safeAreaBottomInset: view.safeAreaInsets.bottom)
        scrollView.contentInset.bottom = bottomInset
        scrollView.verticalScrollIndicatorInsets.bottom = bottomInset
    }

    private func observeDigitalHumanContext() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(digitalHumanContextDidChange),
            name: .djDigitalHumanContextDidChange,
            object: nil
        )
    }

    private func observeAuthoritativeMessageCenter() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(authoritativeMessageCenterDidUpdate),
            name: .djInAppMessageCenterDidUpdate,
            object: AuthoritativeInAppMessageCenterStore.shared
        )
    }

    private func refreshAuthoritativeMessageCenter() {
        guard isSelfAutobiographyMode,
              let accountLease = captureInAppMessageCenterAccountLease(at: .request) else {
            messageCenterBellButton.update(unreadCount: 0)
            messageCenterBellButton.isHidden = !isSelfAutobiographyMode
            return
        }
        messageCenterBellButton.isHidden = false
        messageCenterBellButton.update(
            unreadCount: AuthoritativeInAppMessageCenterStore.shared
                .snapshot(for: accountLease)
                .unreadCount
        )
        AuthoritativeInAppMessageCenterStore.shared.refresh(accountLease: accountLease)
    }

    @objc private func authoritativeMessageCenterDidUpdate() {
        guard let accountLease = captureInAppMessageCenterAccountLease(at: .ui) else {
            messageCenterBellButton.update(unreadCount: 0)
            return
        }
        messageCenterBellButton.update(
            unreadCount: AuthoritativeInAppMessageCenterStore.shared
                .snapshot(for: accountLease)
                .unreadCount
        )
    }

    @objc private func digitalHumanContextDidChange() {
        activeKindFilter = nil
        refreshContent()
        retryPendingPublicArchiveSyncIfNeeded()
        refreshRemoteArchiveIfNeeded()
        refreshTimeLetterMailboxRemindersIfNeeded()
    }

    private func refreshContent() {
        let summary = repository.summary()
        let archiveLabel = isSelfAutobiographyMode ? "我的自传" : "\(archivePersonaName)的故事"
        summaryLabel.text = "\(archiveLabel) · \(summary.total) 段片段 · 图片 \(summary.photos) · 文字 \(summary.text)"
        progressLabel.text = isSelfAutobiographyMode
            ? "你主动上传的图片和文字会沉淀为个人数据库，后续由 AI 助手陪你继续补全。"
            : "当前正在阅读家人档案，内容仅用于回响上下文，不在此处编辑或新增。"

        updateAutobiographyPageCopy()
        reloadFeatureCards(summary: summary)
        updateTimeLetterReminderButton()
        updateCandidateReviewQAButton()
        updateFormalMemoryButton()
        updateSourceRecordsButton()
        updateArchiveFilterButton()
        refreshOwnerTruthMediaTaskStatus()
        reloadArchiveList()
    }

    private func loadRuntimeCapabilitySnapshots() {
        DreamJourneyBackendClient.shared.fetchRuntimeConfig { [weak self] result in
            guard case .success = result else { return }
            DispatchQueue.main.async {
                self?.refreshContent()
            }
        }
    }

    private func loadV4ProductionReleasePolicy() {
        guard DreamJourneyBackendClient.shared.isReleasePolicyConfigured else { return }
        FeatureGateService.shared.refreshPolicy(for: .ownerTextCaptureV1) { [weak self] result in
            guard case .success = result else { return }
            DispatchQueue.main.async {
                self?.refreshContent()
            }
        }
    }

    private func refreshOwnerTruthMediaTaskStatus() {
        guard shouldShowOwnerTruthMediaTaskStatus else {
            ownerTruthMediaTaskRefreshGeneration &+= 1
            updateOwnerTruthMediaTaskStatus([])
            return
        }
        if let ownerTruthMediaTaskPresentationOverride {
            updateOwnerTruthMediaTaskStatus(ownerTruthMediaTaskPresentationOverride)
            return
        }
        guard let accountLease = captureMediaAccountLease() else {
            updateOwnerTruthMediaTaskStatus([])
            return
        }
        let archiveContext = currentArchiveContext
        let taskStore = ownerTruthMediaTaskStore
        ownerTruthMediaTaskRefreshGeneration &+= 1
        let generation = ownerTruthMediaTaskRefreshGeneration
        ownerTruthMediaImportQueue.async { [weak self] in
            let presentations = (try? taskStore.recoverableTasks(for: accountLease))?
                .map(OwnerTruthMediaTaskPresentation.init(receipt:)) ?? []
            DispatchQueue.main.async {
                guard let self,
                      generation == self.ownerTruthMediaTaskRefreshGeneration,
                      self.shouldShowOwnerTruthMediaTaskStatus,
                      self.validateMediaOperation(accountLease, archiveContext: archiveContext, at: .ui) else {
                    return
                }
                self.updateOwnerTruthMediaTaskStatus(presentations)
            }
        }
    }

    private func updateOwnerTruthMediaTaskStatus(
        _ presentations: [OwnerTruthMediaTaskPresentation]
    ) {
        ownerTruthMediaTaskPresentations = presentations
        ownerTruthMediaCandidateHandoffTaskIDs.removeAll()
        ownerTruthMediaCandidateHandoffNextTag = 1
        ownerTruthMediaTaskStatusStack.removeAllArrangedSubviews()

        guard shouldShowOwnerTruthMediaTaskStatus, !presentations.isEmpty else {
            ownerTruthMediaTaskStatusStack.isHidden = true
            return
        }

        let sorted = presentations.sorted { lhs, rhs in
            if lhs.updatedAt == rhs.updatedAt {
                return lhs.taskID.uuidString > rhs.taskID.uuidString
            }
            return lhs.updatedAt > rhs.updatedAt
        }
        let active = sorted.filter { $0.phase != .processed && $0.phase != .deleted }
        let latestProcessed = sorted.first { $0.phase == .processed }
        let latestDeleted = sorted.first { $0.phase == .deleted }
        var visible = Array(active.prefix(3))
        for terminal in [latestProcessed, latestDeleted].compactMap({ $0 }) {
            guard visible.count < 4, !visible.contains(where: { $0.taskID == terminal.taskID }) else {
                continue
            }
            visible.append(terminal)
        }

        let titleLabel = UILabel()
        titleLabel.text = "素材处理状态"
        titleLabel.font = DJDesignTokens.Font.title(18)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.accessibilityIdentifier = "owner-truth-media-status-title"
        ownerTruthMediaTaskStatusStack.addArrangedSubview(titleLabel)

        visible.forEach { presentation in
            ownerTruthMediaTaskStatusStack.addArrangedSubview(
                makeOwnerTruthMediaTaskStatusCard(presentation)
            )
        }
        if presentations.count > visible.count {
            let moreLabel = UILabel()
            moreLabel.text = "另有 \(presentations.count - visible.count) 项素材状态已保留"
            moreLabel.font = DJDesignTokens.Font.label(12)
            moreLabel.textColor = DJDesignTokens.Color.textTertiary
            ownerTruthMediaTaskStatusStack.addArrangedSubview(moreLabel)
        }
        ownerTruthMediaTaskStatusStack.isHidden = false
    }

    private func makeOwnerTruthMediaTaskStatusCard(
        _ presentation: OwnerTruthMediaTaskPresentation
    ) -> UIView {
        let card = DJComponentFactory.cardView(radius: DJDesignTokens.Radius.medium)
        card.accessibilityIdentifier = "owner-truth-media-status-card-\(presentation.phase.rawValue)"

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8

        let titleRow = UIStackView()
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 10

        let titleLabel = UILabel()
        titleLabel.text = presentation.mediaTitle
        titleLabel.font = DJDesignTokens.Font.title(16)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 1
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let stateLabel = PaddingLabel(horizontalInset: 9, verticalInset: 5)
        stateLabel.text = presentation.stateTitle
        stateLabel.font = DJDesignTokens.Font.label(11)
        stateLabel.textColor = ownerTruthMediaTaskStatusTint(for: presentation.tone)
        stateLabel.backgroundColor = ownerTruthMediaTaskStatusTint(for: presentation.tone)
            .withAlphaComponent(0.12)
        stateLabel.layer.cornerRadius = 10
        stateLabel.layer.masksToBounds = true
        stateLabel.accessibilityIdentifier = "owner-truth-media-status-\(presentation.phase.rawValue)"
        stateLabel.setContentHuggingPriority(.required, for: .horizontal)

        titleRow.addArrangedSubview(titleLabel)
        titleRow.addArrangedSubview(stateLabel)

        let fileNameLabel = UILabel()
        fileNameLabel.text = presentation.fileName
        fileNameLabel.font = DJDesignTokens.Font.label(12)
        fileNameLabel.textColor = DJDesignTokens.Color.textTertiary
        fileNameLabel.numberOfLines = 1
        fileNameLabel.lineBreakMode = .byTruncatingMiddle

        let detailLabel = UILabel()
        detailLabel.text = presentation.detail
        detailLabel.font = DJDesignTokens.Font.body(13)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0

        stack.addArrangedSubview(titleRow)
        stack.addArrangedSubview(fileNameLabel)
        stack.addArrangedSubview(detailLabel)

        if let action = presentation.retryAction,
           areOwnerTruthMediaTaskActionsEnabled,
           let retryTitle = presentation.retryTitle {
            let retryButton = UIButton(type: .system)
            var configuration = UIButton.Configuration.plain()
            configuration.title = retryTitle
            configuration.baseForegroundColor = DJDesignTokens.Color.accentDeep
            configuration.contentInsets = NSDirectionalEdgeInsets(
                top: 9,
                leading: 12,
                bottom: 9,
                trailing: 12
            )
            configuration.background.backgroundColor = DJDesignTokens.Color.accent.withAlphaComponent(0.13)
            configuration.background.cornerRadius = DJDesignTokens.Radius.medium
            retryButton.configuration = configuration
            retryButton.titleLabel?.font = DJDesignTokens.Font.label(13)
            retryButton.contentHorizontalAlignment = .center
            retryButton.accessibilityIdentifier = "owner-truth-media-\(action.rawValue)-button"
            retryButton.accessibilityLabel = retryTitle
            retryButton.accessibilityValue = presentation.taskID.uuidString
            retryButton.addTarget(
                self,
                action: #selector(ownerTruthMediaRetryTapped(_:)),
                for: .touchUpInside
            )
            stack.addArrangedSubview(retryButton)
        } else if presentation.retryAction != nil {
            let unavailableLabel = UILabel()
            unavailableLabel.text = "当前服务暂不可用，状态已保留"
            unavailableLabel.font = DJDesignTokens.Font.body(12)
            unavailableLabel.textColor = DJDesignTokens.Color.textTertiary
            unavailableLabel.numberOfLines = 0
            unavailableLabel.accessibilityIdentifier = "owner-truth-media-action-unavailable"
            stack.addArrangedSubview(unavailableLabel)
        }

        if presentation.candidateHandoffAvailable,
           let handoffTitle = presentation.candidateHandoffTitle {
            let handoffButton = UIButton(type: .system)
            var configuration = UIButton.Configuration.plain()
            configuration.title = handoffTitle
            configuration.baseForegroundColor = DJDesignTokens.Color.accentDeep
            configuration.contentInsets = NSDirectionalEdgeInsets(
                top: 9,
                leading: 12,
                bottom: 9,
                trailing: 12
            )
            configuration.background.backgroundColor = DJDesignTokens.Color.accent.withAlphaComponent(0.13)
            configuration.background.cornerRadius = DJDesignTokens.Radius.medium
            handoffButton.configuration = configuration
            handoffButton.titleLabel?.font = DJDesignTokens.Font.label(13)
            handoffButton.contentHorizontalAlignment = .center
            handoffButton.accessibilityIdentifier = "owner-truth-media-candidate-handoff-button"
            handoffButton.accessibilityLabel = handoffTitle
            let handoffTag = ownerTruthMediaCandidateHandoffNextTag
            ownerTruthMediaCandidateHandoffNextTag += 1
            ownerTruthMediaCandidateHandoffTaskIDs[handoffTag] = presentation.taskID
            handoffButton.tag = handoffTag
            handoffButton.addTarget(
                self,
                action: #selector(ownerTruthMediaCandidateHandoffTapped(_:)),
                for: .touchUpInside
            )
            stack.addArrangedSubview(handoffButton)
        }

        let detailButton = UIButton(type: .system)
        var detailConfiguration = UIButton.Configuration.plain()
        detailConfiguration.title = "查看状态详情"
        detailConfiguration.image = UIImage(systemName: "chevron.right")
        detailConfiguration.imagePlacement = .trailing
        detailConfiguration.imagePadding = 6
        detailConfiguration.baseForegroundColor = DJDesignTokens.Color.textSecondary
        detailConfiguration.contentInsets = NSDirectionalEdgeInsets(
            top: 7,
            leading: 0,
            bottom: 7,
            trailing: 0
        )
        detailButton.configuration = detailConfiguration
        detailButton.contentHorizontalAlignment = .leading
        detailButton.titleLabel?.font = DJDesignTokens.Font.label(12)
        detailButton.accessibilityIdentifier = "owner-truth-media-status-detail-button"
        detailButton.accessibilityLabel = "查看\(presentation.mediaTitle)状态详情"
        detailButton.accessibilityValue = presentation.taskID.uuidString
        detailButton.addTarget(
            self,
            action: #selector(ownerTruthMediaTaskDetailTapped(_:)),
            for: .touchUpInside
        )
        stack.addArrangedSubview(detailButton)

        card.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])
        return card
    }

    private func ownerTruthMediaTaskStatusTint(
        for tone: OwnerTruthMediaTaskPresentationTone
    ) -> UIColor {
        switch tone {
        case .neutral:
            return DJDesignTokens.Color.accentDeep
        case .progress:
            return UIColor.systemBlue
        case .warning:
            return UIColor.systemOrange
        case .failure:
            return DJDesignTokens.Color.danger
        }
    }

    @objc private func ownerTruthMediaRetryTapped(_ sender: UIButton) {
        guard let taskIDRaw = sender.accessibilityValue,
              let taskID = UUID(uuidString: taskIDRaw),
              let presentation = ownerTruthMediaTaskPresentations.first(where: { $0.taskID == taskID }),
              presentation.retryAction != nil else {
            return
        }
        performOwnerTruthMediaRetry(presentation)
    }

    private func performOwnerTruthMediaRetry(_ presentation: OwnerTruthMediaTaskPresentation) {
        guard areOwnerTruthMediaTaskActionsEnabled,
              let action = presentation.retryAction,
              let accountLease = captureMediaAccountLease() else {
            showToast("当前服务暂不可用，状态已保留", type: .info)
            return
        }
        let taskID = presentation.taskID

        switch action {
        case .resumeUpload:
            showToast("正在继续上传原文件", type: .info)
            OwnerTruthMediaTaskRecoveryCoordinator.shared.restore(accountLease: accountLease) { [weak self] report in
                guard let self,
                      self.validateMediaAccountLease(accountLease, at: .ui) else { return }
                self.refreshOwnerTruthMediaTaskStatus()
                if report.failedTaskCount > 0 {
                    self.showToast("文件仍未同步，可稍后再次尝试", type: .error)
                } else {
                    self.showToast("已继续同步素材", type: .success)
                }
            }
        case .retryProcessing:
            showToast("正在重新加入处理队列", type: .info)
            OwnerTruthMediaTaskRecoveryCoordinator.shared.retryProcessing(
                taskID: taskID,
                accountLease: accountLease
            ) { [weak self] result in
                guard let self,
                      self.validateMediaAccountLease(accountLease, at: .ui) else { return }
                self.refreshOwnerTruthMediaTaskStatus()
                switch result {
                case .success:
                    self.showToast("已重新加入处理队列", type: .success)
                case .failure:
                    self.showToast("处理暂不可用，可稍后重试", type: .error)
                }
            }
        case .retryDeletion:
            showToast("正在重新请求删除", type: .info)
            OwnerTruthMediaTaskRecoveryCoordinator.shared.retryDeletion(
                taskID: taskID,
                accountLease: accountLease
            ) { [weak self] result in
                guard let self,
                      self.validateMediaAccountLease(accountLease, at: .ui) else { return }
                self.refreshOwnerTruthMediaTaskStatus()
                switch result {
                case .success:
                    self.showToast("已重新请求删除", type: .success)
                case .failure:
                    self.showToast("删除暂不可用，可稍后重试", type: .error)
                }
            }
        }
    }

    @objc private func ownerTruthMediaTaskDetailTapped(_ sender: UIButton) {
        guard let taskIDRaw = sender.accessibilityValue,
              let taskID = UUID(uuidString: taskIDRaw),
              let presentation = ownerTruthMediaTaskPresentations.first(where: { $0.taskID == taskID }) else {
            return
        }
        showOwnerTruthMediaTaskDetail(presentation)
    }

    private func showOwnerTruthMediaTaskDetail(
        _ presentation: OwnerTruthMediaTaskPresentation
    ) {
        let detail = OwnerTruthMediaTaskDetailViewController(
            presentation: presentation,
            actionsEnabled: areOwnerTruthMediaTaskActionsEnabled,
            onRetry: { [weak self] presentation in
                guard let self else { return }
                self.navigationController?.popViewController(animated: true)
                self.performOwnerTruthMediaRetry(presentation)
            },
            onCandidateHandoff: { [weak self] presentation in
                guard let self else { return }
                self.navigationController?.popViewController(animated: true)
                self.performOwnerTruthMediaCandidateHandoff(presentation)
            }
        )
        navigationController?.pushViewController(detail, animated: true)
    }

    @objc private func ownerTruthMediaCandidateHandoffTapped(_ sender: UIButton) {
        guard let taskID = ownerTruthMediaCandidateHandoffTaskIDs[sender.tag],
              let presentation = ownerTruthMediaTaskPresentations.first(where: { $0.taskID == taskID }),
              presentation.candidateHandoffAvailable else {
            return
        }
        performOwnerTruthMediaCandidateHandoff(presentation)
    }

    private func performOwnerTruthMediaCandidateHandoff(
        _ presentation: OwnerTruthMediaTaskPresentation
    ) {
        let taskID = presentation.taskID
        guard presentation.candidateHandoffAvailable,
              let accountLease = captureMediaAccountLease(),
              isOwnerTruthCandidateReviewEnabled else {
            showToast("待确认记忆当前暂不可用", type: .info)
            return
        }

        let archiveContext = currentArchiveContext
        let taskStore = ownerTruthMediaTaskStore
        ownerTruthMediaImportQueue.async { [weak self] in
            let derivedSourceID = (try? taskStore.recoverableTasks(for: accountLease))?
                .first(where: { $0.taskID == taskID })?
                .derivedSourceID
            DispatchQueue.main.async {
                guard let self,
                      self.validateMediaOperation(accountLease, archiveContext: archiveContext, at: .ui) else {
                    return
                }
                guard let derivedSourceID else {
                    self.showToast("本次素材仍在整理候选记忆，可稍后刷新", type: .info)
                    return
                }
                self.navigationController?.pushViewController(
                    OwnerTruthCandidateInboxViewController(
                        accountLease: accountLease,
                        sourceIDFilter: OwnerTruthRecordID(rawValue: derivedSourceID)
                    ),
                    animated: true
                )
            }
        }
    }

    func runUIQAOwnerTruthMediaTaskStatusSmoke(
        completion: @escaping ([String: Any]) -> Void
    ) {
        view.layoutIfNeeded()
        let statusFrame = ownerTruthMediaTaskStatusStack.convert(
            ownerTruthMediaTaskStatusStack.bounds,
            to: scrollView
        )
        scrollView.scrollRectToVisible(
            CGRect(
                x: statusFrame.minX,
                y: max(0, statusFrame.minY - 12),
                width: statusFrame.width,
                height: 1
            ),
            animated: false
        )
        DispatchQueue.main.async {
            let statusTitles = self.ownerTruthMediaTaskPresentations.map(\.stateTitle)
            let retryActions = self.ownerTruthMediaTaskPresentations.compactMap(\.retryAction).map(\.rawValue)
            completion([
                "statusStackVisible": self.ownerTruthMediaTaskStatusStack.isHidden == false,
                "statusTitles": statusTitles,
                "retryActions": retryActions,
                "actionsEnabled": self.areOwnerTruthMediaTaskActionsEnabled,
                "unavailableReasonVisible": self.viewTreeContainsAccessibilityIdentifier(
                    "owner-truth-media-action-unavailable",
                    in: self.ownerTruthMediaTaskStatusStack
                ),
                "detailButtonVisible": self.viewTreeContainsAccessibilityIdentifier(
                    "owner-truth-media-status-detail-button",
                    in: self.ownerTruthMediaTaskStatusStack
                ),
                "uploadRetryVisible": self.ownerTruthMediaTaskPresentations.contains {
                    $0.retryAction == .resumeUpload
                },
                "processingRetryVisible": self.ownerTruthMediaTaskPresentations.contains {
                    $0.retryAction == .retryProcessing
                },
                "deletionRetryVisible": self.ownerTruthMediaTaskPresentations.contains {
                    $0.retryAction == .retryDeletion
                },
                "candidateHandoffVisible": self.ownerTruthMediaTaskPresentations.contains {
                    $0.candidateHandoffAvailable
                },
                "backendNetworkStarted": false,
                "persistentOwnerTruthWriteStarted": false,
            ])
        }
    }

    func runUIQAOwnerTruthMediaTaskDeletionDetailSmoke(
        completion: @escaping ([String: Any]) -> Void
    ) {
        guard let presentation = ownerTruthMediaTaskPresentations.first(where: {
            $0.phase == .deleted && $0.retryAction == .retryDeletion
        }) else {
            completion([
                "detailVisible": false,
                "failureReason": "deletionPresentationMissing",
            ])
            return
        }
        showOwnerTruthMediaTaskDetail(presentation)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let detail = self?.navigationController?.topViewController
                as? OwnerTruthMediaTaskDetailViewController else {
                completion([
                    "detailVisible": false,
                    "failureReason": "detailNavigationFailed",
                ])
                return
            }
            detail.view.layoutIfNeeded()
            completion(detail.uiqaSnapshot())
        }
    }

    private func viewTreeContainsAccessibilityIdentifier(
        _ identifier: String,
        in rootView: UIView
    ) -> Bool {
        if rootView.accessibilityIdentifier == identifier {
            return true
        }
        return rootView.subviews.contains {
            viewTreeContainsAccessibilityIdentifier(identifier, in: $0)
        }
    }

    private func updateAutobiographyPageCopy() {
        let isSelfMode = isSelfAutobiographyMode
        let bookTitle = isSelfMode ? "我的自传" : "\(archivePersonaName)的故事"
        view.backgroundColor = DJDesignTokens.Color.background
        scrollView.backgroundColor = DJDesignTokens.Color.background

        headerTitleLabel?.text = "记忆档案"
        headerSubtitleLabel?.text = isSelfMode
            ? "上方进入完整自传，下方管理你记录的记忆素材。"
            : "上方翻阅 \(archivePersonaName) 的故事，下方查看已沉淀的素材。"

        bookEntryTitleLabel?.text = bookTitle
        bookEntryControl?.accessibilityLabel = "\(bookTitle)，点击翻开书本"

        materialsTitleLabel?.text = isSelfMode ? "我记录的记忆" : "\(archivePersonaName)的记忆素材"
        materialsSubtitleLabel?.text = isSelfMode
            ? "这些素材会成为自传里的正文、照片和声音线索。"
            : "家人档案当前只读，可点开素材查看详情。"

        primaryCTAEyebrowLabel?.text = "添加"
        primaryCTATitleLabel?.text = "记录新的记忆素材"
        primaryCTASubtitleLabel?.text = isSelfMode
            ? "上传图片或写一段文字，成为自传的下一页"
            : "当前切换为家人，只可阅读已有档案"
        primaryCTAControl?.isEnabled = isSelfMode
        primaryCTAControl?.isHidden = !isSelfMode
        primaryCTAControl?.alpha = isSelfMode ? 1 : 0
        primaryCTAControl?.accessibilityTraits = isSelfMode ? .button : .staticText
        primaryCTAControl?.accessibilityLabel = isSelfMode
            ? "记录新的记忆素材，添加文字或图片"
            : "ta的故事，只读"
    }

    private func refreshRemoteArchiveIfNeeded() {
        guard FeatureGateService.shared.isRouteAllowed(
                .archiveRemoteFetch,
                risk: .providerEffect,
                localEnabled: FeatureFlagService.shared.isEnabled(.archiveRemoteFetch),
                qaSyntheticOverride: isUIQAArchiveHiddenBranchesEnabled
              ),
              DreamJourneyBackendClient.shared.isArchiveSyncConfigured,
              !isRefreshingFromBackend else {
            return
        }

        isRefreshingFromBackend = true
        repository.syncPendingPublicArchiveItemsToBackend()
        setArchiveRemoteSyncStatus(.syncing)
        repository.refreshFromBackend { [weak self] result in
            guard let self else { return }
            isRefreshingFromBackend = false
            switch result {
            case .success:
                refreshContent()
                setArchiveRemoteSyncStatus(.synced)
            case .failure:
                setArchiveRemoteSyncStatus(.fallback)
            }
        }
    }

    private func refreshTimeLetterMailboxRemindersIfNeeded() {
        guard isSelfAutobiographyMode,
              isTimeLetterCreationEnabled,
              DreamJourneyBackendClient.shared.isTimeLetterDispatchConfigured,
              !isRefreshingTimeLetterMailbox else {
            return
        }

        isRefreshingTimeLetterMailbox = true
        repository.refreshTimeLetterMailboxReminders { [weak self] _ in
            guard let self else { return }
            isRefreshingTimeLetterMailbox = false
            refreshContent()
        }
    }

    private func retryPendingPublicArchiveSyncIfNeeded() {
        repository.syncPendingPublicArchiveItemsToBackend()
    }

    private func configureAnalysisPrivacyDisclaimerLabel() {
        analysisPrivacyDisclaimerLabel.text = "基于照片说明和本地规则整理；后端仅同步元数据，我们不会人为查看你的记忆内容。"
        analysisPrivacyDisclaimerLabel.font = DJDesignTokens.Font.label(12)
        analysisPrivacyDisclaimerLabel.textColor = DJDesignTokens.Color.textTertiary
        analysisPrivacyDisclaimerLabel.backgroundColor = DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.58)
        analysisPrivacyDisclaimerLabel.layer.cornerRadius = 14
        analysisPrivacyDisclaimerLabel.layer.masksToBounds = true
        analysisPrivacyDisclaimerLabel.numberOfLines = 0
        analysisPrivacyDisclaimerLabel.lineBreakMode = .byWordWrapping
        analysisPrivacyDisclaimerLabel.accessibilityIdentifier = "archive-analysis-privacy-disclaimer"
        analysisPrivacyDisclaimerLabel.accessibilityLabel = analysisPrivacyDisclaimerLabel.text
    }

    private func configureRemoteSyncCaptionLabel() {
        remoteSyncCaptionLabel.font = DJDesignTokens.Font.label(12)
        remoteSyncCaptionLabel.textColor = DJDesignTokens.Color.textSecondary
        remoteSyncCaptionLabel.backgroundColor = DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.72)
        remoteSyncCaptionLabel.layer.cornerRadius = 14
        remoteSyncCaptionLabel.layer.masksToBounds = true
        remoteSyncCaptionLabel.numberOfLines = 0
        remoteSyncCaptionLabel.accessibilityIdentifier = "archiveRemoteSyncStatus"
        remoteSyncCaptionLabel.isHidden = true
    }

    private func configureTimeLetterReminderButton() {
        timeLetterReminderButton.titleLabel?.font = DJDesignTokens.Font.label(12)
        timeLetterReminderButton.setTitleColor(DJDesignTokens.Color.accentDeep, for: .normal)
        timeLetterReminderButton.backgroundColor = DJDesignTokens.Color.accent.withAlphaComponent(0.16)
        timeLetterReminderButton.layer.cornerRadius = 14
        timeLetterReminderButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        timeLetterReminderButton.contentHorizontalAlignment = .leading
        timeLetterReminderButton.accessibilityIdentifier = "archive-in-app-message-center"
        timeLetterReminderButton.isHidden = true
        timeLetterReminderButton.addTarget(self, action: #selector(timeLetterReminderTapped), for: .touchUpInside)
    }

    private func configureCandidateReviewQAButton() {
        candidateReviewQAButton.titleLabel?.font = DJDesignTokens.Font.label(12)
        candidateReviewQAButton.setTitleColor(DJDesignTokens.Color.accentDeep, for: .normal)
        candidateReviewQAButton.backgroundColor = DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.72)
        candidateReviewQAButton.layer.cornerRadius = 14
        candidateReviewQAButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        candidateReviewQAButton.contentHorizontalAlignment = .leading
        candidateReviewQAButton.accessibilityIdentifier = "archive-owner-truth-candidate-inbox"
        candidateReviewQAButton.accessibilityLabel = "待确认记忆"
        candidateReviewQAButton.isHidden = true
        candidateReviewQAButton.addTarget(
            self,
            action: #selector(ownerTruthCandidateReviewQATapped),
            for: .touchUpInside
        )
    }

    private func configureFormalMemoryButton() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "正式记忆"
        configuration.subtitle = "查看已确认内容与历史版本"
        configuration.image = UIImage(systemName: "books.vertical")
        configuration.imagePadding = 10
        configuration.baseForegroundColor = DJDesignTokens.Color.accentDeep
        configuration.baseBackgroundColor = DJDesignTokens.Color.surfaceContainer
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        formalMemoryButton.configuration = configuration
        formalMemoryButton.contentHorizontalAlignment = .leading
        formalMemoryButton.layer.cornerRadius = 8
        formalMemoryButton.accessibilityIdentifier = "archive-owner-truth-formal-memory"
        formalMemoryButton.accessibilityLabel = "正式记忆，查看人生记录"
        formalMemoryButton.isHidden = true
        formalMemoryButton.addTarget(
            self,
            action: #selector(ownerTruthFormalMemoryTapped),
            for: .touchUpInside
        )
    }

    private func configureSourceRecordsButton() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "内容记录"
        configuration.subtitle = "查看每次提交的原始内容与整理状态"
        configuration.image = UIImage(systemName: "doc.text.magnifyingglass")
        configuration.imagePadding = 10
        configuration.baseForegroundColor = DJDesignTokens.Color.accentDeep
        configuration.baseBackgroundColor = DJDesignTokens.Color.surfaceContainer
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        sourceRecordsButton.configuration = configuration
        sourceRecordsButton.contentHorizontalAlignment = .leading
        sourceRecordsButton.layer.cornerRadius = 8
        sourceRecordsButton.accessibilityIdentifier = "archive-owner-truth-source-records"
        sourceRecordsButton.accessibilityLabel = "内容记录，查看每次提交的原始内容与整理状态"
        sourceRecordsButton.isHidden = true
        sourceRecordsButton.addTarget(
            self,
            action: #selector(ownerTruthSourceRecordsTapped),
            for: .touchUpInside
        )
    }

    private func configureArchiveFilterButton() {
        archiveFilterButton.titleLabel?.font = DJDesignTokens.Font.label(12)
        archiveFilterButton.setTitleColor(DJDesignTokens.Color.accentDeep, for: .normal)
        archiveFilterButton.backgroundColor = DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.72)
        archiveFilterButton.layer.cornerRadius = 14
        archiveFilterButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        archiveFilterButton.contentHorizontalAlignment = .leading
        archiveFilterButton.accessibilityIdentifier = "archiveKindFilter"
        archiveFilterButton.isHidden = true
        archiveFilterButton.addTarget(self, action: #selector(clearArchiveKindFilterTapped), for: .touchUpInside)
    }

    private func updateArchiveFilterButton() {
        guard let activeKindFilter else {
            archiveFilterButton.setTitle(nil, for: .normal)
            archiveFilterButton.accessibilityLabel = nil
            archiveFilterButton.isHidden = true
            return
        }

        let title = "正在查看：\(activeKindFilter.title) · 查看全部"
        archiveFilterButton.setTitle(title, for: .normal)
        archiveFilterButton.accessibilityLabel = title
        archiveFilterButton.isHidden = false
    }

    private func setArchiveRemoteSyncStatus(_ status: ArchiveRemoteSyncStatus) {
        switch status {
        case .idle:
            remoteSyncCaptionLabel.text = nil
            remoteSyncCaptionLabel.isHidden = true
        case .syncing:
            remoteSyncCaptionLabel.text = "正在同步远端档案..."
            remoteSyncCaptionLabel.isHidden = false
        case .synced:
            remoteSyncCaptionLabel.text = "已同步远端档案"
            remoteSyncCaptionLabel.isHidden = false
        case .fallback:
            remoteSyncCaptionLabel.text = "远端暂不可用，已保留本地档案，可稍后自动重试"
            remoteSyncCaptionLabel.isHidden = false
        }
        remoteSyncCaptionLabel.accessibilityLabel = remoteSyncCaptionLabel.text
    }

    private func updateTimeLetterReminderButton() {
        timeLetterReminderButton.setTitle(nil, for: .normal)
        timeLetterReminderButton.accessibilityLabel = nil
        timeLetterReminderButton.isHidden = true
    }

    private func updateCandidateReviewQAButton() {
        let isQALane = OwnerTruthCandidateReviewQAGate.isEnabled
        let isVisible = isSelfAutobiographyMode && (
            isQALane
                || FeatureGateService.shared
                    .isServerPolicyManagedRouteAllowed(.ownerTruthCandidateReview)
        )
        let title = isQALane ? "审核候选记忆（QA）" : "待确认记忆"
        candidateReviewQAButton.setTitle(isVisible ? title : nil, for: .normal)
        candidateReviewQAButton.accessibilityLabel = isVisible ? title : nil
        candidateReviewQAButton.isHidden = !isVisible
        candidateReviewQAButton.isUserInteractionEnabled = isVisible
    }

    private func updateFormalMemoryButton() {
        let isVisible = isSelfAutobiographyMode && isOwnerTruthCandidateReviewEnabled
        formalMemoryButton.isHidden = !isVisible
        formalMemoryButton.isUserInteractionEnabled = isVisible
    }

    private func updateSourceRecordsButton() {
        // Hide navigation only; source storage and new-record capture stay intact.
        sourceRecordsButton.isHidden = true
        sourceRecordsButton.isUserInteractionEnabled = false
    }

    private func reloadFeatureCards(summary: (total: Int, photos: Int, audio: Int, text: Int)) {
        featureCardsStack.removeAllArrangedSubviews()
        featureCardsStack.isHidden = true
        analysisPrivacyDisclaimerLabel.isHidden = true
    }

    private func reloadArchiveList() {
        listStack.removeAllArrangedSubviews()
        let allItems = repository.allItems()
        let items: [MemoryArchiveItem]
        if let activeKindFilter {
            items = allItems.filter { $0.kind == activeKindFilter.kind }
        } else {
            items = allItems
        }

        if items.isEmpty {
            #if UI_QA_SIMULATOR && targetEnvironment(simulator)
            if activeKindFilter == nil {
                listStack.addArrangedSubview(makeStitchPhotoMemoryCard())
                listStack.addArrangedSubview(makeStitchAudioMemoryCard())
                listStack.addArrangedSubview(makeAutobiographyPlaceholderChapter())
            } else {
                listStack.addArrangedSubview(makeEmptyStateCard(filter: activeKindFilter))
            }
            #else
            listStack.addArrangedSubview(makeEmptyStateCard(filter: activeKindFilter))
            #endif
            return
        }

        items.forEach { item in
            listStack.addArrangedSubview(makeArchiveTimelineCard(item))
        }
    }

    private func makeHeader() -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.layoutMargins = UIEdgeInsets(top: 22, left: 0, bottom: 4, right: 0)
        stack.isLayoutMarginsRelativeArrangement = true

        let titleLabel = UILabel()
        titleLabel.text = "记忆档案"
        titleLabel.font = DJDesignTokens.Font.display(34)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 0
        titleLabel.textAlignment = .center

        let subtitleLabel = UILabel()
        subtitleLabel.text = isSelfAutobiographyMode
            ? "上方进入完整自传，下方管理你记录的记忆素材。"
            : "上方翻阅 \(archivePersonaName) 的故事，下方查看已沉淀的素材。"
        subtitleLabel.font = UIFont.italicSystemFont(ofSize: ArchiveLayout.headerSubtitleFontSize)
        subtitleLabel.textColor = DJDesignTokens.Color.textSecondary
        subtitleLabel.numberOfLines = 0
        subtitleLabel.textAlignment = .center

        let divider = UIView()
        divider.backgroundColor = DJDesignTokens.Color.divider.withAlphaComponent(0.48)

        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(subtitleLabel)
        stack.addArrangedSubview(divider)
        stack.addSubview(messageCenterBellButton)
        messageCenterBellButton.addTarget(
            self,
            action: #selector(messageCenterBellTapped),
            for: .touchUpInside
        )
        messageCenterBellButton.translatesAutoresizingMaskIntoConstraints = false
        divider.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            divider.widthAnchor.constraint(equalToConstant: 42),
            divider.heightAnchor.constraint(equalToConstant: 1),
            messageCenterBellButton.topAnchor.constraint(equalTo: stack.topAnchor, constant: 12),
            messageCenterBellButton.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
            messageCenterBellButton.widthAnchor.constraint(equalToConstant: 44),
            messageCenterBellButton.heightAnchor.constraint(equalToConstant: 44),
        ])

        headerTitleLabel = titleLabel
        headerSubtitleLabel = subtitleLabel
        return stack
    }

    private func makeBookEntryCard() -> UIControl {
        let control = UIControl()
        control.backgroundColor = .clear
        control.layer.cornerRadius = ArchiveLayout.bookEntryCornerRadius
        control.addTarget(self, action: #selector(autobiographyBookTapped), for: .touchUpInside)
        DJDesignTokens.applySoftShadow(to: control)

        let imageContainer = UIView()
        imageContainer.backgroundColor = UIColor(red: 0.16, green: 0.11, blue: 0.17, alpha: 1)
        imageContainer.layer.cornerRadius = ArchiveLayout.bookEntryCornerRadius
        imageContainer.layer.masksToBounds = true

        let imageView = UIImageView(image: UIImage(named: "archive_magic_book_entry"))
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true

        let softVeil = UIView()
        softVeil.backgroundColor = UIColor.black.withAlphaComponent(0.08)

        let bottomOverlay = UIView()
        bottomOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.24)
        bottomOverlay.layer.cornerRadius = 18
        bottomOverlay.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]

        let titleLabel = UILabel()
        titleLabel.text = isSelfAutobiographyMode ? "我的自传" : "\(archivePersonaName)的故事"
        titleLabel.font = DJDesignTokens.Font.title(24)
        titleLabel.textColor = .white
        titleLabel.shadowColor = UIColor.black.withAlphaComponent(0.40)
        titleLabel.shadowOffset = CGSize(width: 0, height: 1)
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.78

        let enterLabel = UILabel()
        enterLabel.text = "翻开阅读"
        enterLabel.font = DJDesignTokens.Font.label(13)
        enterLabel.textColor = UIColor(red: 1.0, green: 0.84, blue: 0.48, alpha: 1)

        let enterIcon = UIImageView(image: UIImage(systemName: "chevron.right"))
        enterIcon.tintColor = UIColor(red: 1.0, green: 0.84, blue: 0.48, alpha: 1)
        enterIcon.contentMode = .scaleAspectFit

        let enterRow = UIStackView(arrangedSubviews: [enterLabel, enterIcon])
        enterRow.alignment = .center
        enterRow.spacing = 6

        let titleStack = UIStackView(arrangedSubviews: [titleLabel])
        titleStack.axis = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 4

        let bottomRow = UIStackView(arrangedSubviews: [titleStack, enterRow])
        bottomRow.axis = .horizontal
        bottomRow.alignment = .center
        bottomRow.spacing = 14
        bottomRow.isUserInteractionEnabled = false

        titleStack.setContentHuggingPriority(.defaultLow, for: .horizontal)
        enterRow.setContentHuggingPriority(.required, for: .horizontal)

        [
            imageContainer,
            imageView,
            softVeil,
            bottomOverlay,
            titleLabel,
            titleStack,
            bottomRow,
            enterRow,
            enterLabel,
            enterIcon,
        ].forEach { $0.isUserInteractionEnabled = false }

        control.addSubview(imageContainer)
        imageContainer.addSubview(imageView)
        imageContainer.addSubview(softVeil)
        imageContainer.addSubview(bottomOverlay)
        imageContainer.addSubview(bottomRow)

        [
            imageContainer,
            imageView,
            softVeil,
            bottomOverlay,
            titleStack,
            bottomRow,
            enterRow,
            enterLabel,
            enterIcon,
        ].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        NSLayoutConstraint.activate([
            control.heightAnchor.constraint(equalToConstant: 238),

            imageContainer.topAnchor.constraint(equalTo: control.topAnchor),
            imageContainer.leadingAnchor.constraint(equalTo: control.leadingAnchor),
            imageContainer.trailingAnchor.constraint(equalTo: control.trailingAnchor),
            imageContainer.bottomAnchor.constraint(equalTo: control.bottomAnchor),

            imageView.topAnchor.constraint(equalTo: imageContainer.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),

            softVeil.topAnchor.constraint(equalTo: imageContainer.topAnchor),
            softVeil.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
            softVeil.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
            softVeil.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),

            bottomOverlay.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
            bottomOverlay.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
            bottomOverlay.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),
            bottomOverlay.heightAnchor.constraint(equalToConstant: 56),

            bottomRow.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor, constant: 18),
            bottomRow.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor, constant: -18),
            bottomRow.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor, constant: -14),

            enterIcon.widthAnchor.constraint(equalToConstant: 13),
            enterIcon.heightAnchor.constraint(equalToConstant: 13),
        ])

        control.accessibilityTraits = .button
        control.accessibilityLabel = isSelfAutobiographyMode ? "我的自传，点击进入完整书本" : "\(archivePersonaName)的故事，点击进入完整书本"
        bookEntryControl = control
        bookEntryTitleLabel = titleLabel
        return control
    }

    private func makeMaterialsHeader() -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = ArchiveLayout.materialsHeaderSpacing
        stack.layoutMargins = UIEdgeInsets(top: 2, left: 0, bottom: 0, right: 0)
        stack.isLayoutMarginsRelativeArrangement = true

        let titleLabel = UILabel()
        titleLabel.text = isSelfAutobiographyMode ? "我记录的记忆" : "\(archivePersonaName)的记忆素材"
        titleLabel.font = DJDesignTokens.Font.title(22)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.84

        let subtitleLabel = UILabel()
        subtitleLabel.text = isSelfAutobiographyMode
            ? "这些素材会成为自传里的正文、照片和声音线索。"
            : "家人档案当前只读，可点开素材查看详情。"
        subtitleLabel.font = DJDesignTokens.Font.body(13)
        subtitleLabel.textColor = DJDesignTokens.Color.textSecondary
        subtitleLabel.numberOfLines = 0

        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(subtitleLabel)

        materialsTitleLabel = titleLabel
        materialsSubtitleLabel = subtitleLabel
        return stack
    }

    private func makePrimaryCTA() -> UIControl {
        let control = UIControl()
        control.backgroundColor = DJDesignTokens.Color.accent.withAlphaComponent(0.10)
        control.layer.cornerRadius = DJDesignTokens.Radius.large
        control.layer.borderWidth = 1
        control.layer.borderColor = DJDesignTokens.Color.accent.withAlphaComponent(0.20).cgColor
        control.addTarget(self, action: #selector(archiveNewMemoryTapped(_:)), for: .touchUpInside)
        DJDesignTokens.applySoftShadow(to: control)

        let iconContainer = makeIconContainer(iconName: "plus", tintColor: DJDesignTokens.Color.accentDeep)
        iconContainer.backgroundColor = DJDesignTokens.Color.surface.withAlphaComponent(0.86)
        iconContainer.isUserInteractionEnabled = false

        let eyebrowLabel = UILabel()
        eyebrowLabel.text = "添加"
        eyebrowLabel.font = DJDesignTokens.Font.label(11)
        eyebrowLabel.textColor = DJDesignTokens.Color.accentDeep

        let titleLabel = UILabel()
        titleLabel.text = "记录新的记忆素材"
        titleLabel.font = DJDesignTokens.Font.title(17)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.82

        let subtitleLabel = UILabel()
        subtitleLabel.text = "上传图片或写一段文字，成为自传的下一页"
        subtitleLabel.font = DJDesignTokens.Font.body(13)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [eyebrowLabel, titleLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 3
        textStack.isUserInteractionEnabled = false

        let chevronView = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevronView.tintColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.72)
        chevronView.contentMode = .scaleAspectFit

        control.addSubview(iconContainer)
        control.addSubview(textStack)
        control.addSubview(chevronView)
        [iconContainer, textStack, chevronView].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        NSLayoutConstraint.activate([
            control.heightAnchor.constraint(equalToConstant: 88),

            iconContainer.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: 16),
            iconContainer.centerYAnchor.constraint(equalTo: control.centerYAnchor),
            iconContainer.widthAnchor.constraint(equalToConstant: 42),
            iconContainer.heightAnchor.constraint(equalToConstant: 42),

            textStack.leadingAnchor.constraint(equalTo: iconContainer.trailingAnchor, constant: 14),
            textStack.trailingAnchor.constraint(equalTo: chevronView.leadingAnchor, constant: -12),
            textStack.centerYAnchor.constraint(equalTo: control.centerYAnchor),
            textStack.topAnchor.constraint(greaterThanOrEqualTo: control.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(lessThanOrEqualTo: control.bottomAnchor, constant: -12),

            chevronView.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: -18),
            chevronView.centerYAnchor.constraint(equalTo: control.centerYAnchor),
            chevronView.widthAnchor.constraint(equalToConstant: 14),
            chevronView.heightAnchor.constraint(equalToConstant: 14),
        ])

        control.accessibilityTraits = .button
        control.accessibilityLabel = "记录新的记忆素材，添加文字或图片"
        primaryCTAControl = control
        primaryCTAEyebrowLabel = eyebrowLabel
        primaryCTATitleLabel = titleLabel
        primaryCTASubtitleLabel = subtitleLabel
        return control
    }

    private func makeArchiveCTASubtitle() -> String {
        "文字、图片"
    }

    private func makeSummaryCard() -> UIView {
        let card = DJComponentFactory.cardView(radius: DJDesignTokens.Radius.large)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10

        let eyebrowLabel = UILabel()
        eyebrowLabel.text = "数字人格成长"
        eyebrowLabel.font = DJDesignTokens.Font.label(12)
        eyebrowLabel.textColor = DJDesignTokens.Color.accentDeep

        summaryLabel.font = DJDesignTokens.Font.title(18)
        summaryLabel.textColor = DJDesignTokens.Color.textPrimary
        summaryLabel.numberOfLines = 0

        progressLabel.font = DJDesignTokens.Font.body(14)
        progressLabel.textColor = DJDesignTokens.Color.textSecondary
        progressLabel.numberOfLines = 0

        card.addSubview(stack)
        [stack, eyebrowLabel, summaryLabel, progressLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        stack.addArrangedSubview(eyebrowLabel)
        stack.addArrangedSubview(summaryLabel)
        stack.addArrangedSubview(progressLabel)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
        ])

        return card
    }

    private func makeTimelineHeader() -> UIView {
        let header = makeChapterHeader(
            indexText: "CHAPTER I",
            title: isSelfAutobiographyMode ? "家族根基" : "记忆片段",
            subtitle: isSelfAutobiographyMode ? "Family Roots" : "Stories"
        )
        return header.view
    }

    private func makeChapterHeader(
        indexText: String,
        title: String,
        subtitle: String
    ) -> (view: UIView, titleLabel: UILabel, subtitleLabel: UILabel) {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = ArchiveLayout.chapterHeaderSpacing
        stack.layoutMargins = UIEdgeInsets(top: 8, left: 0, bottom: 2, right: 0)
        stack.isLayoutMarginsRelativeArrangement = true

        let topLine = UIStackView()
        topLine.alignment = .center
        topLine.spacing = 10

        let indexLabel = UILabel()
        indexLabel.text = indexText
        indexLabel.font = DJDesignTokens.Font.label(12)
        indexLabel.textColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.82)
        indexLabel.setContentHuggingPriority(.required, for: .horizontal)

        let divider = UIView()
        divider.backgroundColor = DJDesignTokens.Color.divider.withAlphaComponent(0.38)

        let titleLine = UIStackView()
        titleLine.alignment = .lastBaseline
        titleLine.spacing = 10

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = DJDesignTokens.Font.title(22)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.82

        let subtitleLabel = UILabel()
        subtitleLabel.text = subtitle
        subtitleLabel.font = DJDesignTokens.Font.body(12)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 1

        topLine.addArrangedSubview(indexLabel)
        topLine.addArrangedSubview(divider)
        titleLine.addArrangedSubview(titleLabel)
        titleLine.addArrangedSubview(subtitleLabel)
        titleLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        subtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        stack.addArrangedSubview(topLine)
        stack.addArrangedSubview(titleLine)

        divider.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            divider.heightAnchor.constraint(equalToConstant: 1),
        ])

        return (stack, titleLabel, subtitleLabel)
    }

    private func makeFeatureGrid(summary: (total: Int, photos: Int, audio: Int, text: Int)) -> UIView {
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        let photoDetail = summary.photos == 0 ? "128 个瞬间" : "\(summary.photos) 个瞬间"
        #else
        let photoDetail = "\(summary.photos) 个瞬间"
        #endif

        let photoCard = makeFeatureTile(
            iconName: "photo.on.rectangle.angled",
            title: "相册影像",
            detail: photoDetail,
            isLarge: true,
            action: #selector(photoCardTapped)
        )

        let secondaryTiles = makeSecondaryFeatureTiles(summary: summary)
        guard !secondaryTiles.isEmpty else {
            NSLayoutConstraint.activate([
                photoCard.heightAnchor.constraint(equalToConstant: ArchiveLayout.featureGridHeight),
            ])
            return photoCard
        }

        let rightColumn = UIStackView(arrangedSubviews: secondaryTiles)
        rightColumn.axis = .vertical
        rightColumn.spacing = ArchiveLayout.featureGridGap
        rightColumn.distribution = .fillEqually

        let grid = UIStackView(arrangedSubviews: [photoCard, rightColumn])
        grid.axis = .horizontal
        grid.spacing = ArchiveLayout.featureGridGap
        grid.distribution = .fillEqually

        NSLayoutConstraint.activate([
            photoCard.heightAnchor.constraint(equalToConstant: ArchiveLayout.featureGridHeight),
        ])

        return grid
    }

    private func makeSecondaryFeatureTiles(summary: (total: Int, photos: Int, audio: Int, text: Int)) -> [UIView] {
        var tiles: [UIView] = []

        if isArchiveAudioCreationEnabled {
            tiles.append(makeFeatureTile(
                iconName: "waveform",
                title: "语音档案",
                detail: "\(summary.audio) 段声音",
                isLarge: false,
                action: #selector(audioCardTapped)
            ))
        }

        if isPersonaSettingsVisible {
            tiles.append(makeFeatureTile(
                iconName: "slider.horizontal.3",
                title: "人格设定",
                detail: "称呼偏好",
                isLarge: false,
                action: #selector(personaCardTapped)
            ))
        }

        return tiles
    }

    private func makeFeatureTile(
        iconName: String,
        title: String,
        detail: String?,
        isLarge: Bool,
        action: Selector?
    ) -> UIControl {
        let control = UIControl()
        control.backgroundColor = DJDesignTokens.Color.surface
        control.layer.cornerRadius = DJDesignTokens.Radius.large
        control.layer.borderWidth = 1
        control.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.48).cgColor
        control.addTarget(self, action: action ?? #selector(disabledFeatureTapped), for: .touchUpInside)
        DJDesignTokens.applySoftShadow(to: control)

        let iconContainer = makeIconContainer(iconName: iconName, tintColor: DJDesignTokens.Color.accentDeep)
        iconContainer.backgroundColor = isLarge
            ? DJDesignTokens.Color.surfaceContainer
            : DJDesignTokens.Color.surfaceLow

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = isLarge ? DJDesignTokens.Font.title(18) : DJDesignTokens.Font.title(16)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.82

        let textStack = UIStackView(arrangedSubviews: [titleLabel])
        textStack.axis = .vertical
        textStack.spacing = 4

        if let detail {
            let detailLabel = UILabel()
            detailLabel.text = detail
            detailLabel.font = DJDesignTokens.Font.label(12)
            detailLabel.textColor = DJDesignTokens.Color.textSecondary
            detailLabel.numberOfLines = 1
            textStack.addArrangedSubview(detailLabel)
        }

        let stack = UIStackView(arrangedSubviews: [iconContainer, textStack])
        stack.axis = isLarge ? .vertical : .horizontal
        stack.alignment = isLarge ? .leading : .center
        stack.spacing = ArchiveLayout.featureTileStackSpacing
        stack.isUserInteractionEnabled = false

        control.addSubview(stack)
        [stack, iconContainer].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        NSLayoutConstraint.activate([
            iconContainer.widthAnchor.constraint(equalToConstant: isLarge ? ArchiveLayout.featureLargeIconSize : ArchiveLayout.featureSmallIconSize),
            iconContainer.heightAnchor.constraint(equalToConstant: isLarge ? ArchiveLayout.featureLargeIconSize : ArchiveLayout.featureSmallIconSize),

            stack.topAnchor.constraint(equalTo: control.topAnchor, constant: isLarge ? ArchiveLayout.featureLargePadding : ArchiveLayout.featureSmallPadding),
            stack.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: isLarge ? ArchiveLayout.featureLargePadding : ArchiveLayout.featureSmallPadding),
            stack.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: isLarge ? -ArchiveLayout.featureLargePadding : -ArchiveLayout.featureSmallPadding),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: control.bottomAnchor, constant: isLarge ? -ArchiveLayout.featureLargePadding : -ArchiveLayout.featureSmallPadding),
        ])

        control.accessibilityTraits = .button
        control.accessibilityLabel = detail == nil ? title : "\(title)，\(detail ?? "")"
        return control
    }

    private func makeArchiveTimelineCard(_ item: MemoryArchiveItem) -> UIView {
        let presentation = item.archivePresentation
        switch item.kind {
        case .photo:
            return makePhotoTimelineCard(item, presentation: presentation)
        case .audio:
            return makeAudioTimelineCard(item, presentation: presentation)
        case .text, .timeLetter, .video:
            return makeCompactTimelineCard(item, presentation: presentation)
        }
    }

    private func makePhotoTimelineCard(
        _ item: MemoryArchiveItem,
        presentation: MemoryArchiveItemPresentation
    ) -> UIView {
        let control = makeArchiveTimelineControl(item, presentation: presentation)
        let card = makeArchiveTimelineBaseCard()
        let contentView = UIView()
        contentView.backgroundColor = DJDesignTokens.Color.surface
        contentView.layer.cornerRadius = ArchiveLayout.timelineCardRadius
        contentView.layer.masksToBounds = true

        let imageContainer = UIView()
        imageContainer.backgroundColor = DJDesignTokens.Color.surfaceContainer
        imageContainer.clipsToBounds = true

        let image = item.resolvedLocalFilePath.flatMap { UIImage(contentsOfFile: $0) }
        let hasImage = image != nil
        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFill
        imageView.alpha = hasImage ? 0.92 : 0
        imageView.clipsToBounds = true

        let placeholderIcon = UIImageView(image: UIImage(systemName: presentation.previewIconName))
        placeholderIcon.tintColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.38)
        placeholderIcon.contentMode = .scaleAspectFit
        placeholderIcon.isHidden = hasImage

        let scrimView = UIView()
        scrimView.backgroundColor = hasImage
            ? UIColor.black.withAlphaComponent(0.24)
            : DJDesignTokens.Color.surface.withAlphaComponent(0.74)

        let tagLabel: UIView = hasImage
            ? makeOverlayBadge(text: presentation.kindLabel, iconName: item.kind.archiveIconName)
            : makeBadge(text: presentation.kindLabel)
        let dateLabel = makeOverlayDateLabel(Self.timelineDateFormatter.string(from: item.createdAt))
        dateLabel.textColor = hasImage
            ? UIColor.white.withAlphaComponent(0.92)
            : DJDesignTokens.Color.textTertiary

        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = ArchiveLayout.timelineCardTextSpacing
        textStack.layoutMargins = UIEdgeInsets(
            top: 12,
            left: ArchiveLayout.timelineCardInset,
            bottom: 14,
            right: ArchiveLayout.timelineCardInset
        )
        textStack.isLayoutMarginsRelativeArrangement = true

        let titleLabel = makeTimelineTitleLabel(presentation.title)
        let noteLabel = makeTimelineNoteLabel(presentation.note, numberOfLines: 2)

        control.addSubview(card)
        card.addSubview(contentView)
        contentView.addSubview(imageContainer)
        contentView.addSubview(textStack)
        imageContainer.addSubview(imageView)
        imageContainer.addSubview(placeholderIcon)
        imageContainer.addSubview(scrimView)
        imageContainer.addSubview(tagLabel)
        imageContainer.addSubview(dateLabel)
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(noteLabel)

        [
            card,
            contentView,
            imageContainer,
            textStack,
            imageView,
            placeholderIcon,
            scrimView,
            tagLabel,
            dateLabel,
            titleLabel,
            noteLabel,
        ].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: control.topAnchor),
            card.leadingAnchor.constraint(equalTo: control.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: control.trailingAnchor),
            card.bottomAnchor.constraint(equalTo: control.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: card.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            imageContainer.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageContainer.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelineMediaHeight),

            imageView.topAnchor.constraint(equalTo: imageContainer.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),

            placeholderIcon.centerXAnchor.constraint(equalTo: imageContainer.centerXAnchor),
            placeholderIcon.centerYAnchor.constraint(equalTo: imageContainer.centerYAnchor, constant: hasImage ? 0 : -16),
            placeholderIcon.widthAnchor.constraint(equalToConstant: 48),
            placeholderIcon.heightAnchor.constraint(equalToConstant: 48),

            scrimView.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
            scrimView.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
            scrimView.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),
            scrimView.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelineMediaScrimHeight),

            tagLabel.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor, constant: 16),
            tagLabel.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor, constant: -16),

            dateLabel.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor, constant: -16),
            dateLabel.centerYAnchor.constraint(equalTo: tagLabel.centerYAnchor),

            textStack.topAnchor.constraint(equalTo: imageContainer.bottomAnchor),
            textStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            textStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            textStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])

        return control
    }

    private func makeAudioTimelineCard(
        _ item: MemoryArchiveItem,
        presentation: MemoryArchiveItemPresentation
    ) -> UIView {
        let control = makeArchiveTimelineControl(item, presentation: presentation)
        let card = makeArchiveTimelineBaseCard()
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = ArchiveLayout.timelineCardBodySpacing
        stack.layoutMargins = UIEdgeInsets(
            top: ArchiveLayout.timelineCardInset,
            left: ArchiveLayout.timelineCardInset,
            bottom: ArchiveLayout.timelineCardInset,
            right: ArchiveLayout.timelineCardInset
        )
        stack.isLayoutMarginsRelativeArrangement = true

        let header = UIStackView()
        header.alignment = .center

        let iconContainer = makeIconContainer(iconName: presentation.previewIconName, tintColor: DJDesignTokens.Color.textSecondary)
        iconContainer.backgroundColor = DJDesignTokens.Color.surfaceLow

        let dateLabel = UILabel()
        dateLabel.text = Self.timelineDateFormatter.string(from: item.createdAt)
        dateLabel.font = DJDesignTokens.Font.label(12)
        dateLabel.textColor = DJDesignTokens.Color.textTertiary
        dateLabel.textAlignment = .right

        let titleLabel = makeTimelineTitleLabel(presentation.title)
        let noteLabel = makeTimelineNoteLabel(presentation.note, numberOfLines: 3)

        let playerView = makeTimelineAudioPlayer(durationText: item.metadata["durationText"] ?? "01:42")

        control.addSubview(card)
        card.addSubview(stack)
        header.addArrangedSubview(iconContainer)
        header.addArrangedSubview(UIView())
        header.addArrangedSubview(dateLabel)
        stack.addArrangedSubview(header)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(noteLabel)
        stack.addArrangedSubview(playerView)

        [card, stack, header, iconContainer, dateLabel, titleLabel, noteLabel, playerView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: control.topAnchor),
            card.leadingAnchor.constraint(equalTo: control.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: control.trailingAnchor),
            card.bottomAnchor.constraint(equalTo: control.bottomAnchor),

            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            iconContainer.widthAnchor.constraint(equalToConstant: ArchiveLayout.timelineAudioIconSize),
            iconContainer.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelineAudioIconSize),

            playerView.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelineAudioPlayerHeight),
        ])

        return control
    }

    private func makeCompactTimelineCard(
        _ item: MemoryArchiveItem,
        presentation: MemoryArchiveItemPresentation
    ) -> UIView {
        let control = makeArchiveTimelineControl(item, presentation: presentation)
        let card = makeArchiveTimelineBaseCard()
        let stack = UIStackView()
        stack.alignment = .top
        stack.spacing = ArchiveLayout.timelineCardBodySpacing

        let previewView = makeArchiveItemPreview(item, presentation: presentation)
        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = 7

        let titleLabel = makeTimelineTitleLabel(presentation.title)
        let badgeStack = makeTimelineBadgeStack(presentation)
        let noteLabel = makeTimelineNoteLabel(presentation.note, numberOfLines: 3)

        let metadataLabel = UILabel()
        metadataLabel.text = presentation.metadataSummary
        metadataLabel.font = DJDesignTokens.Font.label(11)
        metadataLabel.textColor = DJDesignTokens.Color.textTertiary
        metadataLabel.numberOfLines = 1
        metadataLabel.isHidden = presentation.metadataSummary == nil
        if item.kind == .video {
            control.accessibilityIdentifier = "archive-video-timeline-card"
            metadataLabel.accessibilityIdentifier = "archive-video-timeline-metadata"
        }

        let dateLabel = UILabel()
        dateLabel.text = Self.itemDateFormatter.string(from: item.createdAt)
        dateLabel.font = DJDesignTokens.Font.label(11)
        dateLabel.textColor = DJDesignTokens.Color.textTertiary

        control.addSubview(card)
        card.addSubview(stack)
        [card, stack, previewView, textStack, titleLabel, badgeStack, noteLabel, metadataLabel, dateLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(badgeStack)
        textStack.addArrangedSubview(noteLabel)
        textStack.addArrangedSubview(metadataLabel)
        textStack.addArrangedSubview(dateLabel)
        stack.addArrangedSubview(previewView)
        stack.addArrangedSubview(textStack)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: control.topAnchor),
            card.leadingAnchor.constraint(equalTo: control.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: control.trailingAnchor),
            card.bottomAnchor.constraint(equalTo: control.bottomAnchor),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: ArchiveLayout.timelineCardInset),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: ArchiveLayout.timelineCardInset),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -ArchiveLayout.timelineCardInset),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -ArchiveLayout.timelineCardInset),

            previewView.widthAnchor.constraint(equalToConstant: ArchiveLayout.timelinePreviewWidth),
            previewView.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelinePreviewHeight),
        ])

        return control
    }

    private func makeArchiveTimelineBaseCard() -> UIView {
        let card = DJComponentFactory.cardView(radius: ArchiveLayout.timelineCardRadius)
        card.layer.borderWidth = 1
        card.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.30).cgColor
        card.isUserInteractionEnabled = false
        return card
    }

    private func makeArchiveTimelineControl(
        _ item: MemoryArchiveItem,
        presentation: MemoryArchiveItemPresentation
    ) -> MemoryArchiveItemRowControl {
        let control = MemoryArchiveItemRowControl(item: item)
        control.addTarget(self, action: #selector(archiveItemTapped(_:)), for: .touchUpInside)
        control.accessibilityTraits = .button
        control.accessibilityLabel = presentation.accessibilityLabel
        return control
    }

    private func makeTimelineTitleLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.title(18)
        label.textColor = DJDesignTokens.Color.textPrimary
        label.numberOfLines = 0
        return label
    }

    private func makeTimelineNoteLabel(_ text: String, numberOfLines: Int) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.body(14)
        label.textColor = DJDesignTokens.Color.textSecondary
        label.numberOfLines = numberOfLines
        return label
    }

    private func makeTimelineBadgeStack(_ presentation: MemoryArchiveItemPresentation) -> UIStackView {
        let stack = UIStackView()
        stack.spacing = ArchiveLayout.timelineBadgeSpacing
        stack.alignment = .center
        stack.addArrangedSubview(makeBadge(text: presentation.kindLabel))
        stack.addArrangedSubview(makeStatusBadge(text: presentation.statusLabel))
        return stack
    }

    private func makeTimelineAudioPlayer(durationText: String) -> UIView {
        let playerView = UIView()
        playerView.backgroundColor = DJDesignTokens.Color.surfaceContainer
        playerView.layer.cornerRadius = ArchiveLayout.timelineAudioPlayerHeight / 2

        let playButton = UIView()
        playButton.backgroundColor = DJDesignTokens.Color.accentDeep
        playButton.layer.cornerRadius = ArchiveLayout.timelineAudioPlayButtonSize / 2

        let playIcon = UIImageView(image: UIImage(systemName: "play.fill"))
        playIcon.tintColor = .white
        playIcon.contentMode = .scaleAspectFit

        let trackView = UIView()
        trackView.backgroundColor = DJDesignTokens.Color.divider.withAlphaComponent(0.35)
        trackView.layer.cornerRadius = ArchiveLayout.timelinePlayerTrackHeight / 2

        let progressView = UIView()
        progressView.backgroundColor = DJDesignTokens.Color.accentDeep
        progressView.layer.cornerRadius = ArchiveLayout.timelinePlayerTrackHeight / 2

        let durationLabel = UILabel()
        durationLabel.text = durationText
        durationLabel.font = DJDesignTokens.Font.label(11)
        durationLabel.textColor = DJDesignTokens.Color.textTertiary
        durationLabel.textAlignment = .right

        playerView.addSubview(playButton)
        playButton.addSubview(playIcon)
        playerView.addSubview(trackView)
        trackView.addSubview(progressView)
        playerView.addSubview(durationLabel)

        [playButton, playIcon, trackView, progressView, durationLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        NSLayoutConstraint.activate([
            playButton.leadingAnchor.constraint(equalTo: playerView.leadingAnchor, constant: 8),
            playButton.centerYAnchor.constraint(equalTo: playerView.centerYAnchor),
            playButton.widthAnchor.constraint(equalToConstant: ArchiveLayout.timelineAudioPlayButtonSize),
            playButton.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelineAudioPlayButtonSize),

            playIcon.centerXAnchor.constraint(equalTo: playButton.centerXAnchor, constant: 1),
            playIcon.centerYAnchor.constraint(equalTo: playButton.centerYAnchor),
            playIcon.widthAnchor.constraint(equalToConstant: ArchiveLayout.timelineAudioPlayIconSize),
            playIcon.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelineAudioPlayIconSize),

            trackView.leadingAnchor.constraint(equalTo: playButton.trailingAnchor, constant: 12),
            trackView.centerYAnchor.constraint(equalTo: playerView.centerYAnchor),
            trackView.heightAnchor.constraint(equalToConstant: ArchiveLayout.timelinePlayerTrackHeight),

            progressView.leadingAnchor.constraint(equalTo: trackView.leadingAnchor),
            progressView.topAnchor.constraint(equalTo: trackView.topAnchor),
            progressView.bottomAnchor.constraint(equalTo: trackView.bottomAnchor),
            progressView.widthAnchor.constraint(equalTo: trackView.widthAnchor, multiplier: 0.34),

            durationLabel.leadingAnchor.constraint(equalTo: trackView.trailingAnchor, constant: 12),
            durationLabel.trailingAnchor.constraint(equalTo: playerView.trailingAnchor, constant: -14),
            durationLabel.centerYAnchor.constraint(equalTo: playerView.centerYAnchor),
            durationLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 38),
        ])

        return playerView
    }

    private func makeArchiveItemRow(_ item: MemoryArchiveItem) -> UIView {
        let presentation = item.archivePresentation
        let control = MemoryArchiveItemRowControl(item: item)
        control.addTarget(self, action: #selector(archiveItemTapped(_:)), for: .touchUpInside)

        let card = DJComponentFactory.cardView(radius: DJDesignTokens.Radius.large)
        card.layer.borderWidth = 1
        card.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.42).cgColor
        card.isUserInteractionEnabled = false
        let stack = UIStackView()
        stack.alignment = .top
        stack.spacing = 14

        let previewView = makeArchiveItemPreview(item, presentation: presentation)

        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = 6

        let topLine = UIStackView()
        topLine.alignment = .center
        topLine.spacing = 8

        let titleLabel = UILabel()
        titleLabel.text = presentation.title
        titleLabel.font = DJDesignTokens.Font.title(17)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 0

        let statusStack = UIStackView()
        statusStack.spacing = 6
        statusStack.alignment = .center

        let kindBadge = makeBadge(text: presentation.kindLabel)
        let analysisBadge = makeStatusBadge(text: presentation.statusLabel)
        statusStack.addArrangedSubview(kindBadge)
        statusStack.addArrangedSubview(analysisBadge)

        let noteLabel = UILabel()
        noteLabel.text = presentation.note
        noteLabel.font = DJDesignTokens.Font.body(15)
        noteLabel.textColor = DJDesignTokens.Color.textSecondary
        noteLabel.numberOfLines = 3

        let metadataLabel = UILabel()
        metadataLabel.text = presentation.metadataSummary
        metadataLabel.font = DJDesignTokens.Font.label(11)
        metadataLabel.textColor = DJDesignTokens.Color.textTertiary
        metadataLabel.numberOfLines = 1
        metadataLabel.isHidden = presentation.metadataSummary == nil

        let dateLabel = UILabel()
        dateLabel.text = Self.itemDateFormatter.string(from: item.createdAt)
        dateLabel.font = DJDesignTokens.Font.label(11)
        dateLabel.textColor = DJDesignTokens.Color.textTertiary

        control.addSubview(card)
        card.addSubview(stack)
        [card, stack, previewView, textStack, topLine, titleLabel, statusStack, kindBadge, analysisBadge, noteLabel, metadataLabel, dateLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        topLine.addArrangedSubview(titleLabel)
        topLine.addArrangedSubview(statusStack)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        statusStack.setContentHuggingPriority(.required, for: .horizontal)

        textStack.addArrangedSubview(topLine)
        textStack.addArrangedSubview(noteLabel)
        textStack.addArrangedSubview(metadataLabel)
        textStack.addArrangedSubview(dateLabel)

        stack.addArrangedSubview(previewView)
        stack.addArrangedSubview(textStack)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: control.topAnchor),
            card.leadingAnchor.constraint(equalTo: control.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: control.trailingAnchor),
            card.bottomAnchor.constraint(equalTo: control.bottomAnchor),

            previewView.widthAnchor.constraint(equalToConstant: 54),
            previewView.heightAnchor.constraint(equalToConstant: 64),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])

        control.accessibilityTraits = .button
        control.accessibilityLabel = presentation.accessibilityLabel
        return control
    }

    private func makeArchiveItemPreview(
        _ item: MemoryArchiveItem,
        presentation: MemoryArchiveItemPresentation
    ) -> UIView {
        let container = UIView()
        container.backgroundColor = DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.76)
        container.layer.cornerRadius = 16
        container.layer.masksToBounds = true
        container.isUserInteractionEnabled = false

        switch item.kind {
        case .photo:
            let image = item.resolvedLocalFilePath.flatMap { UIImage(contentsOfFile: $0) }
            if let image {
                let imageView = UIImageView(image: image)
                imageView.contentMode = .scaleAspectFill
                imageView.clipsToBounds = true
                container.addSubview(imageView)
                imageView.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    imageView.topAnchor.constraint(equalTo: container.topAnchor),
                    imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                    imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                    imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                ])
            } else {
                let iconView = UIImageView(image: UIImage(systemName: presentation.previewIconName))
                iconView.tintColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.52)
                iconView.contentMode = .scaleAspectFit
                container.addSubview(iconView)
                iconView.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    iconView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                    iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                    iconView.widthAnchor.constraint(equalToConstant: 26),
                    iconView.heightAnchor.constraint(equalToConstant: 26),
                ])
            }
        case .audio:
            let waveform = makeArchiveItemPreviewWaveform()
            container.addSubview(waveform)
            waveform.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                waveform.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 9),
                waveform.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -9),
                waveform.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                waveform.heightAnchor.constraint(equalToConstant: 34),
            ])
        case .video:
            if let thumbnailPath = item.resolvedThumbnailPath,
               let image = UIImage(contentsOfFile: thumbnailPath) {
                let imageView = UIImageView(image: image)
                imageView.contentMode = .scaleAspectFill
                imageView.clipsToBounds = true
                imageView.accessibilityIdentifier = "archive-video-timeline-thumbnail"
                container.addSubview(imageView)
                imageView.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    imageView.topAnchor.constraint(equalTo: container.topAnchor),
                    imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                    imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                    imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                ])
            } else {
                let iconView = UIImageView(image: UIImage(systemName: presentation.previewIconName))
                iconView.tintColor = DJDesignTokens.Color.accentDeep
                iconView.contentMode = .scaleAspectFit
                iconView.accessibilityIdentifier = "archive-video-timeline-placeholder"
                container.addSubview(iconView)
                iconView.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    iconView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                    iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                    iconView.widthAnchor.constraint(equalToConstant: 25),
                    iconView.heightAnchor.constraint(equalToConstant: 25),
                ])
            }
        case .timeLetter:
            if let imagePath = item.resolvedLocalFilePath,
               let image = UIImage(contentsOfFile: imagePath) {
                let imageView = UIImageView(image: image)
                imageView.contentMode = .scaleAspectFill
                imageView.clipsToBounds = true
                imageView.accessibilityIdentifier = "archive-time-letter-timeline-image"
                container.addSubview(imageView)
                imageView.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    imageView.topAnchor.constraint(equalTo: container.topAnchor),
                    imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                    imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                    imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                ])
            } else {
                let iconView = UIImageView(image: UIImage(systemName: presentation.previewIconName))
                iconView.tintColor = DJDesignTokens.Color.accentDeep
                iconView.contentMode = .scaleAspectFit
                container.addSubview(iconView)
                iconView.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    iconView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                    iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                    iconView.widthAnchor.constraint(equalToConstant: 25),
                    iconView.heightAnchor.constraint(equalToConstant: 25),
                ])
            }
        case .text:
            let iconView = UIImageView(image: UIImage(systemName: presentation.previewIconName))
            iconView.tintColor = DJDesignTokens.Color.accentDeep
            iconView.contentMode = .scaleAspectFit
            container.addSubview(iconView)
            iconView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                iconView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                iconView.widthAnchor.constraint(equalToConstant: 25),
                iconView.heightAnchor.constraint(equalToConstant: 25),
            ])
        }

        return container
    }

    private func makeArchiveItemPreviewWaveform() -> UIView {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.alignment = .center
        stack.distribution = .fillEqually
        stack.spacing = 3

        [10, 18, 14, 28, 22, 12, 26].forEach { height in
            let bar = UIView()
            bar.backgroundColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.46)
            bar.layer.cornerRadius = 1.5
            stack.addArrangedSubview(bar)
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.heightAnchor.constraint(equalToConstant: CGFloat(height)).isActive = true
        }

        return stack
    }

    private func makeStitchPhotoMemoryCard() -> UIView {
        let card = DJComponentFactory.cardView(radius: DJDesignTokens.Radius.extraLarge)
        let contentView = UIView()
        contentView.backgroundColor = DJDesignTokens.Color.surface
        contentView.layer.cornerRadius = DJDesignTokens.Radius.extraLarge
        contentView.layer.masksToBounds = true

        let imageContainer = UIView()
        imageContainer.backgroundColor = DJDesignTokens.Color.surfaceContainer
        imageContainer.clipsToBounds = true

        let imageView = UIImageView(image: UIImage(named: "default_memory_1"))
        imageView.contentMode = .scaleAspectFill
        imageView.alpha = 0.92
        imageView.clipsToBounds = true

        let scrimView = UIView()
        scrimView.backgroundColor = UIColor.black.withAlphaComponent(0.24)

        let tagLabel = makeOverlayBadge(text: "照片", iconName: "photo")
        let dateLabel = makeOverlayDateLabel("2019.02.04")

        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = 6
        textStack.layoutMargins = UIEdgeInsets(top: 12, left: 18, bottom: 14, right: 18)
        textStack.isLayoutMarginsRelativeArrangement = true

        let titleLabel = UILabel()
        titleLabel.text = "2019年春节的回忆"
        titleLabel.font = DJDesignTokens.Font.title(18)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 1

        let noteLabel = UILabel()
        noteLabel.text = "那天晚上大家都喝了点酒，爷爷破天荒地讲起了他年轻时候去南方修铁路的故事..."
        noteLabel.font = DJDesignTokens.Font.body(14)
        noteLabel.textColor = DJDesignTokens.Color.textSecondary
        noteLabel.numberOfLines = 1

        card.addSubview(contentView)
        contentView.addSubview(imageContainer)
        contentView.addSubview(textStack)
        imageContainer.addSubview(imageView)
        imageContainer.addSubview(scrimView)
        imageContainer.addSubview(tagLabel)
        imageContainer.addSubview(dateLabel)
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(noteLabel)

        [
            contentView,
            imageContainer,
            textStack,
            imageView,
            scrimView,
            tagLabel,
            dateLabel,
            titleLabel,
            noteLabel,
        ].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        NSLayoutConstraint.activate([
            contentView.topAnchor.constraint(equalTo: card.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            imageContainer.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageContainer.heightAnchor.constraint(equalToConstant: 132),

            imageView.topAnchor.constraint(equalTo: imageContainer.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),

            scrimView.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
            scrimView.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
            scrimView.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),
            scrimView.heightAnchor.constraint(equalToConstant: 72),

            tagLabel.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor, constant: 16),
            tagLabel.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor, constant: -16),

            dateLabel.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor, constant: -16),
            dateLabel.centerYAnchor.constraint(equalTo: tagLabel.centerYAnchor),

            textStack.topAnchor.constraint(equalTo: imageContainer.bottomAnchor),
            textStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            textStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            textStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])

        return card
    }

    private func makeStitchAudioMemoryCard() -> UIView {
        let card = DJComponentFactory.cardView(radius: DJDesignTokens.Radius.extraLarge)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.isLayoutMarginsRelativeArrangement = true

        let header = UIStackView()
        header.alignment = .center

        let iconContainer = makeIconContainer(iconName: "waveform", tintColor: DJDesignTokens.Color.textSecondary)
        iconContainer.backgroundColor = DJDesignTokens.Color.surfaceLow

        let dateLabel = UILabel()
        dateLabel.text = "2022.08.15"
        dateLabel.font = DJDesignTokens.Font.label(12)
        dateLabel.textColor = DJDesignTokens.Color.textTertiary
        dateLabel.textAlignment = .right

        header.addArrangedSubview(iconContainer)
        header.addArrangedSubview(UIView())
        header.addArrangedSubview(dateLabel)

        let titleLabel = UILabel()
        titleLabel.text = "老家的菜园"
        titleLabel.font = DJDesignTokens.Font.title(20)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary

        let noteLabel = UILabel()
        noteLabel.text = "记录了一段午后在院子里，外婆浇水时断断续续哼唱的不知名小调，伴随着夏末蝉鸣。"
        noteLabel.font = DJDesignTokens.Font.body(15)
        noteLabel.textColor = DJDesignTokens.Color.textSecondary
        noteLabel.numberOfLines = 3

        let playerView = UIView()
        playerView.backgroundColor = DJDesignTokens.Color.surfaceContainer
        playerView.layer.cornerRadius = 22

        let playButton = UIView()
        playButton.backgroundColor = DJDesignTokens.Color.accentDeep
        playButton.layer.cornerRadius = 14

        let playIcon = UIImageView(image: UIImage(systemName: "play.fill"))
        playIcon.tintColor = .white
        playIcon.contentMode = .scaleAspectFit

        let trackView = UIView()
        trackView.backgroundColor = DJDesignTokens.Color.divider.withAlphaComponent(0.35)
        trackView.layer.cornerRadius = 2

        let progressView = UIView()
        progressView.backgroundColor = DJDesignTokens.Color.accentDeep
        progressView.layer.cornerRadius = 2

        let durationLabel = UILabel()
        durationLabel.text = "01:42"
        durationLabel.font = DJDesignTokens.Font.label(11)
        durationLabel.textColor = DJDesignTokens.Color.textTertiary
        durationLabel.textAlignment = .right

        card.addSubview(stack)
        playerView.addSubview(playButton)
        playButton.addSubview(playIcon)
        playerView.addSubview(trackView)
        trackView.addSubview(progressView)
        playerView.addSubview(durationLabel)

        stack.addArrangedSubview(header)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(noteLabel)
        stack.addArrangedSubview(playerView)

        [
            stack,
            header,
            iconContainer,
            dateLabel,
            titleLabel,
            noteLabel,
            playerView,
            playButton,
            playIcon,
            trackView,
            progressView,
            durationLabel,
        ].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            iconContainer.widthAnchor.constraint(equalToConstant: 40),
            iconContainer.heightAnchor.constraint(equalToConstant: 40),

            playerView.heightAnchor.constraint(equalToConstant: 44),

            playButton.leadingAnchor.constraint(equalTo: playerView.leadingAnchor, constant: 8),
            playButton.centerYAnchor.constraint(equalTo: playerView.centerYAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 28),
            playButton.heightAnchor.constraint(equalToConstant: 28),

            playIcon.centerXAnchor.constraint(equalTo: playButton.centerXAnchor, constant: 1),
            playIcon.centerYAnchor.constraint(equalTo: playButton.centerYAnchor),
            playIcon.widthAnchor.constraint(equalToConstant: 12),
            playIcon.heightAnchor.constraint(equalToConstant: 12),

            trackView.leadingAnchor.constraint(equalTo: playButton.trailingAnchor, constant: 12),
            trackView.centerYAnchor.constraint(equalTo: playerView.centerYAnchor),
            trackView.heightAnchor.constraint(equalToConstant: 4),

            progressView.leadingAnchor.constraint(equalTo: trackView.leadingAnchor),
            progressView.topAnchor.constraint(equalTo: trackView.topAnchor),
            progressView.bottomAnchor.constraint(equalTo: trackView.bottomAnchor),
            progressView.widthAnchor.constraint(equalTo: trackView.widthAnchor, multiplier: 0.34),

            durationLabel.leadingAnchor.constraint(equalTo: trackView.trailingAnchor, constant: 12),
            durationLabel.trailingAnchor.constraint(equalTo: playerView.trailingAnchor, constant: -14),
            durationLabel.centerYAnchor.constraint(equalTo: playerView.centerYAnchor),
            durationLabel.widthAnchor.constraint(equalToConstant: 38),
        ])

        return card
    }

    private func makeEmptyStateCard(filter: ArchiveKindFilter? = nil) -> UIView {
        let card = DJComponentFactory.cardView(radius: DJDesignTokens.Radius.medium)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8

        let iconView = UIImageView(image: UIImage(systemName: "archivebox"))
        iconView.tintColor = DJDesignTokens.Color.accent
        iconView.contentMode = .scaleAspectFit

        let titleLabel = UILabel()
        titleLabel.text = filter?.emptyTitle ?? (isSelfAutobiographyMode ? "还没有写下自传片段" : "还没有可阅读的故事")
        titleLabel.font = DJDesignTokens.Font.title(16)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.textAlignment = .center

        let detailLabel = UILabel()
        detailLabel.text = filter?.emptyDetail ?? (isSelfAutobiographyMode ? "先写下一段文字，或从相册选择一张照片。" : "切换到自己时可管理我的自传；家人故事页只读。")
        detailLabel.font = DJDesignTokens.Font.body(13)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        detailLabel.textAlignment = .center

        card.addSubview(stack)
        [stack, iconView, titleLabel, detailLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(detailLabel)

        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 30),
            iconView.heightAnchor.constraint(equalToConstant: 30),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])

        return card
    }

    private func makeAutobiographyPlaceholderChapter() -> UIView {
        makeUnstartedChapterCard()
    }

    private func makeUnstartedChapterCard() -> UIView {
        let card = UIView()
        card.backgroundColor = DJDesignTokens.Color.surface.withAlphaComponent(0.24)
        card.layer.cornerRadius = DJDesignTokens.Radius.large
        card.layer.borderWidth = 1
        card.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.28).cgColor

        let label = UILabel()
        label.text = isSelfAutobiographyMode ? "尚未开启此章节的书写..." : "这一章还没有可阅读的故事。"
        label.font = UIFont.italicSystemFont(ofSize: 14)
        label.textColor = DJDesignTokens.Color.textTertiary
        label.textAlignment = .center
        label.numberOfLines = 0

        card.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(greaterThanOrEqualToConstant: ArchiveLayout.chapterPlaceholderHeight),
            label.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
        ])

        return card
    }

    private func makeOverlayBadge(text: String, iconName: String) -> UIView {
        let container = UIView()
        container.backgroundColor = DJDesignTokens.Color.surface.withAlphaComponent(0.24)
        container.layer.cornerRadius = 14
        container.layer.borderWidth = 1
        container.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
        container.layer.masksToBounds = true

        let iconView = UIImageView(image: UIImage(systemName: iconName))
        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit

        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.label(12)
        label.textColor = .white

        container.addSubview(iconView)
        container.addSubview(label)
        [iconView, label].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 10),
            iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),

            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 5),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -10),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -6),
        ])

        return container
    }

    private func makeOverlayDateLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.label(12)
        label.textColor = UIColor.white.withAlphaComponent(0.92)
        return label
    }

    private func makeIconContainer(iconName: String, tintColor: UIColor) -> UIView {
        let container = UIView()
        container.backgroundColor = DJDesignTokens.Color.surfaceLow
        container.layer.cornerRadius = DJDesignTokens.Radius.medium

        let imageView = UIImageView(image: UIImage(systemName: iconName))
        imageView.tintColor = tintColor
        imageView.contentMode = .scaleAspectFit

        container.addSubview(imageView)
        imageView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 22),
            imageView.heightAnchor.constraint(equalToConstant: 22),
        ])

        return container
    }

    private func makeBadge(text: String) -> UILabel {
        let label = PaddingLabel(horizontalInset: 8, verticalInset: 4)
        label.text = text
        label.font = DJDesignTokens.Font.label(11)
        label.textColor = DJDesignTokens.Color.accentDeep
        label.backgroundColor = DJDesignTokens.Color.surfaceLow
        label.layer.cornerRadius = 10
        label.layer.masksToBounds = true
        return label
    }

    private func makeStatusBadge(text: String) -> UILabel {
        let label = makeBadge(text: text)
        label.textColor = DJDesignTokens.Color.textSecondary
        label.backgroundColor = DJDesignTokens.Color.surfaceContainer
        return label
    }

    @objc private func archiveNewMemoryTapped(_ sender: UIControl) {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }

        let sheet = MemoryArchiveCreationSheetViewController(options: creationOptions)
        sheet.delegate = self
        present(sheet, animated: true)
    }

    @objc private func autobiographyBookTapped() {
        guard !isRefreshingNarrativeWritingPolicy else {
            return
        }

        let preflight = NarrativeWritingAccessPreflight(
            isAuthorized: {
                FeatureGateService.shared
                    .isServerPolicyManagedRouteAllowed(.narrativeWriting)
            },
            refreshPolicy: { completion in
                FeatureGateService.shared.refreshPolicy(for: .narrativeWriting) { result in
                    completion((try? result.get()) != nil)
                }
            }
        )
        isRefreshingNarrativeWritingPolicy = true
        bookEntryControl?.isUserInteractionEnabled = false
        preflight.authorize { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRefreshingNarrativeWritingPolicy = false
                self.bookEntryControl?.isUserInteractionEnabled = true
                switch result {
                case .success:
                    self.openNarrativeWritingSystem()
                case .failure(.refreshFailed):
                    self.showToast("暂时无法确认写作权限，请稍后重试", type: .error)
                case .failure(.unavailable):
                    self.showToast("写作系统暂未对当前账号开放", type: .info)
                }
            }
        }
    }

    private func openNarrativeWritingSystem() {
        guard let accountLease = captureOwnerTruthCandidateReviewAccountLease(),
              let navigationController else {
            return
        }
        let coordinator = NarrativeProjectCoordinator(
            navigationController: navigationController,
            accountLease: accountLease,
            context: currentArchiveContext
        )
        narrativeProjectCoordinator = coordinator
        coordinator.start()
    }

    @objc private func disabledFeatureTapped() {
        showToast("该入口将在后续开放", type: .info)
    }

    @objc private func archiveItemTapped(_ sender: MemoryArchiveItemRowControl) {
        navigationController?.setNavigationBarHidden(false, animated: true)
        navigationController?.pushViewController(
            MemoryArchiveDetailViewController(item: sender.item, isReadOnly: !isSelfAutobiographyMode),
            animated: true
        )
    }

    @objc private func photoCardTapped() {
        applyArchiveKindFilter(.photo)
    }

    @objc private func selectPhotoTapped() {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }
        presentPhotoEntry()
    }

    @objc private func audioCardTapped() {
        applyArchiveKindFilter(.audio)
    }

    @objc private func personaCardTapped() {
        guard isUIQAArchiveHiddenBranchesEnabled,
              FeatureGateService.shared.isRouteAllowed(
            .kbliteUserSurface,
            localEnabled: true,
            qaSyntheticOverride: isUIQAArchiveHiddenBranchesEnabled
        ) else {
            showToast("人格设定将在后续开放", type: .info)
            return
        }
        navigationController?.pushViewController(KnowledgeBaseViewController(), animated: true)
    }

    @objc private func clearArchiveKindFilterTapped() {
        activeKindFilter = nil
        refreshContent()
    }

    @objc private func timeLetterReminderTapped() {
        messageCenterBellTapped()
    }

    @objc private func messageCenterBellTapped() {
        InAppMessageCenterPresentation.present(from: self)
    }

    @objc private func ownerTruthCandidateReviewQATapped() {
        guard (
                  OwnerTruthCandidateReviewQAGate.isEnabled
                    || FeatureGateService.shared
                        .isServerPolicyManagedRouteAllowed(.ownerTruthCandidateReview)
              ),
              isSelfAutobiographyMode,
              let accountLease = captureOwnerTruthCandidateReviewAccountLease() else {
            return
        }
        navigationController?.pushViewController(
            OwnerTruthCandidateInboxViewController(accountLease: accountLease),
            animated: true
        )
    }

    @objc private func ownerTruthFormalMemoryTapped() {
        guard isSelfAutobiographyMode && isOwnerTruthCandidateReviewEnabled,
              let accountLease = captureOwnerTruthCandidateReviewAccountLease() else {
            return
        }
        navigationController?.pushViewController(
            OwnerTruthPersonMemoryProfileViewController(accountLease: accountLease),
            animated: true
        )
    }

    @objc private func ownerTruthSourceRecordsTapped() {
        guard isSelfAutobiographyMode && isOwnerTruthCandidateReviewEnabled,
              let accountLease = captureOwnerTruthCandidateReviewAccountLease() else {
            return
        }
        navigationController?.pushViewController(
            OwnerTruthSourceRecordListViewController(accountLease: accountLease),
            animated: true
        )
    }

    private func captureOwnerTruthCandidateReviewAccountLease() -> AccountLease? {
        guard let userId = UserManager.shared.currentUser?.id,
              !userId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let accountLease = accountLeaseRuntime.capture(forSubjectId: userId),
              accountLease.subjectId == userId,
              OwnerTruthVaultID(accountLease.vaultId) != nil,
              accountLeaseRuntime.validate(accountLease, at: .request).allowed else {
            showToast("账号状态已变化，请稍后重试", type: .info)
            return nil
        }
        return accountLease
    }

    private func captureInAppMessageCenterAccountLease(
        at checkpoint: AccountLeaseCheckpoint
    ) -> AccountLease? {
        guard let userId = UserManager.shared.currentUser?.id,
              !userId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let accountLease = accountLeaseRuntime.capture(forSubjectId: userId),
              accountLease.subjectId == userId,
              accountLeaseRuntime.validate(accountLease, at: checkpoint).allowed else {
            return nil
        }
        return accountLease
    }

    private func currentInAppMessageCenterSnapshot(
        accountLease: AccountLease
    ) -> InAppMessageCenterSnapshot? {
        guard accountLease.subjectId == UserManager.shared.currentUser?.id,
              accountLeaseRuntime.validate(accountLease, at: .request).allowed else {
            return nil
        }

        let familyInvitationSources = FamilyRepository.shared.getAll().map {
            $0 as FamilyInvitationMessageSource
        }
        let careSignalSources = currentCareSignalMessageSources(accountLease: accountLease)
        let echoReplySources = EchoReplyMessageStore.shared.inboxSources(
            accountLease: accountLease,
            resourceOwnerId: accountLease.subjectId
        )
        let systemNoticeSources = SystemNoticeMessageStore.shared.sources(
            accountLease: accountLease,
            resourceOwnerId: accountLease.subjectId,
            operationId: Self.systemNoticeInboxOperationId
        )

        guard accountLease.subjectId == UserManager.shared.currentUser?.id,
              accountLeaseRuntime.validate(accountLease, at: .runtime).allowed else {
            return nil
        }
        let snapshot = repository.inAppMessageCenterSnapshot(
            accountLease: accountLease,
            includeTimeLetters: false,
            includeEchoReplies: false,
            familyInvitationSources: familyInvitationSources,
            careSignalSources: careSignalSources,
            echoReplySources: echoReplySources,
            systemNoticeSources: systemNoticeSources
        )
        guard accountLeaseRuntime.validate(accountLease, at: .ui).allowed else { return nil }
        return snapshot
    }

    private func currentCareSignalMessageSources(
        accountLease: AccountLease
    ) -> [CareSignalMessageSource] {
        let contextOwnerId = DigitalHumanContextStore.shared.current.ownerId
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let userId = contextOwnerId.isEmpty ? accountLease.subjectId : contextOwnerId
        guard let signal = ProfileCareSignalMessageStore.shared.cachedSignal(userId: userId) else {
            return []
        }
        return [
            StaticCareSignalMessageSource(
                careSignalId: signal.id,
                careSignalTitle: signal.title,
                careSignalSummary: signal.summary,
                careSignalStatus: signal.status,
                careSignalSeverity: signal.severity,
                careSignalUpdatedAt: signal.updatedAt,
                careSignalOwnerUserId: signal.ownerUserId
            ),
        ]
    }

    private func openInAppMessage(_ message: InAppMessage, accountLease: AccountLease) {
        guard AccountLeaseRuntime.shared.validate(accountLease, at: .ui).allowed else {
            showToast("账号已切换，请重新打开消息中心", type: .info)
            return
        }
        switch message.kind {
        case .timeLetter:
            guard let reminder = repository.timeLetterMailboxReminder(
                for: message,
                accountLease: accountLease
            ) else {
                showToast("时间信件暂不可打开", type: .error)
                return
            }
            openTimeLetterReminder(reminder, accountLease: accountLease)
        case .familyInvitation:
            openFamilyInvitationMessage(message)
        case .careSignal:
            openCareSignalMessage()
        case .systemNotice:
            openSystemNoticeMessage(message)
        case .echoReply:
            openEchoReplyMessage(message, accountLease: accountLease)
        case .candidateReady,
             .projectionStatus,
             .exportStatus,
             .familyContribution,
             .authorizationRevoked,
             .accountSecurity,
             .taskRetryRequired:
            showToast("请从新的消息中心入口打开", type: .info)
        }
    }

    private func openFamilyInvitationMessage(_ message: InAppMessage) {
        if let familyMemberId = message.familyMemberId,
           let member = FamilyRepository.shared.get(by: familyMemberId) {
            let detailViewController = FamilyMemberDetailViewController(member: member)
            navigationController?.pushViewController(detailViewController, animated: true)
            return
        }
        navigationController?.pushViewController(FamilyCircleViewController(), animated: true)
    }

    private func openCareSignalMessage() {
        guard let tabBarController else {
            navigationController?.pushViewController(ProfileViewController(), animated: true)
            return
        }
        tabBarController.selectedIndex = min(2, (tabBarController.viewControllers?.count ?? 1) - 1)
    }

    private func openSystemNoticeMessage(_ message: InAppMessage) {
        let alert = UIAlertController(
            title: message.title,
            message: message.summary,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private func openEchoReplyMessage(
        _ message: InAppMessage,
        accountLease: AccountLease
    ) {
        guard EchoDelayedReplyAnswerReconciliationQAGate.isEnabled,
              DreamJourneyBackendClient.shared.isEchoDelayedReplyAnswerReconciliationQAConfigured,
              let reference = EchoReplyMessageStore.shared.inboxAnswerReference(
                  for: message,
                  accountLease: accountLease,
                  resourceOwnerId: accountLease.subjectId
              ) else {
            openEchoReplyMessage()
            return
        }

        delayedReplyInboxAnswerReader.read(reference, accountLease: accountLease) { [weak self] result in
            DispatchQueue.main.async {
                guard let self,
                      self.accountLeaseRuntime.validate(accountLease, at: .ui).allowed else {
                    return
                }
                switch result {
                case .success(let contract):
                    self.presentQADelayedReplyAnswer(contract.answer.body)
                case .failure:
                    self.showToast("回响回信暂不可读取，请稍后重试", type: .info)
                }
            }
        }
    }

    private func presentQADelayedReplyAnswer(_ body: String) {
        let alert = UIAlertController(
            title: "回响回信",
            message: body,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "继续回响", style: .default) { [weak self] _ in
            self?.openEchoReplyMessage()
        })
        alert.addAction(UIAlertAction(title: "关闭", style: .cancel))
        let presenter = navigationController?.topViewController ?? self
        presenter.present(alert, animated: true)
    }

    private func openEchoReplyMessage() {
        guard let tabBarController else {
            navigationController?.pushViewController(EchoViewController(), animated: true)
            return
        }
        tabBarController.selectedIndex = min(1, (tabBarController.viewControllers?.count ?? 1) - 1)
    }

    private func openTimeLetterReminder(
        _ reminder: TimeLetterMailboxReminder,
        accountLease: AccountLease
    ) {
        guard AccountLeaseRuntime.shared.validate(accountLease, at: .ui).allowed else {
            showToast("账号已切换，请重新打开消息中心", type: .info)
            return
        }
        showToast("正在打开时间信件", type: .info)
        repository.resolveTimeLetterReminderDetail(reminder) { [weak self] result in
            guard let self else { return }
            guard AccountLeaseRuntime.shared.validate(accountLease, at: .ui).allowed else {
                showToast("账号已切换，请重新打开消息中心", type: .info)
                return
            }
            switch result {
            case .success(let item):
                let detailViewController = MemoryArchiveDetailViewController(item: item, repository: repository, isReadOnly: true)
                navigationController?.pushViewController(detailViewController, animated: true)
            case .failure(let error):
                showToast(error.localizedDescription.isEmpty ? "时间信件暂不可打开" : error.localizedDescription, type: .error)
                applyArchiveKindFilter(.timeLetter)
            }
        }
    }

    private func applyArchiveKindFilter(_ filter: ArchiveKindFilter) {
        activeKindFilter = filter
        refreshContent()
        scrollToArchiveList()
    }

    private func scrollToArchiveList() {
        view.layoutIfNeeded()
        let targetRect = listStack.convert(listStack.bounds, to: scrollView)
        scrollView.scrollRectToVisible(
            targetRect.insetBy(dx: 0, dy: -24),
            animated: true
        )
    }

    @objc private func mapFootprintTapped() {
        guard isTimeLetterCreationEnabled,
              let currentUser = UserManager.shared.currentUser else {
            showToast("请先登录后查看足迹", type: .info)
            return
        }
        let viewController = MapFootprintViewController(
            viewMode: .host,
            ownerId: currentUser.id,
            ownerName: currentUser.nickname
        )
        navigationController?.pushViewController(viewController, animated: true)
    }

    private func presentTextEntry(kind: MemoryArchiveItemKind) {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }
        guard let accountLease = captureMediaAccountLease() else {
            showToast("账号状态已变化，请重新进入档案馆", type: .error)
            return
        }
        let archiveContext = currentArchiveContext

        let isTimeLetter = kind == .timeLetter
        let entryViewController = MemoryArchiveTextEntryViewController(
            kind: kind,
            accountLease: accountLease
        )
        if isTimeLetter {
            entryViewController.onSaveTimeLetter = { [weak self] payload in
                guard let self,
                      self.validateMediaOperation(
                        accountLease,
                        archiveContext: archiveContext,
                        at: .commit
                      ) else {
                    if let imageMediaMetadata = payload.imageMediaMetadata {
                        self?.removeArchiveMedia(imageMediaMetadata, accountLease: accountLease)
                    }
                    return
                }
                let item = MemoryArchiveItemFactory.makeTimeLetter(
                    note: payload.note,
                    openAt: payload.openAt,
                    recipients: payload.recipients,
                    imageLocalPath: payload.imageLocalPath,
                    imageMediaMetadata: payload.imageMediaMetadata,
                    ownerUserId: accountLease.subjectId
                )
                guard self.repository.add(item) else {
                    if let imageMediaMetadata = payload.imageMediaMetadata {
                        self.removeArchiveMedia(imageMediaMetadata, accountLease: accountLease)
                    }
                    self.showToast("时间信件保存失败，请稍后重试", type: .error)
                    return
                }
                guard self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .ui
                ) else { return }
                self.refreshContent()
                self.showToast("时间信件已封存", type: .success)
            }
            entryViewController.onSaveDraftTimeLetter = { [weak self] payload in
                guard let self,
                      self.validateMediaOperation(
                        accountLease,
                        archiveContext: archiveContext,
                        at: .commit
                      ) else {
                    if let imageMediaMetadata = payload.imageMediaMetadata {
                        self?.removeArchiveMedia(imageMediaMetadata, accountLease: accountLease)
                    }
                    return
                }
                let item = MemoryArchiveItemFactory.makeTimeLetterDraft(
                    note: payload.note,
                    openAt: payload.openAt,
                    recipients: payload.recipients,
                    imageLocalPath: payload.imageLocalPath,
                    imageMediaMetadata: payload.imageMediaMetadata,
                    ownerUserId: accountLease.subjectId
                )
                guard self.repository.add(item) else {
                    if let imageMediaMetadata = payload.imageMediaMetadata {
                        self.removeArchiveMedia(imageMediaMetadata, accountLease: accountLease)
                    }
                    self.showToast("草稿保存失败，请稍后重试", type: .error)
                    return
                }
                guard self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .ui
                ) else { return }
                self.refreshContent()
                self.showToast("时间信件草稿已保存", type: .success)
            }
        } else {
            entryViewController.onSave = { [weak self] rawText in
                guard let self,
                      self.validateMediaOperation(
                        accountLease,
                        archiveContext: archiveContext,
                        at: .commit
                      ) else { return }
                let item = MemoryArchiveItemFactory.makeTextItem(
                    note: rawText,
                    ownerUserId: accountLease.subjectId
                )
                let expectsBackendSync = DreamJourneyBackendClient.shared.isArchiveSyncConfigured
                guard self.repository.add(
                    item,
                    backendSyncCompletion: { [weak self] result in
                        DispatchQueue.main.async {
                            guard let self,
                                  self.validateMediaOperation(
                                    accountLease,
                                    archiveContext: archiveContext,
                                    at: .ui
                                  ) else { return }
                            self.refreshContent()
                            switch result {
                            case .success:
                                if expectsBackendSync {
                                    self.showToast("记忆已安全同步", type: .success)
                                }
                            case .failure:
                                self.showToast("已保存在本机，联网后会自动重试", type: .info)
                            }
                        }
                    }
                ) else {
                    self.showToast("文字记忆保存失败，请稍后重试", type: .error)
                    return
                }
                guard self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .ui
                ) else { return }
                self.refreshContent()
                self.showToast(
                    expectsBackendSync ? "已保存在本机，正在同步" : "已封存",
                    type: .success
                )
            }
        }
        present(entryViewController, animated: true)
    }

    private func presentOwnerTruthTextCaptureEntry() {
        guard isSelfAutobiographyMode,
              isOwnerTruthTextCaptureEnabled,
              let accountLease = captureOwnerTruthCandidateReviewAccountLease() else {
            return
        }

        let entryViewController = MemoryArchiveTextEntryViewController(
            kind: .text,
            entryMode: .ownerTruthSource,
            accountLease: accountLease
        )
        let useCase = OwnerTruthTextSourceCaptureUseCase(
            accountLease: accountLease,
            client: DreamJourneyBackendClient.shared,
            releasePolicyAvailable: { [weak self] in
                self?.isOwnerTruthTextCaptureEnabled == true
            }
        )
        let requiredFeatures: [DJFeature] = [
            .ownerTextCaptureV1,
            .ownerTruthCandidateReview,
        ]
        let policyPreflight = OwnerTruthTextSourceCapturePolicyPreflight(
            isAuthorized: {
                let now = Date()
                return requiredFeatures.allSatisfy { feature in
                    let decision = FeatureGateService.shared
                        .requestServerPolicyManagedDecision(for: feature)
                    guard decision.allowed,
                          let expiresAt = decision.expiresAt else {
                        return false
                    }
                    // Leave enough time for the authority read and Source write
                    // to use the same fresh policy capture.
                    return expiresAt.timeIntervalSince(now) > 15
                }
            },
            refreshPolicy: { completion in
                FeatureGateService.shared.refreshPolicy(for: .ownerTextCaptureV1) { result in
                    switch result {
                    case .success:
                        completion(true)
                    case .failure:
                        completion(false)
                    }
                }
            },
            recaptureRoutes: {
                requiredFeatures.forEach { feature in
                    FeatureGateService.shared.captureServerPolicyManagedRoute(feature)
                }
            }
        )
        let accountLeaseRuntime = self.accountLeaseRuntime
        entryViewController.onSubmitOwnerTruthSource = { text, completion in
            policyPreflight.authorize { authorizationResult in
                DispatchQueue.main.async {
                    guard accountLeaseRuntime.validate(accountLease, at: .request).allowed else {
                        completion(.failure(
                            OwnerTruthTextSourceCaptureUseCaseError.unavailable(.accountUnavailable)
                        ))
                        return
                    }
                    switch authorizationResult {
                    case .success:
                        useCase.submit(text) { result in
                            completion(result.mapError { $0 as Error })
                        }
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
            }
        }
        entryViewController.onOwnerTruthSourceAccepted = { [weak self] _ in
            guard let self,
                  self.accountLeaseRuntime.validate(accountLease, at: .ui).allowed else {
                return
            }
            self.refreshContent()
            self.showToast("素材已接收，正在整理；完成后会出现在待确认记忆中", type: .success)
        }
        present(entryViewController, animated: true)
    }

    private func presentOwnerTruthMediaEntry(_ mediaKind: OwnerTruthMediaKind) {
        guard isSelfAutobiographyMode,
              isOwnerTruthMediaCaptureEnabled,
              let accountLease = captureMediaAccountLease() else {
            showToast("该素材入口当前不可用", type: .info)
            return
        }
        let archiveContext = currentArchiveContext
        guard OwnerTruthMediaCreationPolicy.requiresExternalProcessingChoice(for: mediaKind) else {
            presentOwnerTruthMediaPicker(
                mediaKind: mediaKind,
                accountLease: accountLease,
                archiveContext: archiveContext,
                allowExternalProcessing: false
            )
            return
        }

        let alert = UIAlertController(
            title: "是否允许图片分析？",
            message: "允许后，图片会发送给已披露的外部 AI 服务，用于 OCR 和线索整理。你也可以仅保存原始图片。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "仅保存", style: .default) { [weak self] _ in
            self?.presentOwnerTruthMediaPicker(
                mediaKind: mediaKind,
                accountLease: accountLease,
                archiveContext: archiveContext,
                allowExternalProcessing: false
            )
        })
        alert.addAction(UIAlertAction(
            title: "允许图片分析",
            style: .default
        ) { [weak self] _ in
            self?.presentOwnerTruthMediaPicker(
                mediaKind: mediaKind,
                accountLease: accountLease,
                archiveContext: archiveContext,
                allowExternalProcessing: true
            )
        })
        present(alert, animated: true)
    }

    private func presentOwnerTruthMediaPicker(
        mediaKind: OwnerTruthMediaKind,
        accountLease: AccountLease,
        archiveContext: DigitalHumanContext,
        allowExternalProcessing: Bool
    ) {
        guard validateMediaOperation(accountLease, archiveContext: archiveContext, at: .ui),
              isOwnerTruthMediaCaptureEnabled else {
            showToast("账号或开放状态已变化，请重新选择", type: .info)
            return
        }
        let operation = OwnerTruthMediaPickerOperation(
            mediaKind: mediaKind,
            accountLease: accountLease,
            archiveContext: archiveContext,
            allowExternalProcessing: allowExternalProcessing
        )
        ownerTruthMediaPickerOperation = operation

        if mediaKind == .image {
            guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
                clearOwnerTruthMediaPickerOperation()
                showToast("无法打开相册", type: .error)
                return
            }
            let picker = UIImagePickerController()
            picker.sourceType = .photoLibrary
            picker.mediaTypes = [UTType.image.identifier]
            picker.delegate = self
            picker.allowsEditing = false
            present(picker, animated: true)
            return
        }

        let contentTypes = ownerTruthDocumentPickerContentTypes(for: mediaKind)
        guard !contentTypes.isEmpty else {
            clearOwnerTruthMediaPickerOperation()
            showToast("当前文件类型暂不支持", type: .info)
            return
        }
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: contentTypes,
            asCopy: true
        )
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }

    private func ownerTruthDocumentPickerContentTypes(
        for mediaKind: OwnerTruthMediaKind
    ) -> [UTType] {
        let fileExtensions: [String]
        switch mediaKind {
        case .audio:
            fileExtensions = ["mp3", "wav", "m4a"]
        case .video:
            fileExtensions = ["mp4", "mov"]
        case .document:
            fileExtensions = ["txt", "md", "markdown", "pdf", "docx"]
        case .image:
            fileExtensions = ["jpg", "jpeg", "png", "webp"]
        }
        return fileExtensions.compactMap { UTType(filenameExtension: $0) }
    }

    private func ownerTruthContentType(
        for fileURL: URL,
        mediaKind: OwnerTruthMediaKind
    ) -> String? {
        switch (mediaKind, fileURL.pathExtension.lowercased()) {
        case (.image, "jpg"), (.image, "jpeg"):
            return "image/jpeg"
        case (.image, "png"):
            return "image/png"
        case (.image, "webp"):
            return "image/webp"
        case (.audio, "mp3"):
            return "audio/mpeg"
        case (.audio, "wav"):
            return "audio/wav"
        case (.audio, "m4a"):
            return "audio/m4a"
        case (.video, "mp4"):
            return "video/mp4"
        case (.video, "mov"):
            return "video/quicktime"
        case (.document, "txt"):
            return "text/plain"
        case (.document, "md"), (.document, "markdown"):
            return "text/markdown"
        case (.document, "pdf"):
            return "application/pdf"
        case (.document, "docx"):
            return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        default:
            return nil
        }
    }

    private func enqueueOwnerTruthMediaImport(
        operation: OwnerTruthMediaPickerOperation,
        fileName: String,
        contentType: String,
        content: Data
    ) {
        guard validateMediaOperation(
            operation.accountLease,
            archiveContext: operation.archiveContext,
            at: .request
        ), let vaultID = OwnerTruthVaultID(operation.accountLease.vaultId),
              isOwnerTruthMediaCaptureEnabled else {
            showToast("账号或开放状态已变化，请重新选择", type: .info)
            return
        }

        DreamJourneyBackendClient.shared.fetchOwnerTruthTextSourceCaptureState(
            vaultID: vaultID
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self,
                      self.validateMediaOperation(
                        operation.accountLease,
                        archiveContext: operation.archiveContext,
                        at: .runtime
                      ), self.isOwnerTruthMediaCaptureEnabled else {
                    return
                }
                switch result {
                case .failure:
                    self.showToast("无法读取当前档案权限，请稍后重试", type: .error)
                case .success(let state):
                    self.prepareOwnerTruthMediaTask(
                        operation: operation,
                        authorityEpoch: state.authorityEpoch,
                        fileName: fileName,
                        contentType: contentType,
                        content: content
                    )
                }
            }
        }
    }

    private func prepareOwnerTruthMediaTask(
        operation: OwnerTruthMediaPickerOperation,
        authorityEpoch: Int,
        fileName: String,
        contentType: String,
        content: Data
    ) {
        ownerTruthMediaImportQueue.async { [weak self] in
            let result: Result<Void, Error>
            do {
                let command = try OwnerTruthMediaCreationPolicy.makeCommand(
                    expectedAuthorityEpoch: authorityEpoch,
                    mediaKind: operation.mediaKind,
                    fileName: fileName,
                    contentType: contentType,
                    content: content,
                    allowExternalProcessing: operation.allowExternalProcessing
                )
                _ = try OwnerTruthMediaTaskStore.shared.prepare(
                    accountLease: operation.accountLease,
                    command: command,
                    content: content
                )
                result = .success(())
            } catch {
                result = .failure(error)
            }

            DispatchQueue.main.async {
                guard let self,
                      self.validateMediaOperation(
                        operation.accountLease,
                        archiveContext: operation.archiveContext,
                        at: .ui
                      ) else { return }
                switch result {
                case .failure(let error):
                    self.showToast(
                        (error as? LocalizedError)?.errorDescription ?? "素材保存失败，请稍后重试",
                        type: .error
                    )
                case .success:
                    self.showToast(
                        OwnerTruthMediaCreationPolicy.successMessage(for: operation.mediaKind),
                        type: .success
                    )
                    self.refreshOwnerTruthMediaTaskStatus()
                    OwnerTruthMediaTaskRecoveryCoordinator.shared.restore(
                        accountLease: operation.accountLease
                    ) { [weak self] report in
                        guard let self,
                              self.validateMediaOperation(
                                operation.accountLease,
                                archiveContext: operation.archiveContext,
                                at: .ui
                              ) else { return }
                        self.refreshOwnerTruthMediaTaskStatus()
                        if report.failedTaskCount > 0 {
                            self.showToast("素材已保存在本地，将稍后继续同步", type: .info)
                        }
                    }
                }
            }
        }
    }

    private func clearOwnerTruthMediaPickerOperation() {
        ownerTruthMediaPickerOperation = nil
    }

    private func presentAudioEntry() {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }
        guard let accountLease = captureMediaAccountLease() else {
            showToast("账号状态已变化，请重新进入档案馆", type: .error)
            return
        }
        let archiveContext = currentArchiveContext

        let entryViewController = MemoryArchiveAudioRecorderViewController(accountLease: accountLease)
        entryViewController.onSave = { [weak self] mediaMetadata, duration, note in
            guard let self,
                  self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .commit
                  ) else {
                self?.removeArchiveMedia(mediaMetadata, accountLease: accountLease)
                return
            }
            let item = MemoryArchiveItemFactory.makeAudioItem(
                localPath: mediaMetadata.relativePath,
                duration: duration,
                note: note,
                mediaMetadata: mediaMetadata,
                ownerUserId: accountLease.subjectId
            )
            guard self.repository.add(item) else {
                self.removeArchiveMedia(mediaMetadata, accountLease: accountLease)
                self.showToast("语音保存失败，请稍后重试", type: .error)
                return
            }
            guard self.validateMediaOperation(
                accountLease,
                archiveContext: archiveContext,
                at: .ui
            ) else { return }
            self.refreshContent()
            self.showToast("语音已封存", type: .success)
        }
        present(entryViewController, animated: true)
    }

    private func presentVideoEntry() {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }
        guard let accountLease = captureMediaAccountLease() else {
            showToast("账号状态已变化，请重新进入档案馆", type: .error)
            return
        }
        let archiveContext = currentArchiveContext

        let entryViewController = MemoryArchiveVideoEntryViewController()
        entryViewController.onCreateMockVideoArchive = { [weak self] in
            guard let self,
                  self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .commit
                  ) else { return }
            do {
                let item = try self.makeHiddenQAMockVideoArchiveItem(accountLease: accountLease)
                guard self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .commit
                ) else {
                    self.removeArchiveMedia(for: item, accountLease: accountLease)
                    return
                }
                guard self.repository.add(item) else {
                    self.removeArchiveMedia(for: item, accountLease: accountLease)
                    self.showToast("测试视频档案保存失败", type: .error)
                    return
                }
                guard self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .ui
                ) else { return }
                self.refreshContent()
                self.showToast("测试视频档案已生成", type: .success)
            } catch {
                self.showToast("测试视频档案生成失败", type: .error)
            }
        }
        present(entryViewController, animated: true)
    }

    private func makeHiddenQAMockVideoArchiveItem(
        accountLease: AccountLease
    ) throws -> MemoryArchiveItem {
        guard validateMediaAccountLease(accountLease, at: .commit) else {
            throw ArchiveImageSaveError.accountSessionChanged
        }
        let scope = ArchiveStorageScope(
            accountLease: accountLease,
            archiveOwnerId: accountLease.subjectId
        )
        guard scope.isValid else { throw ArchiveImageSaveError.accountSessionChanged }
        let mockVideoData = Data("DreamJourney hidden QA mock video placeholder".utf8)
        let videoMetadata = try mediaStore.write(
            mockVideoData,
            fileExtension: "mov",
            scope: scope,
            storageClass: .original
        )

        let thumbnailImage = UIGraphicsImageRenderer(size: CGSize(width: 160, height: 96)).image { context in
            DJDesignTokens.Color.surfaceContainer.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 160, height: 96))
            DJDesignTokens.Color.accentDeep.setFill()
            context.fill(CGRect(x: 56, y: 28, width: 48, height: 40))
        }
        guard let thumbnailData = thumbnailImage.jpegData(compressionQuality: 0.72) else {
            try? mediaStore.remove(videoMetadata, scope: scope, storageClass: .original)
            throw NSError(
                domain: "DreamJourney.Archive.VideoShell",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Unable to encode mock thumbnail"]
            )
        }
        let thumbnailMetadata: ArchiveMediaMetadata
        do {
            thumbnailMetadata = try mediaStore.write(
                thumbnailData,
                fileExtension: "jpg",
                scope: scope,
                storageClass: .thumbnail
            )
        } catch {
            try? mediaStore.remove(videoMetadata, scope: scope, storageClass: .original)
            throw error
        }
        guard validateMediaAccountLease(accountLease, at: .commit) else {
            try? mediaStore.remove(videoMetadata, scope: scope, storageClass: .original)
            try? mediaStore.remove(thumbnailMetadata, scope: scope, storageClass: .thumbnail)
            throw ArchiveImageSaveError.accountSessionChanged
        }

        return MemoryArchiveItemFactory.makeVideoItem(
            localPath: videoMetadata.relativePath,
            thumbnailPath: thumbnailMetadata.relativePath,
            fileSizeBytes: videoMetadata.sizeBytes,
            note: "隐藏 QA 生成的 mock 视频档案。",
            mediaMetadata: videoMetadata,
            thumbnailMetadata: thumbnailMetadata,
            ownerUserId: accountLease.subjectId
        )
    }

    private func presentPhotoEntry() {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }

        let entryViewController = MemoryArchivePhotoEntryViewController()
        entryViewController.onChoosePhoto = { [weak self] in
            self?.presentPhotoPicker()
        }
        entryViewController.onUseSamplePhoto = { [weak self] in
            self?.saveSamplePhotoToArchive()
        }
        present(entryViewController, animated: true)
    }

    private func presentPhotoPicker() {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }

        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
            showToast("无法打开相册", type: .error)
            return
        }

        guard let accountLease = captureMediaAccountLease() else {
            showToast("账号状态已变化，请重新进入档案馆", type: .error)
            return
        }

        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        picker.allowsEditing = false
        photoPickerAccountLease = accountLease
        photoPickerArchiveContext = currentArchiveContext
        present(picker, animated: true)
    }

    private func captureMediaAccountLease() -> AccountLease? {
        guard let userId = UserManager.shared.currentUser?.id,
              let accountLease = accountLeaseRuntime.capture(forSubjectId: userId),
              validateMediaAccountLease(accountLease, at: .request) else {
            return nil
        }
        return accountLease
    }

    private func validateMediaAccountLease(
        _ accountLease: AccountLease,
        at checkpoint: AccountLeaseCheckpoint
    ) -> Bool {
        accountLease.subjectId == UserManager.shared.currentUser?.id
            && accountLeaseRuntime.validate(accountLease, at: checkpoint).allowed
    }

    private func validateMediaOperation(
        _ accountLease: AccountLease,
        archiveContext: DigitalHumanContext,
        at checkpoint: AccountLeaseCheckpoint
    ) -> Bool {
        validateMediaAccountLease(accountLease, at: checkpoint)
            && archiveContext == currentArchiveContext
    }

    private func validatePhotoPickerOperation(
        _ accountLease: AccountLease,
        at checkpoint: AccountLeaseCheckpoint
    ) -> Bool {
        validateMediaAccountLease(accountLease, at: checkpoint)
            && photoPickerAccountLease == accountLease
            && photoPickerArchiveContext == currentArchiveContext
            && isSelfAutobiographyMode
    }

    private func clearPhotoPickerOperation() {
        photoPickerAccountLease = nil
        photoPickerArchiveContext = nil
    }

    private func removeArchiveMedia(
        _ mediaMetadata: ArchiveMediaMetadata,
        accountLease: AccountLease,
        storageClass: ArchiveMediaStorageClass = .original
    ) {
        let scope = ArchiveStorageScope(
            accountLease: accountLease,
            archiveOwnerId: accountLease.subjectId
        )
        try? mediaStore.remove(
            mediaMetadata,
            scope: scope,
            storageClass: storageClass
        )
    }

    private func removeArchiveMedia(
        for item: MemoryArchiveItem,
        accountLease: AccountLease
    ) {
        if let mediaMetadata = item.localMediaMetadata {
            removeArchiveMedia(mediaMetadata, accountLease: accountLease)
        }
        if let thumbnailMetadata = item.localThumbnailMetadata {
            removeArchiveMedia(
                thumbnailMetadata,
                accountLease: accountLease,
                storageClass: .thumbnail
            )
        }
    }

    private func saveImageToArchive(
        _ image: UIImage,
        accountLease: AccountLease
    ) throws -> ArchiveMediaMetadata {
        guard validateMediaAccountLease(accountLease, at: .commit) else {
            throw ArchiveImageSaveError.accountSessionChanged
        }
        guard let data = image.jpegData(compressionQuality: 0.86) else {
            throw ArchiveImageSaveError.jpegEncodingFailed
        }

        let scope = ArchiveStorageScope(
            accountLease: accountLease,
            archiveOwnerId: accountLease.subjectId
        )
        guard scope.isValid else { throw ArchiveImageSaveError.accountSessionChanged }
        let mediaMetadata = try mediaStore.write(
            data,
            fileExtension: "jpg",
            scope: scope,
            storageClass: .original
        )
        guard validateMediaAccountLease(accountLease, at: .commit) else {
            try? mediaStore.remove(mediaMetadata, scope: scope, storageClass: .original)
            throw ArchiveImageSaveError.accountSessionChanged
        }
        return mediaMetadata
    }

    private func imageBase64ForArchiveAnalysis(_ image: UIImage) -> String? {
        image.jpegData(compressionQuality: 0.72)?.base64EncodedString()
    }

    private func savePhotoArchiveItem(
        _ item: MemoryArchiveItem,
        image: UIImage,
        successMessage: String,
        accountLease: AccountLease,
        archiveContext: DigitalHumanContext
    ) {
        guard isSelfAutobiographyMode,
              validateMediaOperation(
                accountLease,
                archiveContext: archiveContext,
                at: .commit
              ) else {
            removeArchiveMedia(for: item, accountLease: accountLease)
            return
        }

        guard repository.add(item) else {
            removeArchiveMedia(for: item, accountLease: accountLease)
            showToast("照片保存失败，请稍后重试", type: .error)
            return
        }
        guard validateMediaOperation(
            accountLease,
            archiveContext: archiveContext,
            at: .ui
        ) else { return }
        refreshContent()
        showToast(successMessage, type: .success)
        analyzePhotoArchiveItemIfPossible(
            item,
            image: image,
            accountLease: accountLease,
            archiveContext: archiveContext
        )
    }

    private func analyzePhotoArchiveItemIfPossible(
        _ item: MemoryArchiveItem,
        image: UIImage,
        accountLease: AccountLease,
        archiveContext: DigitalHumanContext
    ) {
        guard validateMediaOperation(
                accountLease,
                archiveContext: archiveContext,
                at: .request
              ),
              DreamJourneyBackendClient.shared.isArchiveImageAnalysisConfigured else {
            return
        }

        DreamJourneyBackendClient.shared.fetchArchiveImageAnalysisRuntimeCapability { [weak self] result in
            guard let self,
                  self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .runtime
                  ) else { return }
            switch result {
            case .success(let capability):
                guard capability.canRunVisionAnalysis else {
                    markArchiveImageAnalysisUnavailable(
                        item,
                        capability: capability,
                        accountLease: accountLease,
                        archiveContext: archiveContext
                    )
                    return
                }
                requestRemoteArchiveImageAnalysis(
                    item,
                    image: image,
                    accountLease: accountLease,
                    archiveContext: archiveContext
                )
            case .failure(let error):
                markArchiveImageAnalysisFailed(
                    item,
                    reason: archiveAnalysisFailureReason(error),
                    accountLease: accountLease,
                    archiveContext: archiveContext
                )
            }
        }
    }

    private func requestRemoteArchiveImageAnalysis(
        _ item: MemoryArchiveItem,
        image: UIImage,
        accountLease: AccountLease,
        archiveContext: DigitalHumanContext
    ) {
        guard validateMediaOperation(
            accountLease,
            archiveContext: archiveContext,
            at: .request
        ) else {
            return
        }
        guard let imageBase64 = imageBase64ForArchiveAnalysis(image) else {
            guard validateMediaOperation(
                accountLease,
                archiveContext: archiveContext,
                at: .commit
            ) else { return }
            var updatedItem = item
            updatedItem.markAnalysisFailed(reason: "image_encoding_failed")
            repository.update(updatedItem, syncToBackend: true)
            guard validateMediaOperation(
                accountLease,
                archiveContext: archiveContext,
                at: .ui
            ) else { return }
            refreshContent()
            showToast("照片分析失败，可稍后重试", type: .error)
            return
        }

        DreamJourneyBackendClient.shared.requestArchiveImageAnalysis(
            userId: accountLease.subjectId,
            archiveItemId: item.id,
            imageBase64: imageBase64
        ) { [weak self] result in
            guard let self,
                  self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .runtime
                  ) else { return }
            var updatedItem = item
            switch result {
            case .success(let object):
                updatedItem.applyRemoteImageAnalysisResult(object)
                guard self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .commit
                ) else { return }
                repository.update(updatedItem, syncToBackend: true)
                guard self.validateMediaOperation(
                    accountLease,
                    archiveContext: archiveContext,
                    at: .ui
                ) else { return }
                refreshContent()
                if updatedItem.analysisStatus.isRetryableFailureLike {
                    showToast("AI 分析暂不可用，可稍后重试", type: .error)
                } else {
                    showToast("已生成图像分析", type: .success)
                }
            case .failure(let error):
                markArchiveImageAnalysisFailed(
                    item,
                    reason: archiveAnalysisFailureReason(error),
                    accountLease: accountLease,
                    archiveContext: archiveContext
                )
            }
        }
    }

    private func markArchiveImageAnalysisUnavailable(
        _ item: MemoryArchiveItem,
        capability: ArchiveImageAnalysisRuntimeCapability,
        accountLease: AccountLease,
        archiveContext: DigitalHumanContext
    ) {
        guard validateMediaOperation(
            accountLease,
            archiveContext: archiveContext,
            at: .commit
        ) else { return }
        var updatedItem = item
        updatedItem.markAnalysisUnavailableFromRuntime(
            provider: capability.provider,
            fallbackMode: capability.fallbackMode,
            message: capability.availabilityDisplayText
        )
        repository.update(updatedItem, syncToBackend: true)
        guard validateMediaOperation(
            accountLease,
            archiveContext: archiveContext,
            at: .ui
        ) else { return }
        refreshContent()
        showToast(capability.availabilityDisplayText, type: .error)
    }

    private func markArchiveImageAnalysisFailed(
        _ item: MemoryArchiveItem,
        reason: String,
        accountLease: AccountLease,
        archiveContext: DigitalHumanContext
    ) {
        guard validateMediaOperation(
            accountLease,
            archiveContext: archiveContext,
            at: .commit
        ) else { return }
        var updatedItem = item
        updatedItem.markAnalysisFailed(reason: reason)
        repository.update(updatedItem, syncToBackend: true)
        guard validateMediaOperation(
            accountLease,
            archiveContext: archiveContext,
            at: .ui
        ) else { return }
        refreshContent()
        showToast("AI 分析暂不可用，可稍后重试", type: .error)
    }

    private func archiveAnalysisFailureReason(_ error: Error) -> String {
        let normalized = error.localizedDescription
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? "backend_image_analysis_failed" : String(normalized.prefix(80))
    }

    private func saveSamplePhotoToArchive() {
        guard isSelfAutobiographyMode else {
            showReadOnlyArchiveToast()
            return
        }

        let image = UIImage(named: "default_memory_1") ?? makeFallbackArchiveImage()
        let archiveContext = currentArchiveContext
        guard let accountLease = captureMediaAccountLease() else {
            showToast("账号状态已变化，请重新进入档案馆", type: .error)
            return
        }
        do {
            let mediaMetadata = try saveImageToArchive(image, accountLease: accountLease)
            let item = MemoryArchiveItemFactory.makePhotoItem(
                localPath: mediaMetadata.relativePath,
                source: .samplePhoto,
                mediaMetadata: mediaMetadata,
                ownerUserId: accountLease.subjectId
            )
            savePhotoArchiveItem(
                item,
                image: image,
                successMessage: "照片已封存",
                accountLease: accountLease,
                archiveContext: archiveContext
            )
        } catch {
            showToast("照片保存失败", type: .error)
        }
    }

    private func makeFallbackArchiveImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 640))
        return renderer.image { context in
            DJDesignTokens.Color.surfaceContainer.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 900, height: 640))
            DJDesignTokens.Color.accent.withAlphaComponent(0.28).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 620, y: 80, width: 180, height: 180))
            DJDesignTokens.Color.accentDeep.withAlphaComponent(0.20).setFill()
            context.cgContext.fill(CGRect(x: 0, y: 440, width: 900, height: 200))
        }
    }

    private func showReadOnlyArchiveToast() {
        showToast("家人故事仅可阅读，切回自己后可管理我的自传", type: .info)
    }
}

// MARK: - Default-off formal candidate confirmation

final class OwnerTruthInterviewCandidateMemoryActivationInboxViewController: UIViewController {
    private let accountLease: AccountLease
    private let useCase: OwnerTruthInterviewCandidateMemoryActivationInboxUseCase
    private let projectionRecoveryUseCase: OwnerTruthInterviewCandidateMemoryProjectionRecoveryInboxUseCase
    private let activationClient: OwnerTruthInterviewCandidateMemoryActivationClient
    private let accountLeaseRuntime: AccountLeaseRuntimePort
    private let releasePolicyAvailable: () -> Bool
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let statusLabel = UILabel()
    private let projectionRecoverySummaryLabel = UILabel()
    private var projectionRecoverySummaryHeightConstraint: NSLayoutConstraint!
    private let emptyStateLabel = UILabel()
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )

    private var renderedState = OwnerTruthInterviewCandidateMemoryActivationInboxViewState.idle
    private var activationUseCase: OwnerTruthInterviewCandidateMemoryActivationUseCase?

    init(
        accountLease: AccountLease,
        inboxClient: OwnerTruthInterviewCandidateMemoryActivationInboxClient = DreamJourneyBackendClient.shared,
        projectionRecoveryInboxClient: OwnerTruthInterviewCandidateMemoryProjectionRecoveryInboxClient = DreamJourneyBackendClient.shared,
        activationClient: OwnerTruthInterviewCandidateMemoryActivationClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        releasePolicyAvailable: @escaping () -> Bool = {
            FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthCandidateReview)
                .allowed
        }
    ) {
        self.accountLease = accountLease
        self.activationClient = activationClient
        self.accountLeaseRuntime = accountLeaseRuntime
        self.releasePolicyAvailable = releasePolicyAvailable
        useCase = OwnerTruthInterviewCandidateMemoryActivationInboxUseCase(
            accountLease: accountLease,
            client: inboxClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        projectionRecoveryUseCase = OwnerTruthInterviewCandidateMemoryProjectionRecoveryInboxUseCase(
            accountLease: accountLease,
            client: projectionRecoveryInboxClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "纳入正式记忆"
        view.backgroundColor = DJDesignTokens.Color.background
        view.accessibilityIdentifier = "owner-truth-memory-activation-inbox"
        navigationItem.rightBarButtonItem = refreshButton
        configureHeader()
        configureTableView()
        configureUseCase()
        configureProjectionRecoveryUseCase()
        render(useCase.viewState)
        renderProjectionRecovery(projectionRecoveryUseCase.viewState)
        useCase.send(.refresh)
        projectionRecoveryUseCase.send(.refresh)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
    }

    private func configureHeader() {
        statusLabel.font = DJDesignTokens.Font.body(14)
        statusLabel.textColor = DJDesignTokens.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.text = "已确认的记忆线索，等待你明确纳入正式记忆。"
        statusLabel.accessibilityIdentifier = "owner-truth-memory-activation-inbox-status"
        view.addSubview(statusLabel)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        projectionRecoverySummaryLabel.font = DJDesignTokens.Font.body(14)
        projectionRecoverySummaryLabel.textColor = DJDesignTokens.Color.textSecondary
        projectionRecoverySummaryLabel.numberOfLines = 0
        projectionRecoverySummaryLabel.isHidden = true
        projectionRecoverySummaryLabel.accessibilityIdentifier = "owner-truth-memory-projection-recovery-summary"
        view.addSubview(projectionRecoverySummaryLabel)
        projectionRecoverySummaryLabel.translatesAutoresizingMaskIntoConstraints = false
        projectionRecoverySummaryHeightConstraint = projectionRecoverySummaryLabel.heightAnchor.constraint(equalToConstant: 0)
        projectionRecoverySummaryHeightConstraint.isActive = true
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(
            OwnerTruthCandidateMemoryActivationInboxCell.self,
            forCellReuseIdentifier: OwnerTruthCandidateMemoryActivationInboxCell.reuseIdentifier
        )
        tableView.accessibilityIdentifier = "owner-truth-memory-activation-inbox-list"

        emptyStateLabel.font = DJDesignTokens.Font.body(15)
        emptyStateLabel.textColor = DJDesignTokens.Color.textTertiary
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0
        emptyStateLabel.isHidden = true
        emptyStateLabel.accessibilityIdentifier = "owner-truth-memory-activation-inbox-empty"
        tableView.backgroundView = emptyStateLabel

        view.addSubview(tableView)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            projectionRecoverySummaryLabel.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 6),
            projectionRecoverySummaryLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            projectionRecoverySummaryLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            tableView.topAnchor.constraint(equalTo: projectionRecoverySummaryLabel.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func configureProjectionRecoveryUseCase() {
        projectionRecoveryUseCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                renderProjectionRecovery(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.renderProjectionRecovery(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthInterviewCandidateMemoryActivationInboxViewState) {
        renderedState = state
        let isActivating = activationUseCase?.viewState.phase == .activating
        refreshButton.isEnabled = state.phase != .loading && !isActivating
        if !isActivating {
            statusLabel.text = statusText(for: state)
        }
        emptyStateLabel.text = emptyText(for: state)
        emptyStateLabel.isHidden = emptyStateLabel.text == nil
        tableView.isUserInteractionEnabled = state.phase == .ready && !isActivating
        tableView.reloadData()
    }

    /// This read is intentionally non-blocking: failure or absence of the
    /// server-side materialization summary must never alter activation actions.
    private func renderProjectionRecovery(
        _ state: OwnerTruthInterviewCandidateMemoryProjectionRecoveryInboxViewState
    ) {
        guard state.phase == .ready,
              let itemCount = state.inbox?.items.count,
              itemCount > 0 else {
            projectionRecoverySummaryLabel.text = nil
            projectionRecoverySummaryLabel.isHidden = true
            projectionRecoverySummaryHeightConstraint.isActive = true
            return
        }
        projectionRecoverySummaryLabel.text = "\(itemCount) 项正式记忆正在整理，完成后将自动可用。"
        projectionRecoverySummaryLabel.isHidden = false
        projectionRecoverySummaryHeightConstraint.isActive = false
    }

    private func statusText(for state: OwnerTruthInterviewCandidateMemoryActivationInboxViewState) -> String {
        switch state.phase {
        case .idle:
            return "正在准备待纳入的正式记忆。"
        case .unavailable:
            return "待纳入正式记忆暂未开放。"
        case .loading:
            return "正在读取待纳入的正式记忆。"
        case .ready:
            return "已确认的记忆线索，等待你明确纳入正式记忆。"
        case .empty:
            return "当前没有等待纳入正式记忆的线索。"
        case .failed:
            return "暂时无法读取待纳入的正式记忆，请稍后重试。"
        }
    }

    private func emptyText(for state: OwnerTruthInterviewCandidateMemoryActivationInboxViewState) -> String? {
        switch state.phase {
        case .empty:
            return "你确认的记忆线索会在这里等待你明确纳入正式记忆。"
        case .unavailable:
            return "该功能仅会在获准的发布策略下开放。"
        case .failed:
            return "请点右上角重新载入。"
        default:
            return nil
        }
    }

    private func presentActivationConfirmation(
        item: OwnerTruthInterviewCandidateMemoryActivationInboxItem,
        inbox: OwnerTruthInterviewCandidateMemoryActivationInbox
    ) {
        let alert = UIAlertController(
            title: "纳入正式记忆",
            message: "这项已确认的记忆线索将被明确纳入正式记忆。请确认后继续。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "确认纳入", style: .default) { [weak self] _ in
            self?.activate(item: item, from: inbox)
        })
        present(alert, animated: true)
    }

    private func activate(
        item: OwnerTruthInterviewCandidateMemoryActivationInboxItem,
        from inbox: OwnerTruthInterviewCandidateMemoryActivationInbox
    ) {
        guard releasePolicyAvailable(),
              accountLeaseRuntime.validate(accountLease, at: .request).allowed,
              inbox.isBound(to: accountLease),
              inbox.items.contains(item) else {
            failClosedForUnavailableState()
            return
        }

        let activationUseCase = OwnerTruthInterviewCandidateMemoryActivationUseCase(
            accountLease: accountLease,
            activationInbox: inbox,
            item: item,
            client: activationClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        self.activationUseCase = activationUseCase
        activationUseCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                handleActivationState(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.handleActivationState(state)
                }
            }
        }
        activationUseCase.send(.activate)
    }

    private func handleActivationState(_ state: OwnerTruthInterviewCandidateMemoryActivationViewState) {
        switch state.phase {
        case .idle:
            break
        case .activating:
            refreshButton.isEnabled = false
            tableView.isUserInteractionEnabled = false
            statusLabel.text = "正在纳入正式记忆。"
        case .activated:
            activationUseCase = nil
            refreshButton.isEnabled = false
            tableView.isUserInteractionEnabled = false
            statusLabel.text = "已纳入正式记忆，正在刷新待办。"
            useCase.send(.refresh)
        case .failed:
            activationUseCase = nil
            statusLabel.text = "暂时无法纳入正式记忆，请稍后重试。"
            refreshButton.isEnabled = renderedState.phase != .loading
            tableView.isUserInteractionEnabled = renderedState.phase == .ready
        case .unavailable:
            activationUseCase = nil
            failClosedForUnavailableState()
        }
    }

    private func failClosedForUnavailableState() {
        activationUseCase = nil
        refreshButton.isEnabled = false
        tableView.isUserInteractionEnabled = false
        statusLabel.text = "当前无法纳入正式记忆。"
        useCase.send(.refresh)
    }

    @objc private func refreshTapped() {
        guard activationUseCase == nil else { return }
        useCase.send(.refresh)
        projectionRecoveryUseCase.send(.refresh)
    }
}

extension OwnerTruthInterviewCandidateMemoryActivationInboxViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        renderedState.inbox?.items.count ?? 0
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OwnerTruthCandidateMemoryActivationInboxCell.reuseIdentifier,
            for: indexPath
        ) as! OwnerTruthCandidateMemoryActivationInboxCell
        if let item = renderedState.inbox?.items[indexPath.row] {
            cell.configure(item)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard releasePolicyAvailable(),
              accountLeaseRuntime.validate(accountLease, at: .ui).allowed,
              let inbox = renderedState.inbox,
              inbox.isBound(to: accountLease),
              inbox.items.indices.contains(indexPath.row),
              activationUseCase == nil else {
            failClosedForUnavailableState()
            return
        }
        tableView.deselectRow(at: indexPath, animated: true)
        presentActivationConfirmation(item: inbox.items[indexPath.row], inbox: inbox)
    }
}

private final class OwnerTruthCandidateMemoryActivationInboxCell: UITableViewCell {
    static let reuseIdentifier = "OwnerTruthCandidateMemoryActivationInboxCell"

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = DJDesignTokens.Color.surface
        selectionStyle = .default
        titleLabel.font = DJDesignTokens.Font.body(16)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        detailLabel.font = DJDesignTokens.Font.label(13)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        let stack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        stack.axis = .vertical
        stack.spacing = 4
        contentView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
        ])
        accessibilityIdentifier = "owner-truth-memory-activation-inbox-item"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_: OwnerTruthInterviewCandidateMemoryActivationInboxItem) {
        titleLabel.text = "已确认的记忆线索"
        detailLabel.text = "等待你明确纳入正式记忆"
        accessibilityLabel = "已确认的记忆线索，等待你明确纳入正式记忆"
    }
}

final class OwnerTruthInterviewCandidateConfirmationInboxViewController: UIViewController {
    private enum Section: Int, CaseIterable {
        case pendingConfirmation
        case activationRecovery

        var title: String {
            switch self {
            case .pendingConfirmation: return "待确认"
            case .activationRecovery: return "待完成写入"
            }
        }
    }

    private let accountLease: AccountLease
    private let focusedReviewBatchID: OwnerTruthRecordID?
    private let useCase: OwnerTruthInterviewCandidateConfirmationInboxUseCase
    private let activationInboxUseCase: OwnerTruthInterviewCandidateMemoryActivationInboxUseCase
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let statusLabel = UILabel()
    private let emptyStateLabel = UILabel()
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )

    private var renderedState = OwnerTruthInterviewCandidateConfirmationInboxViewState.idle
    private var renderedActivationState = OwnerTruthInterviewCandidateMemoryActivationInboxViewState.idle
    private var visibleItems: [OwnerTruthInterviewCandidateConfirmationInboxItem] = []
    private var recoveryItems: [OwnerTruthInterviewCandidateMemoryActivationInboxItem] = []

    /// Simulator-only observation for the focused handoff smoke. It exposes
    /// opaque review-batch handles only, never Candidate content or decisions.
    var focusedReviewBatchIDForUIQA: OwnerTruthRecordID? { focusedReviewBatchID }
    var visibleReviewBatchIDsForUIQA: [OwnerTruthRecordID] {
        visibleItems.map(\.reviewBatchID)
    }

    init(
        accountLease: AccountLease,
        focusedReviewBatchID: OwnerTruthRecordID? = nil,
        client: OwnerTruthInterviewCandidateConfirmationInboxClient = DreamJourneyBackendClient.shared,
        activationInboxClient: OwnerTruthInterviewCandidateMemoryActivationInboxClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        releasePolicyAvailable: @escaping () -> Bool = {
            FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthCandidateReview)
                .allowed
        }
    ) {
        self.accountLease = accountLease
        self.focusedReviewBatchID = focusedReviewBatchID
        useCase = OwnerTruthInterviewCandidateConfirmationInboxUseCase(
            accountLease: accountLease,
            focusedReviewBatchID: focusedReviewBatchID,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        activationInboxUseCase = OwnerTruthInterviewCandidateMemoryActivationInboxUseCase(
            accountLease: accountLease,
            client: activationInboxClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = focusedReviewBatchID == nil ? "待确认记忆" : "本次待确认记忆"
        view.backgroundColor = DJDesignTokens.Color.background
        navigationItem.rightBarButtonItem = refreshButton
        configureHeader()
        configureTableView()
        configureUseCase()
        configureActivationInboxUseCase()
        render(useCase.viewState)
        renderActivationInbox(activationInboxUseCase.viewState)
        useCase.send(.refresh)
        activationInboxUseCase.send(.refresh)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
    }

    private func configureHeader() {
        statusLabel.font = DJDesignTokens.Font.body(14)
        statusLabel.textColor = DJDesignTokens.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.text = "确认后会直接写入正式记忆；不想保留的内容可以丢弃。"
        statusLabel.accessibilityIdentifier = "owner-truth-candidate-confirmation-inbox-status"
        view.addSubview(statusLabel)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(
            OwnerTruthCandidateConfirmationInboxCell.self,
            forCellReuseIdentifier: OwnerTruthCandidateConfirmationInboxCell.reuseIdentifier
        )
        tableView.accessibilityIdentifier = "owner-truth-candidate-confirmation-inbox-list"

        emptyStateLabel.font = DJDesignTokens.Font.body(15)
        emptyStateLabel.textColor = DJDesignTokens.Color.textTertiary
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0
        emptyStateLabel.isHidden = true
        tableView.backgroundView = emptyStateLabel

        view.addSubview(tableView)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            tableView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func configureActivationInboxUseCase() {
        activationInboxUseCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                renderActivationInbox(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.renderActivationInbox(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthInterviewCandidateConfirmationInboxViewState) {
        renderedState = state
        visibleItems = visibleItems(for: state)
        updateCombinedPresentation()
    }

    private func renderActivationInbox(
        _ state: OwnerTruthInterviewCandidateMemoryActivationInboxViewState
    ) {
        renderedActivationState = state
        let items = state.inbox?.items ?? []
        recoveryItems = focusedReviewBatchID.map { focusedID in
            items.filter { $0.reviewBatchID == focusedID }
        } ?? items
        updateCombinedPresentation()
    }

    private func updateCombinedPresentation() {
        let confirmationRefreshAllowed = renderedState.phase != .loading
            && (renderedState.phase != .unavailable || renderedState.notice == .contextChanged)
        refreshButton.isEnabled = confirmationRefreshAllowed
            && renderedActivationState.phase != .loading
        if !recoveryItems.isEmpty {
            statusLabel.text = visibleItems.isEmpty
                ? "有已确认的记忆尚未完成写入，点选后即可重试。"
                : "确认后会直接写入正式记忆；另有 \(recoveryItems.count) 条可恢复的写入任务。"
        } else {
            statusLabel.text = statusText(for: renderedState)
        }
        let emptyText = visibleItems.isEmpty && recoveryItems.isEmpty
            ? emptyText(for: renderedState)
            : nil
        emptyStateLabel.text = emptyText
        emptyStateLabel.isHidden = emptyText == nil
        tableView.reloadData()
    }

    private func statusText(for state: OwnerTruthInterviewCandidateConfirmationInboxViewState) -> String {
        switch state.phase {
        case .idle:
            return "正在准备待确认记忆。"
        case .unavailable:
            switch state.notice {
            case .contentUnavailable:
                return focusedReviewBatchID == nil
                    ? "待确认内容已更新，当前不可用。"
                    : "本次待确认内容已失效，无法继续确认。"
            case .contextChanged:
                return "待确认内容已更新，请重新载入。"
            case .releasePolicyDisabled:
                return "待确认记忆暂未开放。"
            case .invalidVault, .accountUnavailable, .staleAccountLease, .requestFailed, nil:
                return "待确认记忆暂未开放。"
            }
        case .loading:
            return "正在读取待确认记忆。"
        case .ready:
            return focusedReviewBatchID == nil || !visibleItems.isEmpty
                ? "确认后会直接写入正式记忆；不想保留的内容可以丢弃。"
                : "本次整理尚未准备好待确认内容。"
        case .empty:
            return "当前没有需要你确认的记忆。"
        case .failed:
            return "暂时无法读取待确认记忆，请稍后重试。"
        }
    }

    private func emptyText(for state: OwnerTruthInterviewCandidateConfirmationInboxViewState) -> String? {
        switch state.phase {
        case .empty:
            return focusedReviewBatchID == nil
                ? "你的访谈线索确认完成后，会在这里等待你确认。"
                : "本次整理完成后，待确认内容会出现在这里。"
        case .ready where focusedReviewBatchID != nil && visibleItems.isEmpty:
            return "本次整理尚未准备好待确认内容。"
        case .unavailable:
            switch state.notice {
            case .contentUnavailable, .contextChanged:
                return nil
            case .releasePolicyDisabled, .invalidVault, .accountUnavailable, .staleAccountLease,
                 .requestFailed, nil:
                return "该功能仅会在获准的发布策略下开放。"
            }
        case .failed:
            return "请点右上角重新载入。"
        default:
            return nil
        }
    }

    private func visibleItems(
        for state: OwnerTruthInterviewCandidateConfirmationInboxViewState
    ) -> [OwnerTruthInterviewCandidateConfirmationInboxItem] {
        guard let focusedReviewBatchID else {
            return state.inbox?.items ?? []
        }
        return (state.inbox?.items ?? []).filter {
            $0.reviewBatchID == focusedReviewBatchID && $0.readiness == .reviewReady
        }
    }

    @objc private func refreshTapped() {
        useCase.send(.refresh)
        activationInboxUseCase.send(.refresh)
    }

    private var visibleSections: [Section] {
        Section.allCases.filter { section in
            switch section {
            case .pendingConfirmation: return !visibleItems.isEmpty
            case .activationRecovery: return !recoveryItems.isEmpty
            }
        }
    }
}

extension OwnerTruthInterviewCandidateConfirmationInboxViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        visibleSections.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard visibleSections.indices.contains(section) else { return nil }
        return visibleSections[section].title
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard visibleSections.indices.contains(section) else { return 0 }
        switch visibleSections[section] {
        case .pendingConfirmation: return visibleItems.count
        case .activationRecovery: return recoveryItems.count
        }
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OwnerTruthCandidateConfirmationInboxCell.reuseIdentifier,
            for: indexPath
        ) as! OwnerTruthCandidateConfirmationInboxCell
        if visibleSections.indices.contains(indexPath.section) {
            switch visibleSections[indexPath.section] {
            case .pendingConfirmation where visibleItems.indices.contains(indexPath.row):
                cell.configure(visibleItems[indexPath.row])
            case .activationRecovery where recoveryItems.indices.contains(indexPath.row):
                cell.configureRecovery()
            default:
                break
            }
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard visibleSections.indices.contains(indexPath.section) else { return }
        tableView.deselectRow(at: indexPath, animated: true)
        switch visibleSections[indexPath.section] {
        case .pendingConfirmation:
            guard let inbox = renderedState.inbox,
                  inbox.isBound(to: accountLease),
                  visibleItems.indices.contains(indexPath.row) else { return }
            navigationController?.pushViewController(
                OwnerTruthInterviewCandidateConfirmationViewController(
                    accountLease: accountLease,
                    reviewBatchID: visibleItems[indexPath.row].reviewBatchID
                ),
                animated: true
            )
        case .activationRecovery:
            guard let inbox = renderedActivationState.inbox,
                  inbox.isBound(to: accountLease),
                  recoveryItems.indices.contains(indexPath.row) else { return }
            navigationController?.pushViewController(
                OwnerTruthInterviewCandidateMemoryActivationInboxViewController(
                    accountLease: accountLease
                ),
                animated: true
            )
        }
    }
}

private final class OwnerTruthCandidateConfirmationInboxCell: UITableViewCell {
    static let reuseIdentifier = "OwnerTruthCandidateConfirmationInboxCell"

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = DJDesignTokens.Color.surface
        accessoryType = .disclosureIndicator
        titleLabel.font = DJDesignTokens.Font.body(16)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        detailLabel.font = DJDesignTokens.Font.label(13)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        let stack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        stack.axis = .vertical
        stack.spacing = 4
        contentView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -28),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ item: OwnerTruthInterviewCandidateConfirmationInboxItem) {
        titleLabel.text = "一组待确认线索"
        let readiness: String
        switch item.readiness {
        case .reviewReady: readiness = "可确认"
        case .noCandidates: readiness = "暂无候选"
        case .awaitingExtraction: readiness = "整理中"
        case .extractionFailed: readiness = "整理失败"
        case .extractionQuarantined: readiness = "等待处理"
        }
        detailLabel.text = "普通线索 \(item.batchCandidateCount) 条 · 逐条确认 \(item.singleCandidateCount) 条 · \(readiness)"
        accessibilityLabel = "\(titleLabel.text ?? "")，\(detailLabel.text ?? "")"
    }

    func configureRecovery() {
        titleLabel.text = "继续写入正式记忆"
        detailLabel.text = "这条记忆已确认，上次写入未完成"
        accessibilityLabel = "继续写入正式记忆，这条记忆已确认，上次写入未完成"
    }
}

final class OwnerTruthInterviewCandidateConfirmationViewController: UIViewController {
    private enum Section: Int, CaseIterable {
        case batch
        case single

        var title: String {
            switch self {
            case .batch: return "可确认的普通线索"
            case .single: return "需要逐条确认"
            }
        }
    }

    private let accountLease: AccountLease
    private let readUseCase: OwnerTruthInterviewCandidateConfirmationUseCase
    private let batchActionClient: OwnerTruthInterviewCandidateConfirmationActionClient
    private let singleActionClient: OwnerTruthInterviewCandidateConfirmationSingleActionClient
    private let confirmationClient: OwnerTruthInterviewCandidateConfirmationClient
    private let activationClient: OwnerTruthInterviewCandidateMemoryActivationClient
    private let accountLeaseRuntime: AccountLeaseRuntimePort
    private let releasePolicyAvailable: () -> Bool
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let statusLabel = UILabel()
    private let emptyStateLabel = UILabel()
    private let confirmSelectionButton = UIButton(type: .system)
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )

    private var renderedState = OwnerTruthInterviewCandidateConfirmationViewState.idle
    private var selectedBatchCandidateIDs = Set<OwnerTruthRecordID>()
    private var batchActionUseCase: OwnerTruthInterviewCandidateConfirmationActionUseCase?
    private var singleActionUseCase: OwnerTruthInterviewCandidateConfirmationSingleActionUseCase?
    private var isRefreshingAfterCandidateAction = false
    private var isCandidateActionInFlight = false
    private var actionConfigurationGeneration: UInt = 0
    private var candidateActionReloadStatusText: String?
    private var pendingActivationCandidateIDs: [OwnerTruthRecordID] = []
    private var activationConfirmation: OwnerTruthInterviewCandidateConfirmation?
    private var activationEligibility: OwnerTruthInterviewCandidateMemoryActivationEligibility?
    private var activeActivationUseCase: OwnerTruthInterviewCandidateMemoryActivationUseCase?
    private var formalActivationDidFail = false

    init(
        accountLease: AccountLease,
        reviewBatchID: OwnerTruthRecordID,
        confirmationClient: OwnerTruthInterviewCandidateConfirmationClient = DreamJourneyBackendClient.shared,
        batchActionClient: OwnerTruthInterviewCandidateConfirmationActionClient = DreamJourneyBackendClient.shared,
        singleActionClient: OwnerTruthInterviewCandidateConfirmationSingleActionClient = DreamJourneyBackendClient.shared,
        activationClient: OwnerTruthInterviewCandidateMemoryActivationClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        releasePolicyAvailable: @escaping () -> Bool = {
            FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthCandidateReview)
                .allowed
        }
    ) {
        self.accountLease = accountLease
        self.confirmationClient = confirmationClient
        self.batchActionClient = batchActionClient
        self.singleActionClient = singleActionClient
        self.activationClient = activationClient
        self.accountLeaseRuntime = accountLeaseRuntime
        self.releasePolicyAvailable = releasePolicyAvailable
        readUseCase = OwnerTruthInterviewCandidateConfirmationUseCase(
            accountLease: accountLease,
            reviewBatchID: reviewBatchID,
            client: confirmationClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "待确认记忆"
        view.backgroundColor = DJDesignTokens.Color.background
        navigationItem.rightBarButtonItem = refreshButton
        configureViews()
        configureReadUseCase()
        render(readUseCase.viewState)
        readUseCase.send(.refresh)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
    }

    private func configureViews() {
        statusLabel.font = DJDesignTokens.Font.body(14)
        statusLabel.textColor = DJDesignTokens.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-candidate-confirmation-status"

        confirmSelectionButton.titleLabel?.font = DJDesignTokens.Font.body(15)
        confirmSelectionButton.setTitleColor(.white, for: .normal)
        confirmSelectionButton.setTitleColor(DJDesignTokens.Color.textTertiary, for: .disabled)
        confirmSelectionButton.backgroundColor = DJDesignTokens.Color.accentDeep
        confirmSelectionButton.layer.cornerRadius = 12
        confirmSelectionButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        confirmSelectionButton.accessibilityIdentifier = "owner-truth-candidate-confirmation-batch-submit"
        confirmSelectionButton.addTarget(self, action: #selector(confirmSelectionTapped), for: .touchUpInside)

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(
            OwnerTruthCandidateConfirmationCell.self,
            forCellReuseIdentifier: OwnerTruthCandidateConfirmationCell.reuseIdentifier
        )
        tableView.accessibilityIdentifier = "owner-truth-candidate-confirmation-list"

        emptyStateLabel.font = DJDesignTokens.Font.body(15)
        emptyStateLabel.textColor = DJDesignTokens.Color.textTertiary
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0
        emptyStateLabel.isHidden = true
        tableView.backgroundView = emptyStateLabel

        view.addSubview(statusLabel)
        view.addSubview(confirmSelectionButton)
        view.addSubview(tableView)
        [statusLabel, confirmSelectionButton, tableView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            confirmSelectionButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            confirmSelectionButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            confirmSelectionButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            tableView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: confirmSelectionButton.topAnchor, constant: -8),
        ])
    }

    private func configureReadUseCase() {
        readUseCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthInterviewCandidateConfirmationViewState) {
        renderedState = state
        if state.phase != .loading {
            isRefreshingAfterCandidateAction = false
            candidateActionReloadStatusText = nil
        }
        refreshButton.isEnabled = canManuallyRefresh(state)
        if let confirmation = state.confirmation {
            let validBatchIDs = Set(confirmation.batchCandidates.map(\.id))
            selectedBatchCandidateIDs.formIntersection(validBatchIDs)
            configureActionUseCases(confirmation)
        } else {
            selectedBatchCandidateIDs.removeAll()
            invalidateActionConfiguration()
        }
        tableView.isUserInteractionEnabled = isCandidateInteractionAllowed
        statusLabel.text = candidateActionReloadStatusText ?? statusText(for: state)
        emptyStateLabel.text = emptyText(for: state)
        emptyStateLabel.isHidden = emptyStateLabel.text == nil
        updateBatchButton()
        tableView.reloadData()
    }

    private func configureActionUseCases(_ confirmation: OwnerTruthInterviewCandidateConfirmation) {
        actionConfigurationGeneration &+= 1
        let configurationGeneration = actionConfigurationGeneration
        batchActionUseCase = OwnerTruthInterviewCandidateConfirmationActionUseCase(
            accountLease: accountLease,
            confirmation: confirmation,
            client: batchActionClient,
            confirmationReader: confirmationClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        batchActionUseCase?.onViewStateChange = { [weak self] state in
            self?.handleBatchActionState(state, configurationGeneration: configurationGeneration)
        }
        singleActionUseCase = OwnerTruthInterviewCandidateConfirmationSingleActionUseCase(
            accountLease: accountLease,
            confirmation: confirmation,
            client: singleActionClient,
            confirmationReader: confirmationClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        singleActionUseCase?.onViewStateChange = { [weak self] state in
            self?.handleSingleActionState(state, configurationGeneration: configurationGeneration)
        }
    }

    private func handleBatchActionState(
        _ state: OwnerTruthInterviewCandidateConfirmationActionViewState,
        configurationGeneration: UInt
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard self.actionConfigurationGeneration == configurationGeneration else { return }
            switch state.phase {
            case .submitting, .reconciling:
                self.isCandidateActionInFlight = true
                self.refreshButton.isEnabled = false
                confirmSelectionButton.isEnabled = false
                tableView.isUserInteractionEnabled = false
                statusLabel.text = "正在确认所选普通线索。"
            case .confirmed:
                guard let confirmation = self.renderedState.confirmation,
                      let result = state.latestResult else {
                    self.refreshAfterCandidateAction(statusText: "确认结果异常，请重新载入。")
                    return
                }
                self.beginFormalMemoryActivation(
                    confirmation: confirmation,
                    eligibility: .batchConfirmation(result),
                    candidateIDs: result.acceptedCandidateIDs
                )
            case .unavailable:
                self.refreshAfterCandidateAction(
                    statusText: batchActionText(for: state.notice)
                )
            case .failed:
                if self.requiresCandidateConfirmationReload(for: state.notice) {
                    self.refreshAfterCandidateAction(
                        statusText: batchActionText(for: state.notice)
                    )
                } else {
                    self.isCandidateActionInFlight = false
                    statusLabel.text = batchActionText(for: state.notice)
                    tableView.isUserInteractionEnabled = self.isCandidateInteractionAllowed
                    self.updateBatchButton()
                    self.refreshButton.isEnabled = self.canManuallyRefresh(self.renderedState)
                }
            case .idle:
                break
            }
        }
    }

    private func handleSingleActionState(
        _ state: OwnerTruthInterviewCandidateConfirmationSingleActionViewState,
        configurationGeneration: UInt
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard self.actionConfigurationGeneration == configurationGeneration else { return }
            switch state.phase {
            case .submitting, .reconciling:
                self.isCandidateActionInFlight = true
                self.refreshButton.isEnabled = false
                tableView.isUserInteractionEnabled = false
                confirmSelectionButton.isEnabled = false
                statusLabel.text = "正在记录逐条确认结果。"
            case .confirmed:
                guard let confirmation = self.renderedState.confirmation,
                      let result = state.latestResult else {
                    self.refreshAfterCandidateAction(statusText: "确认结果异常，请重新载入。")
                    return
                }
                switch result.decision {
                case .accepted, .corrected:
                    self.beginFormalMemoryActivation(
                        confirmation: confirmation,
                        eligibility: .singleConfirmation(result),
                        candidateIDs: [result.candidateID]
                    )
                case .rejected:
                    self.refreshAfterCandidateAction(statusText: "已丢弃这条记忆。")
                case .pending, .invalidated:
                    self.refreshAfterCandidateAction(statusText: "确认结果异常，请重新载入。")
                }
            case .unavailable:
                self.refreshAfterCandidateAction(
                    statusText: singleActionText(for: state.notice)
                )
            case .failed:
                if self.requiresCandidateConfirmationReload(for: state.notice) {
                    self.refreshAfterCandidateAction(
                        statusText: singleActionText(for: state.notice)
                    )
                } else {
                    self.isCandidateActionInFlight = false
                    tableView.isUserInteractionEnabled = self.isCandidateInteractionAllowed
                    statusLabel.text = singleActionText(for: state.notice)
                    self.updateBatchButton()
                    self.refreshButton.isEnabled = self.canManuallyRefresh(self.renderedState)
                }
            case .idle:
                break
            }
        }
    }

    private func refreshAfterCandidateAction(statusText: String) {
        guard !isRefreshingAfterCandidateAction else { return }
        isRefreshingAfterCandidateAction = true
        candidateActionReloadStatusText = statusText
        invalidateActionConfiguration()
        render(
            OwnerTruthInterviewCandidateConfirmationViewState(
                phase: .loading,
                confirmation: nil,
                notice: nil
            )
        )
        self.statusLabel.text = statusText
        readUseCase.send(.refresh)
    }

    private func beginFormalMemoryActivation(
        confirmation: OwnerTruthInterviewCandidateConfirmation,
        eligibility: OwnerTruthInterviewCandidateMemoryActivationEligibility,
        candidateIDs: [OwnerTruthRecordID]
    ) {
        let eligibleIDs = eligibility.eligibleCandidateIDs
        let orderedIDs = candidateIDs.filter { eligibleIDs.contains($0) }
        guard !orderedIDs.isEmpty else {
            refreshAfterCandidateAction(statusText: "没有可写入的记忆，请重新载入。")
            return
        }
        pendingActivationCandidateIDs = orderedIDs
        activationConfirmation = confirmation
        activationEligibility = eligibility
        formalActivationDidFail = false
        isCandidateActionInFlight = true
        activateNextConfirmedCandidate()
    }

    private func activateNextConfirmedCandidate() {
        guard !pendingActivationCandidateIDs.isEmpty else {
            let status = formalActivationDidFail
                ? "确认已保存，部分记忆写入失败；可从待确认记忆重试。"
                : "已写入正式记忆。"
            clearFormalActivationState()
            refreshAfterCandidateAction(statusText: status)
            return
        }
        guard let confirmation = activationConfirmation,
              let eligibility = activationEligibility else {
            formalActivationDidFail = true
            pendingActivationCandidateIDs.removeAll()
            activateNextConfirmedCandidate()
            return
        }

        let candidateID = pendingActivationCandidateIDs[0]
        let useCase = OwnerTruthInterviewCandidateMemoryActivationUseCase(
            accountLease: accountLease,
            confirmation: confirmation,
            eligibility: eligibility,
            candidateID: candidateID,
            client: activationClient,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        activeActivationUseCase = useCase
        useCase.onViewStateChange = { [weak self, weak useCase] state in
            DispatchQueue.main.async { [weak self, weak useCase] in
                guard let self, self.activeActivationUseCase === useCase else { return }
                switch state.phase {
                case .activating:
                    self.statusLabel.text = "正在写入正式记忆。"
                case .activated:
                    self.pendingActivationCandidateIDs.removeFirst()
                    self.activeActivationUseCase = nil
                    self.activateNextConfirmedCandidate()
                case .failed, .unavailable:
                    self.formalActivationDidFail = true
                    self.pendingActivationCandidateIDs.removeFirst()
                    self.activeActivationUseCase = nil
                    self.activateNextConfirmedCandidate()
                case .idle:
                    break
                }
            }
        }
        useCase.send(.activate)
    }

    private func clearFormalActivationState() {
        activeActivationUseCase?.onViewStateChange = nil
        activeActivationUseCase = nil
        pendingActivationCandidateIDs.removeAll()
        activationConfirmation = nil
        activationEligibility = nil
        formalActivationDidFail = false
    }

    private func invalidateActionConfiguration() {
        actionConfigurationGeneration &+= 1
        isCandidateActionInFlight = false
        batchActionUseCase?.onViewStateChange = nil
        singleActionUseCase?.onViewStateChange = nil
        batchActionUseCase = nil
        singleActionUseCase = nil
        clearFormalActivationState()
    }

    private func requiresCandidateConfirmationReload(
        for notice: OwnerTruthInterviewCandidateConfirmationActionNotice?
    ) -> Bool {
        switch notice {
        case .responseMismatch, .reconciliationFailed:
            return true
        default:
            return false
        }
    }

    private func requiresCandidateConfirmationReload(
        for notice: OwnerTruthInterviewCandidateConfirmationSingleActionNotice?
    ) -> Bool {
        switch notice {
        case .responseMismatch, .reconciliationFailed:
            return true
        default:
            return false
        }
    }

    private func canManuallyRefresh(
        _ state: OwnerTruthInterviewCandidateConfirmationViewState
    ) -> Bool {
        guard !isCandidateActionInFlight else { return false }
        guard state.phase != .loading else { return false }
        guard state.phase == .unavailable else { return true }
        return state.notice == .contextChanged
    }

    private var isCandidateInteractionAllowed: Bool {
        !isCandidateActionInFlight
            && renderedState.phase == .ready
            && renderedState.confirmation != nil
    }

    private func statusText(for state: OwnerTruthInterviewCandidateConfirmationViewState) -> String {
        switch state.phase {
        case .idle:
            return "正在准备确认线索。"
        case .unavailable:
            switch state.notice {
            case .contentUnavailable:
                return "本次待确认内容已失效，无法继续确认。"
            case .contextChanged:
                return "待确认内容已更新，请重新载入。"
            case .releasePolicyDisabled:
                return "待确认记忆当前未开放。"
            case .invalidVault, .accountUnavailable, .staleAccountLease, .requestFailed, nil:
                return "当前无法确认这些线索。"
            }
        case .loading:
            return "正在读取确认线索。"
        case .ready:
            return "确认后会直接写入正式记忆；不想保留的内容可以丢弃。"
        case .empty:
            return "这一组线索已经没有待确认内容。"
        case .failed:
            return "暂时无法读取确认线索，请稍后重试。"
        }
    }

    private func emptyText(for state: OwnerTruthInterviewCandidateConfirmationViewState) -> String? {
        switch state.phase {
        case .empty:
            return "当前没有需要确认的线索。"
        case .unavailable:
            switch state.notice {
            case .contentUnavailable:
                return "本次待确认内容已失效，旧线索已清除。"
            case .contextChanged:
                return "旧线索已清除，请点右上角重新载入。"
            case .releasePolicyDisabled:
                return "该功能仅会在获准的发布策略下开放。"
            case .invalidVault, .accountUnavailable, .staleAccountLease, .requestFailed, nil:
                return "当前无法继续确认这些线索。"
            }
        case .failed:
            return "请点右上角重新载入。"
        default:
            return nil
        }
    }

    private func updateBatchButton() {
        let batchCount = renderedState.confirmation?.batchCandidates.count ?? 0
        let isSubmitting = isCandidateActionInFlight
            || batchActionUseCase?.viewState.phase == .submitting
            || batchActionUseCase?.viewState.phase == .reconciling
        guard isCandidateInteractionAllowed, batchCount > 0 else {
            confirmSelectionButton.isHidden = true
            return
        }
        confirmSelectionButton.isHidden = false
        let selectedCount = selectedBatchCandidateIDs.count
        confirmSelectionButton.setTitle(
            selectedCount == 0 ? "选择要写入的记忆" : "写入所选正式记忆（\(selectedCount)）",
            for: .normal
        )
        confirmSelectionButton.isEnabled = selectedCount > 0 && !isSubmitting
        confirmSelectionButton.alpha = confirmSelectionButton.isEnabled ? 1 : 0.5
    }

    private var visibleSections: [Section] {
        guard let confirmation = renderedState.confirmation else { return [] }
        return Section.allCases.filter { section in
            switch section {
            case .batch: return !confirmation.batchCandidates.isEmpty
            case .single: return !confirmation.singleCandidates.isEmpty
            }
        }
    }

    private func candidate(
        at indexPath: IndexPath
    ) -> (item: OwnerTruthInterviewCandidateReviewItem, section: Section)? {
        let sections = visibleSections
        guard sections.indices.contains(indexPath.section),
              let confirmation = renderedState.confirmation else {
            return nil
        }
        let section = sections[indexPath.section]
        let items: [OwnerTruthInterviewCandidateReviewItem]
        switch section {
        case .batch: items = confirmation.batchCandidates
        case .single: items = confirmation.singleCandidates
        }
        guard items.indices.contains(indexPath.row) else { return nil }
        return (items[indexPath.row], section)
    }

    @objc private func refreshTapped() {
        guard canManuallyRefresh(renderedState) else { return }
        readUseCase.send(.refresh)
    }

    @objc private func confirmSelectionTapped() {
        guard isCandidateInteractionAllowed, !isCandidateActionInFlight else { return }
        let candidateIDs = selectedBatchCandidateIDs.sorted {
            $0.rawValue.uuidString < $1.rawValue.uuidString
        }
        guard !candidateIDs.isEmpty else { return }
        let alert = UIAlertController(
            title: "写入正式记忆",
            message: "所选内容将经过确认并直接写入正式记忆。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "确认写入", style: .default) { [weak self] _ in
            self?.submitBatchConfirmation(candidateIDs: candidateIDs)
        })
        present(alert, animated: true)
    }

    func submitBatchConfirmation(candidateIDs: [OwnerTruthRecordID]) {
        guard let batchActionUseCase,
              beginCandidateActionSubmission() else {
            return
        }
        batchActionUseCase.send(.confirmBatch(candidateIDs: candidateIDs))
    }

    func submitSingleConfirmation(_ intent: OwnerTruthInterviewCandidateConfirmationSingleActionIntent) {
        guard let singleActionUseCase,
              beginCandidateActionSubmission() else {
            return
        }
        singleActionUseCase.send(intent)
    }

    @discardableResult
    private func beginCandidateActionSubmission() -> Bool {
        guard isCandidateInteractionAllowed else { return false }
        isCandidateActionInFlight = true
        refreshButton.isEnabled = false
        tableView.isUserInteractionEnabled = false
        confirmSelectionButton.isEnabled = false
        return true
    }

    private func showSingleActions(
        for item: OwnerTruthInterviewCandidateReviewItem,
        sourceView: UIView
    ) {
        let alert = UIAlertController(
            title: "确认这条记忆",
            message: "你可以直接写入、更正后写入，或丢弃这条内容。",
            preferredStyle: .actionSheet
        )
        alert.addAction(UIAlertAction(title: "写入正式记忆", style: .default) { [weak self] _ in
            self?.submitSingleConfirmation(.accept(candidateID: item.id))
        })
        alert.addAction(UIAlertAction(title: "更正后写入", style: .default) { [weak self] _ in
            guard let self, self.isCandidateInteractionAllowed else { return }
            self.presentCorrectionAlert(for: item)
        })
        alert.addAction(UIAlertAction(title: "丢弃", style: .destructive) { [weak self] _ in
            self?.submitSingleConfirmation(.reject(candidateID: item.id))
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let popover = alert.popoverPresentationController {
            popover.sourceView = sourceView
            popover.sourceRect = sourceView.bounds
        }
        present(alert, animated: true)
    }

    private func presentCorrectionAlert(for item: OwnerTruthInterviewCandidateReviewItem) {
        let alert = UIAlertController(
            title: "更正线索",
            message: "更正后的内容会在确认后写入正式记忆。",
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.text = Self.proposalPreview(for: item)
            textField.clearButtonMode = .whileEditing
            textField.accessibilityIdentifier = "owner-truth-candidate-confirmation-correction-input"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "提交更正", style: .default) { [weak self, weak alert] _ in
            self?.submitSingleConfirmation(.correct(
                candidateID: item.id,
                correctedSummary: alert?.textFields?.first?.text ?? ""
            ))
        })
        present(alert, animated: true)
    }

    private func batchActionText(
        for notice: OwnerTruthInterviewCandidateConfirmationActionNotice?
    ) -> String {
        switch notice {
        case .contentUnavailable: return "本次待确认内容已失效，正在重新读取。"
        case .contextChanged: return "待确认内容已更新，正在重新读取。"
        case .releasePolicyDisabled: return "待确认记忆当前未开放。"
        case .invalidVault, .accountUnavailable, .staleAccountLease: return "账号状态已变化，请重新进入。"
        case .invalidSelection: return "所选线索已变化，请重新选择。"
        case .responseMismatch, .reconciliationFailed: return "确认结果尚未核对完成，请重新载入。"
        case .requestFailed: return "确认失败，请稍后重试。"
        case .batchConfirmed: return "已确认所选普通线索。"
        case .none: return "确认失败，请稍后重试。"
        }
    }

    private func singleActionText(
        for notice: OwnerTruthInterviewCandidateConfirmationSingleActionNotice?
    ) -> String {
        switch notice {
        case .contentUnavailable: return "本次待确认内容已失效，正在重新读取。"
        case .contextChanged: return "待确认内容已更新，正在重新读取。"
        case .releasePolicyDisabled: return "待确认记忆当前未开放。"
        case .invalidVault, .accountUnavailable, .staleAccountLease: return "账号状态已变化，请重新进入。"
        case .invalidSelection: return "该线索已变化，请重新载入。"
        case .correctionRequired: return "请填写更正后的线索。"
        case .responseMismatch, .reconciliationFailed: return "确认结果尚未核对完成，请重新载入。"
        case .requestFailed: return "确认失败，请稍后重试。"
        case .singleAccepted: return "已确认该线索。"
        case .singleCorrected: return "已保存更正后的线索。"
        case .singleRejected: return "已拒绝该线索。"
        case .none: return "确认失败，请稍后重试。"
        }
    }

    static func proposalPreview(for item: OwnerTruthInterviewCandidateReviewItem) -> String {
        for key in ["event", "statement", "expression", "emotion", "summary", "claim", "label", "title", "text"] {
            guard case .string(let rawValue)? = item.candidate.content[key] else { continue }
            let normalized = rawValue
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !normalized.isEmpty {
                return String(normalized.prefix(160))
            }
        }
        return "待确认访谈线索"
    }
}

extension OwnerTruthInterviewCandidateConfirmationViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        visibleSections.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard visibleSections.indices.contains(section) else { return nil }
        return visibleSections[section].title
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard visibleSections.indices.contains(section),
              let confirmation = renderedState.confirmation else {
            return 0
        }
        switch visibleSections[section] {
        case .batch: return confirmation.batchCandidates.count
        case .single: return confirmation.singleCandidates.count
        }
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OwnerTruthCandidateConfirmationCell.reuseIdentifier,
            for: indexPath
        ) as! OwnerTruthCandidateConfirmationCell
        if let candidate = candidate(at: indexPath) {
            cell.configure(
                candidate.item,
                isSelectedForBatch: candidate.section == .batch && selectedBatchCandidateIDs.contains(candidate.item.id)
            )
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard isCandidateInteractionAllowed,
              let candidate = candidate(at: indexPath),
              let cell = tableView.cellForRow(at: indexPath) else {
            return
        }
        tableView.deselectRow(at: indexPath, animated: true)
        switch candidate.section {
        case .batch:
            if selectedBatchCandidateIDs.contains(candidate.item.id) {
                selectedBatchCandidateIDs.remove(candidate.item.id)
            } else {
                selectedBatchCandidateIDs.insert(candidate.item.id)
            }
            updateBatchButton()
            tableView.reloadRows(at: [indexPath], with: .none)
        case .single:
            showSingleActions(for: candidate.item, sourceView: cell)
        }
    }
}

private final class OwnerTruthCandidateConfirmationCell: UITableViewCell {
    static let reuseIdentifier = "OwnerTruthCandidateConfirmationCell"

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = DJDesignTokens.Color.surface
        titleLabel.font = DJDesignTokens.Font.body(16)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 0
        detailLabel.font = DJDesignTokens.Font.label(13)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        let stack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        stack.axis = .vertical
        stack.spacing = 6
        contentView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -34),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        _ item: OwnerTruthInterviewCandidateReviewItem,
        isSelectedForBatch: Bool
    ) {
        titleLabel.text = OwnerTruthInterviewCandidateConfirmationViewController.proposalPreview(for: item)
        let pathText = item.reviewPath == .single ? "需逐条确认" : "普通线索"
        detailLabel.text = "\(pathText) · \(item.candidate.sensitivity.rawValue) · 来源 \(item.candidate.sourceReferences.count) 条"
        accessoryType = item.reviewPath == .single ? .disclosureIndicator : (isSelectedForBatch ? .checkmark : .none)
        tintColor = DJDesignTokens.Color.accentDeep
        accessibilityLabel = "\(titleLabel.text ?? "")，\(detailLabel.text ?? "")"
    }
}

// MARK: - QA candidate inbox

/// QA-only Archive page for reviewing Owner Truth candidates. The page consumes
/// a lease-fenced Intent/ViewState use case and deliberately has no direct
/// archive, KBLite or legacy-writer authority.
private func ownerTruthStructuredFieldTitle(_ path: String) -> String {
    let leaf = path.split(separator: ".").last.map(String.init) ?? path
    if let facetSegment = path.split(separator: ".").first(where: { segment in
        OwnerTruthMemoryFacetKind(rawValue: String(segment).replacingOccurrences(
            of: #"\[\d+\]$"#,
            with: "",
            options: .regularExpression
        )) != nil
    }) {
        let facetKey = String(facetSegment).replacingOccurrences(
            of: #"\[\d+\]$"#,
            with: "",
            options: .regularExpression
        )
        if let facet = OwnerTruthMemoryFacetKind(rawValue: facetKey) {
            let facetTitle = facet.title
            switch leaf {
            case "value": return "\(facetTitle)内容"
            case "evidenceMode": return "\(facetTitle)证据方式"
            case "confidence": return "\(facetTitle)可信度"
            default: break
            }
        }
    }
    if path.contains(".validTime.") || path.hasSuffix(".validTime") {
        return leaf == "precision" ? "时间精度" : "有效时间"
    }
    switch leaf {
    case "content", "statement", "summary", "event", "expression", "claim":
        return "记忆内容"
    case "evidenceRefs": return "来源依据"
    case "validTime", "time": return "有效时间"
    case "precision": return "时间精度"
    case "currentApplicability": return "当前适用性"
    case "polarity": return "倾向"
    case "evidenceMode": return "证据方式"
    case "confidence": return "可信度"
    case "memorySubjectId": return "记忆归属人物"
    case "claimSubjectId": return "陈述归属人物"
    case "people": return "人物"
    case "places": return "地点"
    case "relationships": return "关系"
    case "emotions": return "情绪"
    case "values": return "价值观"
    case "personality": return "性格"
    case "habits": return "习惯与偏好"
    case "goals": return "目标与愿望"
    case "identity": return "身份与角色"
    case "reflections": return "反思与理解"
    default: return "补充内容"
    }
}

private func ownerTruthStructuredFieldDiffTexts(
    _ field: OwnerTruthCandidateChangeSetFieldDiff
) -> [String] {
    // Validate with the original full diff. The projection cannot relax reviewability.
    guard field.structuredPresentation.isComplete else {
        return ["部分变更暂时无法完整展示，请刷新后再确认。"]
    }
    func compare(_ path: String, _ before: OwnerTruthJSONValue?, _ after: OwnerTruthJSONValue?) -> [String] {
        let segments = path.split(separator: ".").map { String($0).replacingOccurrences(of: #"\[\d+\]$"#, with: "", options: .regularExpression) }
        let hidden = ["confidence", "evidenceMode", "memorySubjectId", "claimSubjectId", "evidenceRefs", "sourceRefs", "sourceTurnIndices"]
        guard !segments.contains(where: hidden.contains), before != after else { return [] }
        if segments.last == "polarity" {
            func wording(_ value: OwnerTruthJSONValue?) -> String? {
                guard case .string(let text) = value else { return nil }
                return ["unknown": "未明确是否肯定这件事", "positive": "明确表示这件事成立",
                        "negative": "明确表示这件事不成立", "neutral": "对这件事持中立表述"][text]
            }
            if let old = wording(before), let new = wording(after) {
                return ["表述变化：原记录\(old)；本次\(new)。"]
            }
        }
        let oldObject: [String: OwnerTruthJSONValue]? = { if case .object(let value) = before { return value }; return nil }()
        let newObject: [String: OwnerTruthJSONValue]? = { if case .object(let value) = after { return value }; return nil }()
        if (oldObject != nil || before == nil) && (newObject != nil || after == nil), oldObject != nil || newObject != nil {
            return Set((oldObject ?? [:]).keys).union((newObject ?? [:]).keys).sorted().flatMap {
                compare(path + "." + $0, oldObject?[$0], newObject?[$0])
            }
        }
        let oldArray: [OwnerTruthJSONValue]? = { if case .array(let value) = before { return value }; return nil }()
        let newArray: [OwnerTruthJSONValue]? = { if case .array(let value) = after { return value }; return nil }()
        if (oldArray != nil || before == nil) && (newArray != nil || after == nil), oldArray != nil || newArray != nil {
            return (0..<max(oldArray?.count ?? 0, newArray?.count ?? 0)).flatMap { index in
                compare("\(path)[\(index)]", index < (oldArray?.count ?? 0) ? oldArray?[index] : nil,
                        index < (newArray?.count ?? 0) ? newArray?[index] : nil)
            }
        }
        return OwnerTruthStructuredDiffPresentation.build(path: path, before: before, after: after).changes.map {
            "字段变化：\(ownerTruthStructuredFieldTitle($0.path))｜确认前：\($0.beforeText)｜确认后：\($0.afterText)"
        }
    }
    return compare(field.path, field.before, field.after)
}

private final class OwnerTruthReviewPreviewViewController: UIViewController {
    private let titleText: String
    private let statusText: String
    private let previewText: String
    private let isReviewable: Bool
    private let returnTitle: String
    private let confirmTitle: String
    private let accessibilityPrefix: String
    private let onConfirm: () -> Void
    private let textView = UITextView()

    init(
        title: String,
        statusText: String,
        previewText: String,
        isReviewable: Bool,
        returnTitle: String,
        confirmTitle: String,
        accessibilityPrefix: String,
        onConfirm: @escaping () -> Void
    ) {
        self.titleText = title
        self.statusText = statusText
        self.previewText = previewText
        self.isReviewable = isReviewable
        self.returnTitle = returnTitle
        self.confirmTitle = confirmTitle
        self.accessibilityPrefix = accessibilityPrefix
        self.onConfirm = onConfirm
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DJDesignTokens.Color.background
        view.accessibilityIdentifier = "\(accessibilityPrefix)-preview"

        let titleLabel = UILabel()
        titleLabel.text = titleText
        titleLabel.font = UIFont.preferredFont(forTextStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityIdentifier = "\(accessibilityPrefix)-preview-title"

        let statusLabel = UILabel()
        statusLabel.text = isReviewable
            ? statusText
            : "变更预览不完整，请返回并重新载入后再确认。"
        statusLabel.font = UIFont.preferredFont(forTextStyle: .subheadline)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = isReviewable
            ? DJDesignTokens.Color.textSecondary
            : UIColor.systemRed
        statusLabel.numberOfLines = 0

        textView.text = previewText
        textView.font = UIFont.preferredFont(forTextStyle: .body)
        textView.adjustsFontForContentSizeCategory = true
        textView.textColor = DJDesignTokens.Color.textPrimary
        textView.backgroundColor = DJDesignTokens.Color.surfaceContainer
        textView.layer.cornerRadius = 8
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 14, bottom: 16, right: 14)
        textView.isEditable = false
        textView.isSelectable = true
        textView.isScrollEnabled = true
        textView.alwaysBounceVertical = true
        textView.accessibilityIdentifier = "\(accessibilityPrefix)-preview-content"
        textView.accessibilityLabel = previewText

        var returnConfiguration = UIButton.Configuration.gray()
        returnConfiguration.title = returnTitle
        returnConfiguration.cornerStyle = .medium
        let returnButton = UIButton(configuration: returnConfiguration)
        returnButton.titleLabel?.adjustsFontForContentSizeCategory = true
        returnButton.accessibilityIdentifier = "\(accessibilityPrefix)-preview-return"
        returnButton.addAction(UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        }, for: .touchUpInside)

        let buttonStack: UIStackView
        if isReviewable {
            var confirmConfiguration = UIButton.Configuration.filled()
            confirmConfiguration.title = confirmTitle
            confirmConfiguration.cornerStyle = .medium
            confirmConfiguration.baseBackgroundColor = DJDesignTokens.Color.accentDeep
            let confirmButton = UIButton(configuration: confirmConfiguration)
            confirmButton.titleLabel?.adjustsFontForContentSizeCategory = true
            confirmButton.accessibilityIdentifier = "\(accessibilityPrefix)-preview-confirm"
            confirmButton.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                dismiss(animated: true, completion: onConfirm)
            }, for: .touchUpInside)
            buttonStack = UIStackView(arrangedSubviews: [returnButton, confirmButton])
        } else {
            buttonStack = UIStackView(arrangedSubviews: [returnButton])
        }
        buttonStack.axis = .vertical
        buttonStack.spacing = 10

        let headerStack = UIStackView(arrangedSubviews: [titleLabel, statusLabel])
        headerStack.axis = .vertical
        headerStack.spacing = 8

        [headerStack, textView, buttonStack].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }

        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: guide.topAnchor, constant: 20),
            headerStack.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 20),
            headerStack.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -20),

            textView.topAnchor.constraint(equalTo: headerStack.bottomAnchor, constant: 16),
            textView.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 20),
            textView.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -20),
            textView.bottomAnchor.constraint(equalTo: buttonStack.topAnchor, constant: -16),

            buttonStack.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 20),
            buttonStack.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -20),
            buttonStack.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -16),

            returnButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
        ])
    }

    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    func scrollToTextForUIQA(_ text: String) {
        view.layoutIfNeeded()
        let range = (textView.text as NSString).range(of: text)
        guard range.location != NSNotFound else { return }
        textView.scrollRangeToVisible(range)
        textView.layoutIfNeeded()
    }
    #endif
}

final class OwnerTruthCandidateInboxViewController: UIViewController {
    static func relatedGroupPreviewButtonTitle(_ count: Int) -> String {
        "预览关联 \(count) 条"
    }

    private var themes: [OwnerTruthLiveTheme] = []
    private var themeCursor: String?
    private var themeRequestID: UUID?
    private let themesEnabled: Bool
    private let liveScope: OwnerTruthLiveReviewScope?
    private enum ThemeRead { case waiting, loading, loaded, failed }
    private var themeRead: ThemeRead = .waiting
    private var failedThemeCursor: String?
    private var accountLease: AccountLease
    private let candidateClient: OwnerTruthCandidateReviewClient
    private let accountLeaseRuntime: AccountLeaseRuntimePort
    private let qaGateEnabled: () -> Bool
    private let useCase: OwnerTruthCandidateReviewUseCase
    private let pendingResultStore: OwnerTruthCandidateReviewPendingResultStoring
    private let sourceIDFilter: OwnerTruthRecordID?
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let headerStack = UIStackView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statusLabel = UILabel()
    private let verifyPendingGroupResultButton = UIButton(type: .system)
    private let formalMemoryNoticeLabel = PaddingLabel(horizontalInset: 12, verticalInset: 9)
    private let emptyStateLabel = UILabel()
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )
    private lazy var batchSelectionButton = UIBarButtonItem(
        title: "批量确认",
        style: .plain,
        target: self,
        action: #selector(batchSelectionTapped)
    )
    private lazy var relatedGroupSelectionButton = UIBarButtonItem(
        title: "关联确认",
        style: .plain,
        target: self,
        action: #selector(relatedGroupSelectionTapped)
    )
    private lazy var historyButton = UIBarButtonItem(
        title: "审核记录",
        style: .plain,
        target: self,
        action: #selector(historyTapped)
    )
    private lazy var batchConfirmButton = UIBarButtonItem(
        title: "确认 0 条",
        style: .done,
        target: self,
        action: #selector(batchConfirmTapped)
    )
    private lazy var relatedGroupPreviewButton = UIBarButtonItem(
        title: "预览关联 0 条",
        style: .done,
        target: self,
        action: #selector(relatedGroupPreviewTapped)
    )
    private lazy var cancelBatchSelectionButton = UIBarButtonItem(
        title: "取消",
        style: .plain,
        target: self,
        action: #selector(cancelBatchSelectionTapped)
    )

    private var renderedState: OwnerTruthCandidateInboxViewState = .idle
    private var isSelectingBatch = false
    private var selectedBatchCandidateIDs = Set<OwnerTruthRecordID>()
    private var isSelectingRelatedGroup = false
    private var selectedRelatedGroupCandidateIDs = Set<OwnerTruthRecordID>()
    private var relatedGroupNotice: String?
    private var isRelatedGroupRequestInFlight = false
    private var relatedGroupRequestID: UUID?
    private var reviewContextGeneration: UInt = 0
    private var hasAppearedOnce = false
    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    private var relatedGroupFailureActionForUIQA: (() -> Void)?
    #endif
    private var cachedRelatedGroupReviewUseCase: OwnerTruthCandidateRelatedGroupReviewUseCase?
    private var relatedGroupReviewUseCase: OwnerTruthCandidateRelatedGroupReviewUseCase {
        if let cachedRelatedGroupReviewUseCase {
            return cachedRelatedGroupReviewUseCase
        }
        let useCase = OwnerTruthCandidateRelatedGroupReviewUseCase(
            accountLease: accountLease,
            client: candidateClient,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled,
            pendingResultStore: pendingResultStore
        )
        useCase.onReviewContextInvalidated = { [weak self, weak useCase] successor in
            DispatchQueue.main.async {
                guard let self, self.cachedRelatedGroupReviewUseCase === useCase else { return }
                self.clearLiveThemes()
                self.reviewContextGeneration &+= 1
                self.accountLease = successor
                self.relatedGroupRequestID = nil
                self.isRelatedGroupRequestInFlight = false
                self.selectedRelatedGroupCandidateIDs.removeAll()
                self.relatedGroupNotice = "账号凭据已更新，请重新查看候选后再确认。"
                self.presentedViewController?.dismiss(animated: false)
                self.updateBatchNavigation(isSubmitting: false)
            }
        }
        cachedRelatedGroupReviewUseCase = useCase
        return useCase
    }
    var onViewStateRendered: ((OwnerTruthCandidateInboxViewState) -> Void)?

    init(
        accountLease: AccountLease,
        client: OwnerTruthCandidateReviewClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        qaGateEnabled: @escaping () -> Bool = {
            OwnerTruthCandidateReviewQAGate.isEnabled
                || FeatureGateService.shared
                    .isServerPolicyManagedRouteAllowed(.ownerTruthCandidateReview)
        },
        sourceIDFilter: OwnerTruthRecordID? = nil,
        inboxReadContextFactory: @escaping OwnerTruthCandidateReviewUseCase.InboxReadContextFactory = {
            OwnerTruthCandidateInboxReadContext()
        },
        pendingResultStore: OwnerTruthCandidateReviewPendingResultStoring? = nil,
        themesEnabled: Bool = Bundle.main.object(forInfoDictionaryKey: "LiveRecoveryEnabled") as? Bool ?? false,
        liveScope: OwnerTruthLiveReviewScope? = nil
    ) {
        self.themesEnabled = themesEnabled || liveScope != nil
        self.liveScope = liveScope
        self.accountLease = accountLease
        self.candidateClient = client
        self.accountLeaseRuntime = accountLeaseRuntime
        self.qaGateEnabled = qaGateEnabled
        self.sourceIDFilter = sourceIDFilter
        let effectivePendingResultStore = pendingResultStore
            ?? (client is DreamJourneyBackendClient
                ? OwnerTruthCandidateReviewPendingResultStore()
                : OwnerTruthCandidateReviewTransientPendingResultStore())
        self.pendingResultStore = effectivePendingResultStore
        self.useCase = OwnerTruthCandidateReviewUseCase(
            accountLease: accountLease,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled,
            sourceIDFilter: sourceIDFilter,
            inboxReadContextFactory: inboxReadContextFactory,
            pendingResultStore: effectivePendingResultStore
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = liveScope != nil ? "本场待确认记忆" : (sourceIDFilter == nil ? "待确认记忆" : "本次待确认记忆")
        view.backgroundColor = DJDesignTokens.Color.background
        refreshButton.accessibilityIdentifier = "owner-truth-candidate-inbox-refresh"
        batchSelectionButton.accessibilityIdentifier = "owner-truth-candidate-inbox-batch-select"
        relatedGroupSelectionButton.accessibilityIdentifier = "owner-truth-candidate-inbox-related-group-select"
        historyButton.accessibilityIdentifier = "owner-truth-candidate-review-history-open"
        batchConfirmButton.accessibilityIdentifier = "owner-truth-candidate-inbox-batch-confirm"
        relatedGroupPreviewButton.accessibilityIdentifier = "owner-truth-candidate-inbox-related-group-preview"
        cancelBatchSelectionButton.accessibilityIdentifier = "owner-truth-candidate-inbox-batch-cancel"
        verifyPendingGroupResultButton.accessibilityIdentifier =
            "owner-truth-candidate-inbox-verify-group-result"
        configureHeader()
        configureTableView()
        configureUseCase()
        render(useCase.viewState)
        if liveScope == nil { useCase.send(.refresh) }
        else { useCase.resumePendingReviewResultIfNeeded() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let context = synchronizeLiveReviewContext()
        if context.allowed { refreshThemes() }
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
        if hasAppearedOnce {
            if !context.refreshed { useCase.resumePendingReviewResultIfNeeded() }
        } else {
            hasAppearedOnce = true
        }
    }

    private func configureHeader() {
        headerStack.axis = .vertical
        headerStack.alignment = .fill
        headerStack.spacing = 6
        headerStack.isLayoutMarginsRelativeArrangement = true
        headerStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 18,
            leading: DJDesignTokens.Spacing.page,
            bottom: 14,
            trailing: DJDesignTokens.Spacing.page
        )

        titleLabel.text = liveScope == nil ? "待确认记忆" : "本场待确认记忆"
        titleLabel.font = DJDesignTokens.Font.title(24)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary

        subtitleLabel.text = sourceIDFilter == nil
            ? "确认后才会形成正式记忆，你可确认、更正或拒绝。"
            : "本次素材整理出的内容会先留在这里，确认后才会形成正式记忆。"
        subtitleLabel.font = DJDesignTokens.Font.body(14)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        statusLabel.font = DJDesignTokens.Font.label(12)
        statusLabel.textColor = DJDesignTokens.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-candidate-inbox-status"

        var verifyConfiguration = UIButton.Configuration.plain()
        verifyConfiguration.title = "核实结果"
        verifyConfiguration.image = UIImage(systemName: "arrow.clockwise")
        verifyConfiguration.imagePadding = 6
        verifyConfiguration.contentInsets = NSDirectionalEdgeInsets(
            top: 6,
            leading: 0,
            bottom: 6,
            trailing: 0
        )
        verifyPendingGroupResultButton.configuration = verifyConfiguration
        verifyPendingGroupResultButton.contentHorizontalAlignment = .leading
        verifyPendingGroupResultButton.isHidden = true
        verifyPendingGroupResultButton.addTarget(
            self,
            action: #selector(verifyPendingGroupResultTapped),
            for: .touchUpInside
        )

        formalMemoryNoticeLabel.font = DJDesignTokens.Font.label(13)
        formalMemoryNoticeLabel.textColor = DJDesignTokens.Color.accentDeep
        formalMemoryNoticeLabel.backgroundColor = DJDesignTokens.Color.accent.withAlphaComponent(0.12)
        formalMemoryNoticeLabel.layer.cornerRadius = DJDesignTokens.Radius.medium
        formalMemoryNoticeLabel.layer.masksToBounds = true
        formalMemoryNoticeLabel.numberOfLines = 0
        formalMemoryNoticeLabel.isHidden = true
        formalMemoryNoticeLabel.accessibilityIdentifier = "owner-truth-candidate-formal-memory-status"

        headerStack.addArrangedSubview(titleLabel)
        headerStack.addArrangedSubview(subtitleLabel)
        headerStack.addArrangedSubview(statusLabel)
        headerStack.addArrangedSubview(verifyPendingGroupResultButton)
        headerStack.addArrangedSubview(formalMemoryNoticeLabel)
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.alwaysBounceVertical = true
        tableView.showsVerticalScrollIndicator = false
        tableView.allowsMultipleSelectionDuringEditing = true
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(
            OwnerTruthCandidateInboxCell.self,
            forCellReuseIdentifier: OwnerTruthCandidateInboxCell.reuseIdentifier
        )
        tableView.accessibilityIdentifier = "owner-truth-candidate-inbox-list"

        emptyStateLabel.font = DJDesignTokens.Font.body(15)
        emptyStateLabel.textColor = DJDesignTokens.Color.textTertiary
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0
        emptyStateLabel.isHidden = true
        emptyStateLabel.accessibilityIdentifier = "owner-truth-candidate-inbox-empty"
        tableView.backgroundView = emptyStateLabel

        view.addSubview(headerStack)
        view.addSubview(tableView)
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: headerStack.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onReviewContextInvalidated = { [weak self] successor in
            guard let self else { return }
            let apply = { [weak self] in
                guard let self else { return }
                self.reviewContextGeneration &+= 1
                self.accountLease = successor
                self.clearLiveThemes()
                self.cachedRelatedGroupReviewUseCase?.invalidate()
                self.cachedRelatedGroupReviewUseCase = nil
                self.relatedGroupRequestID = nil
                self.isRelatedGroupRequestInFlight = false
                self.isSelectingBatch = false
                self.isSelectingRelatedGroup = false
                self.selectedBatchCandidateIDs.removeAll()
                self.selectedRelatedGroupCandidateIDs.removeAll()
                self.relatedGroupNotice = "账号凭据已更新，请重新查看候选后再确认。"
                self.presentedViewController?.dismiss(animated: false)
                if self.navigationController?.topViewController !== self {
                    self.navigationController?.popToViewController(self, animated: false)
                }
            }
            Thread.isMainThread ? apply() : DispatchQueue.main.async(execute: apply)
        }
        useCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            let generation = self.reviewContextGeneration
            if Thread.isMainThread {
                guard generation == self.reviewContextGeneration else { return }
                self.render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    guard let self, generation == self.reviewContextGeneration else { return }
                    self.render(state)
                }
            }
        }
        useCase.onGroupPendingRecoveryStateChange = { [weak self] recovery in
            let apply = { [weak self] in
                guard let self else { return }
                if OwnerTruthLiveConfirmationGate.isEnabled, recovery == .refreshing {
                    self.themes.removeAll(where: self.matchesVerifiedGroup)
                    self.relatedGroupNotice = nil
                }
                self.render(self.useCase.viewState)
            }
            Thread.isMainThread ? apply() : DispatchQueue.main.async(execute: apply)
        }
    }

    private func render(_ state: OwnerTruthCandidateInboxViewState) {
        renderedState = state
        let isSubmitting: Bool
        switch state.phase {
        case .submitting, .submittingBatch:
            isSubmitting = true
        default:
            isSubmitting = false
        }
        let groupRecoveryState = useCase.groupPendingRecoveryState
        let protectsReviewWrites = groupRecoveryState.protectsReviewWrites && groupRecoveryState != .unresolved
        tableView.isUserInteractionEnabled = !isSubmitting && !protectsReviewWrites
        pruneBatchSelection()
        pruneRelatedGroupSelection()
        if isSelectingBatch,
           state.latestBatchSummary?.pendingCandidateIDs.isEmpty == true,
           state.latestBatchSummary?.acceptedCount ?? 0 > 0 {
            endBatchSelection()
        }
        updateBatchNavigation(isSubmitting: isSubmitting || protectsReviewWrites)
        statusLabel.text = groupPendingRecoveryStatusText(groupRecoveryState)
            ?? combinedInboxStatus(state)
        statusLabel.accessibilityLabel = statusLabel.text
        verifyPendingGroupResultButton.isHidden = groupRecoveryState == .none
        verifyPendingGroupResultButton.isEnabled = groupRecoveryState == .unresolved
            || groupRecoveryState == .blocked
        let formalMemoryNotice = formalMemoryNoticeText(for: state)
        formalMemoryNoticeLabel.text = formalMemoryNotice
        formalMemoryNoticeLabel.accessibilityLabel = formalMemoryNotice
        formalMemoryNoticeLabel.isHidden = formalMemoryNotice == nil
        let fullyRead = !themesEnabled || (themeRead == .loaded && themeCursor == nil)
        if liveScope != nil {
            emptyStateLabel.text = fullyRead && groupRecoveryState == .none ? "本场没有待确认记忆。" : nil
        } else {
            let showPlaceholder = fullyRead && !useCase.hasNextPage && !useCase.hasPreviousPage
                && (!themesEnabled || state.phase == .empty || groupRecoveryState != .none)
            emptyStateLabel.text = showPlaceholder ? emptyText(for: state) : nil
        }
        emptyStateLabel.isHidden = !themes.isEmpty || emptyStateLabel.text == nil
        if liveScope == nil && (useCase.hasPreviousPage || useCase.hasNextPage) {
            let footer = UIStackView(frame: CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 48))
            footer.distribution = .fillEqually
            for forward in [false, true] {
                let button = UIButton(type: .system)
                button.setTitle(forward ? "下一页" : "上一页", for: .normal)
                button.isEnabled = (forward ? useCase.hasNextPage : useCase.hasPreviousPage)
                    && !isSelectingBatch && !isSelectingRelatedGroup && state.phase != .loading
                button.addAction(UIAction { [weak self] _ in
                    self?.useCase.changePage(forward: forward)
                }, for: .touchUpInside)
                footer.addArrangedSubview(button)
            }
            tableView.tableFooterView = footer
        } else {
            tableView.tableFooterView = nil
        }
        tableView.reloadData()
        restoreBatchSelection()
        PrivacySafeDiagnostics.log(
            subsystem: "CandidateInbox",
            event: "uiCommitted",
            states: ["phase": String(describing: state.phase)],
            counts: [
                "attempt": state.readContext?.attempt ?? 0,
                "candidateCount": state.items.count,
                "eventEpochMilliseconds": Int(Date().timeIntervalSince1970 * 1_000),
            ],
            correlations: ["trace": state.readContext?.traceID]
        )
        onViewStateRendered?(state)
    }

    private func groupPendingRecoveryStatusText(
        _ state: OwnerTruthCandidateGroupPendingRecoveryState
    ) -> String? {
        switch state {
        case .none:
            return nil
        case .checking:
            return "正在核实关联审核结果"
        case .refreshing:
            return "审核结果已核实，正在刷新候选记忆"
        case .unresolved:
            return "暂未核实到结果，未重新提交"
        case .blocked:
            return "关联审核记录暂无法安全核实"
        }
    }

    private func combinedInboxStatus(_ state: OwnerTruthCandidateInboxViewState) -> String {
        guard themesEnabled else { return statusText(for: state) }
        let ordinary = liveScope == nil && state.phase != .empty ? statusText(for: state) : nil
        let theme: String?
        switch themeRead {
        case .waiting, .loading: theme = "正在读取对话主题"
        case .failed: theme = "对话主题暂未读取成功，请刷新重试"
        case .loaded:
            if !themes.isEmpty { theme = "已加载 \(themes.count) 条对话主题" }
            else if themeCursor != nil { theme = "还有对话主题未读取" }
            else if liveScope == nil, state.phase == .empty { return statusText(for: state) }
            else { theme = nil }
        }
        return [ordinary, theme].compactMap { $0 }.joined(separator: "\n")
    }

    private func statusText(for state: OwnerTruthCandidateInboxViewState) -> String {
        switch state.phase {
        case .idle:
            return "准备审核入口"
        case .unavailable:
            return noticeText(state.notice) ?? "审核入口暂不可用"
        case .loading:
            return "正在读取待确认候选记忆"
        case .ready:
            return sourceIDFilter == nil
                ? "已加载 \(state.items.count) 条候选记忆"
                : "已加载 \(state.items.count) 条本次素材的候选记忆"
        case .empty:
            return noticeText(state.notice) ?? "没有待确认候选记忆"
        case .submitting:
            return "正在提交审核结果"
        case .submittingBatch(let completedCount, let totalCount):
            return "正在逐条确认候选记忆（\(completedCount + 1)/\(totalCount)）"
        case .failed:
            return noticeText(state.notice) ?? "读取失败，可重新载入"
        }
    }

    private func formalMemoryNoticeText(
        for state: OwnerTruthCandidateInboxViewState
    ) -> String? {
        if OwnerTruthLiveConfirmationGate.isEnabled {
            guard useCase.groupPendingRecoveryState == .none else { return nil }
            if state.phase == .ready || state.phase == .empty,
               accountLeaseRuntime.validate(accountLease, at: .commit).allowed {
                switch useCase.verifiedGroup?.decision {
                case .saved: return "已核实上次选择，已保存到正式记忆。"
                case .declined: return "已核实上次选择，未保存。"
                case .mixed: return "上次审核已完成，详情可查看审核记录。"
                case nil: break
                }
            }
        }
        if let relatedGroupNotice {
            return relatedGroupNotice
        }
        guard state.latestReceipt?.createdMemoryVersion == true else { return nil }
        switch state.latestReceipt?.decision {
        case .accepted:
            return "已纳入正式记忆，可在后续回顾与回响中使用。"
        case .corrected:
            return "已按更正内容纳入正式记忆，可在后续回顾与回响中使用。"
        case .rejected, .invalidated, .pending, .none:
            return nil
        }
    }

    private func emptyText(for state: OwnerTruthCandidateInboxViewState) -> String? {
        guard state.items.isEmpty else { return nil }
        if OwnerTruthLiveConfirmationGate.isEnabled {
            switch useCase.groupPendingRecoveryState {
            case .checking, .refreshing: return nil
            case .unresolved:
                return "请稍后点「核实结果」。只会查询上次的结果，不会再次提交。"
            case .blocked:
                return "请检查当前账号，稍后点「核实结果」。"
            case .none: break
            }
        }
        switch state.phase {
        case .empty:
            return sourceIDFilter == nil
                ? "当前没有需要你确认的候选记忆。"
                : "当前素材暂未生成可确认内容，可稍后刷新。"
        case .unavailable:
            return "当前账号暂未开通候选记忆审核。"
        case .failed:
            return "暂时无法读取候选记忆，请点右上角重新载入。"
        default:
            return nil
        }
    }

    private func noticeText(_ notice: OwnerTruthCandidateInboxNotice?) -> String? {
        guard let notice else { return nil }
        switch notice {
        case .qaOnlyDisabled:
            return "当前账号暂未开通候选记忆审核"
        case .accountUnavailable, .staleAccountLease:
            return "账号已变化，请重新进入审核入口"
        case .invalidVault:
            return "当前档案空间不可用于候选审核"
        case .candidateUnavailable:
            return "该候选记忆已不可用，请重新载入"
        case .batchSelectionRequired:
            return "请先选择可批量确认的候选记忆"
        case .batchSelectionInvalid:
            return "仅标准候选记忆可批量确认，请逐条审核其余内容"
        case .correctionRequired:
            return "请填写更正后的记忆描述"
        case .changeSetPreviewUnavailable:
            return "正式记忆变更预览尚未就绪，请重新载入后确认"
        case .candidateSourceInactive:
            return "候选来源已失效，请重新载入后继续审核"
        case .candidateVersionChanged:
            return "候选记忆已更新，请重新载入后继续审核"
        case .reviewResultMismatch:
            return "审核回执不匹配，未更新候选状态"
        case .requestFailed:
            return "读取或提交失败，可重新载入后重试"
        case .authenticationUnavailable:
            return "登录状态暂不可用，请稍后重试或重新登录"
        case .permissionUnavailable:
            return "当前暂不能访问待确认记忆"
        case .recoveryRestricted:
            return "服务正在恢复，暂时无法读取待确认记忆"
        case .networkUnavailable:
            return "网络连接失败，请重试"
        case .serverFailure:
            return "服务暂时无法读取待确认记忆，请稍后重试"
        case .contractMismatch:
            return "记忆数据格式暂无法识别，请稍后重试"
        case .cancelledOrSuperseded:
            return "已由新的读取请求接管"
        case .reviewLocalPersistenceUnavailable:
            return "本条未提交：暂时无法安全保存审核命令，请稍后重试"
        case .reviewOutcomeUnknown:
            return "暂时无法确认本条提交结果；系统只会核实原命令，不会重复提交"
        case .reviewResultInconsistent:
            return "审核结果与本次预览不一致，已停止写入并保留待核实状态"
        case .noPersonalFact:
            return "已处理，未新增记忆"
        case .candidateAccepted:
            return "已确认并生成记忆版本"
        case .candidateCorrected:
            return "已按更正内容生成记忆版本"
        case .candidateRejected:
            return "已拒绝该候选记忆"
        case .batchAccepted(let count):
            return "已逐条确认 \(count) 条候选记忆"
        case .batchInterrupted(let acceptedCount):
            return acceptedCount > 0
                ? "已确认 \(acceptedCount) 条，其余候选可重新载入后重试"
                : "批量确认未完成，请重新载入后重试"
        }
    }

    // A list fetched before the decision may arrive on either side of the receipt lookup.
    private func matchesVerifiedGroup(_ theme: OwnerTruthLiveTheme) -> Bool {
        useCase.isResolvedLiveTheme(theme)
    }

    private func clearLiveThemes() {
        themeRequestID = nil
        failedThemeCursor = nil
        themeRead = .failed
        themes = []
        themeCursor = nil
        render(useCase.viewState)
    }

    private func synchronizeLiveReviewContext() -> (allowed: Bool, refreshed: Bool) {
        let context = useCase.synchronizeLiveReviewContextIfNeeded()
        if !context.allowed { clearLiveThemes() }
        return context
    }

    private func refreshThemes(after: String? = nil) {
        guard themesEnabled else { return }
        guard let client = candidateClient as? OwnerTruthLiveThemeClient,
              qaGateEnabled(), accountLeaseRuntime.validate(accountLease, at: .request).allowed else {
            clearLiveThemes(); return
        }
        let request = UUID(), lease = accountLease; themeRequestID = request
        themeRead = .loading
        render(useCase.viewState)
        client.fetchOwnerTruthLiveThemes(lease: lease, after: after, scope: liveScope) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.themeRequestID == request else { return }
                let validation = self.accountLeaseRuntime.validate(lease, at: .commit)
                guard self.qaGateEnabled(), self.accountLease == lease, validation.allowed, !validation.sessionRotated else {
                    self.clearLiveThemes(); return
                }
                self.themeRequestID = nil
                switch result {
                case .success(let page):
                    let visible = page.themes.filter { theme in
                        guard !self.matchesVerifiedGroup(theme) else { return false }
                        return self.sourceIDFilter == nil || theme.sourceID == self.sourceIDFilter
                            || theme.members.contains(where: { $0.sourceID == self.sourceIDFilter })
                    }
                    if after == nil { self.themes = [] }
                    for theme in visible {
                        if let index = self.themes.firstIndex(where: { $0.binding.topicId == theme.binding.topicId }) {
                            if theme.binding.version > self.themes[index].binding.version { self.themes[index] = theme }
                        } else { self.themes.append(theme) }
                    }
                    self.themeRead = .loaded
                    self.failedThemeCursor = nil
                    self.themeCursor = page.nextCursor
                    if self.themes.isEmpty, let next = page.nextCursor, next > (after ?? "") {
                        self.refreshThemes(after: next); return
                    }
                case .failure(let error):
                    switch error as? DreamJourneyBackendClient.ClientError {
                    case .accountScopeChanged, .featurePolicyDenied:
                        self.clearLiveThemes(); return
                    case .backendError(let status, _) where [401, 403, 404, 409].contains(status):
                        self.clearLiveThemes(); return
                    default: break
                    }
                    self.themeRead = .failed
                    self.failedThemeCursor = after
                }
                self.render(self.useCase.viewState)
            }
        }
    }

    @objc private func refreshTapped() {
        let context = synchronizeLiveReviewContext()
        guard context.allowed else { return }
        let ordinaryFailed = liveScope == nil && (renderedState.phase == .failed || renderedState.phase == .unavailable)
        let themeFailed = themeRead == .failed
        if themeFailed || (!ordinaryFailed && themeRead != .loading) { refreshThemes(after: failedThemeCursor) }
        if liveScope == nil && !context.refreshed && (ordinaryFailed || !themeFailed) { useCase.send(.refresh) }
    }

    @objc private func showAllCandidates() {
        guard synchronizeLiveReviewContext().allowed, qaGateEnabled() else { return }
        navigationController?.pushViewController(OwnerTruthCandidateInboxViewController(
            accountLease: accountLease, client: candidateClient, accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled, pendingResultStore: pendingResultStore, themesEnabled: true), animated: true)
    }

    @objc private func verifyPendingGroupResultTapped() {
        useCase.resumePendingReviewResultIfNeeded()
    }

    @objc private func historyTapped() {
        guard sourceIDFilter == nil else { return }
        let controller = OwnerTruthCandidateReviewHistoryViewController(
            accountLease: accountLease,
            client: candidateClient,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        controller.onViewStateRendered = { [weak self, weak controller] state in
            guard let controller else { return }
            self?.onHistoryViewStateRenderedForUIQA?(state, controller)
        }
        controller.onMemoryVersionHistoryViewStateRenderedForUIQA = { [weak self] state in
            self?.onMemoryVersionHistoryViewStateRenderedForUIQA?(state)
        }
        #endif
        navigationController?.pushViewController(controller, animated: true)
    }

    @objc private func batchSelectionTapped() {
        guard renderedState.items.contains(where: \.supportsBatchAcceptance) else { return }
        isSelectingBatch = true
        isSelectingRelatedGroup = false
        selectedBatchCandidateIDs.removeAll()
        selectedRelatedGroupCandidateIDs.removeAll()
        relatedGroupNotice = nil
        tableView.setEditing(true, animated: true)
        updateBatchNavigation(isSubmitting: false)
    }

    @objc private func relatedGroupSelectionTapped() {
        guard renderedState.items.filter(\.supportsRelatedGroupReview).count >= 2 else { return }
        isSelectingBatch = false
        isSelectingRelatedGroup = true
        selectedBatchCandidateIDs.removeAll()
        selectedRelatedGroupCandidateIDs.removeAll()
        relatedGroupNotice = nil
        tableView.setEditing(true, animated: true)
        updateBatchNavigation(isSubmitting: false)
    }

    @objc private func batchConfirmTapped() {
        let selectedCandidateIDs = orderedSelectedBatchCandidateIDs
        guard !selectedCandidateIDs.isEmpty else {
            showBatchSelectionRequiredAlert()
            return
        }
        let alert = UIAlertController(
            title: "确认 \(selectedCandidateIDs.count) 条候选记忆",
            message: "将保存所选记忆。未完成的内容仍保留在待确认列表中。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "逐条确认", style: .default) { [weak self] _ in
            self?.useCase.send(.acceptBatch(candidateIDs: selectedCandidateIDs))
        })
        present(alert, animated: true)
    }

    @objc private func relatedGroupPreviewTapped() {
        let selectedItems = orderedSelectedRelatedGroupItems
        guard selectedItems.count >= 2 else {
            showRelatedGroupSelectionRequiredAlert()
            return
        }
        presentRelatedGroupActionPicker(
            items: selectedItems,
            nextIndex: 0,
            instructions: []
        )
    }

    /// Collect an explicit owner decision for every member before the server
    /// calculates the group proposal. This keeps mixed accept/correct/reject
    /// operations inside the same preview and the same atomic confirmation.
    private func presentRelatedGroupActionPicker(
        items: [OwnerTruthCandidateInboxItemViewState],
        nextIndex: Int,
        instructions: [OwnerTruthCandidateRelatedGroupReviewInstruction]
    ) {
        guard items.indices.contains(nextIndex) else {
            previewRelatedGroup(instructions: instructions)
            return
        }
        let item = items[nextIndex]
        let alert = UIAlertController(
            title: "设置第 \(nextIndex + 1) 条关联候选",
            message: "\(item.primaryValue)\n\n请选择本条在整组提交中的操作。全部操作会先显示正式记忆差异；任一环节不能提交时，整组都不会写入。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "确认", style: .default) { [weak self] _ in
            self?.continueRelatedGroupActionPicker(
                item: item,
                action: .accept,
                items: items,
                nextIndex: nextIndex,
                instructions: instructions
            )
        })
        alert.addAction(UIAlertAction(title: "更正", style: .default) { [weak self] _ in
            self?.presentRelatedGroupCorrectionEditor(
                item: item,
                items: items,
                nextIndex: nextIndex,
                instructions: instructions
            )
        })
        alert.addAction(UIAlertAction(title: "拒绝", style: .destructive) { [weak self] _ in
            self?.continueRelatedGroupActionPicker(
                item: item,
                action: .reject,
                items: items,
                nextIndex: nextIndex,
                instructions: instructions
            )
        })
        present(alert, animated: true)
    }

    private func presentRelatedGroupCorrectionEditor(
        item: OwnerTruthCandidateInboxItemViewState,
        items: [OwnerTruthCandidateInboxItemViewState],
        nextIndex: Int,
        instructions: [OwnerTruthCandidateRelatedGroupReviewInstruction]
    ) {
        let alert = UIAlertController(
            title: "更正第 \(nextIndex + 1) 条候选",
            message: "请修改\(item.primaryFieldTitle)。系统会重新整理时间、人物、极性和程度，并在确认前展示新的结构化差异。",
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.text = item.primaryValue
            textField.autocapitalizationType = .sentences
            textField.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: "返回", style: .cancel) { [weak self] _ in
            self?.presentRelatedGroupActionPicker(
                items: items,
                nextIndex: nextIndex,
                instructions: instructions
            )
        })
        alert.addAction(UIAlertAction(title: "保存更正", style: .default) { [weak self, weak alert] _ in
            let text = alert?.textFields?.first?.text ?? ""
            self?.continueRelatedGroupActionPicker(
                item: item,
                action: .correct,
                correctedPrimaryValue: text,
                items: items,
                nextIndex: nextIndex,
                instructions: instructions
            )
        })
        present(alert, animated: true)
    }

    private func continueRelatedGroupActionPicker(
        item: OwnerTruthCandidateInboxItemViewState,
        action: OwnerTruthCandidateReviewAction,
        correctedPrimaryValue: String? = nil,
        items: [OwnerTruthCandidateInboxItemViewState],
        nextIndex: Int,
        instructions: [OwnerTruthCandidateRelatedGroupReviewInstruction]
    ) {
        do {
            let correctedValue: [String: OwnerTruthJSONValue]?
            let correctedValueSchemaVersion: String?
            if action == .correct {
                let normalizedValue = correctedPrimaryValue?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !normalizedValue.isEmpty else {
                    showRelatedGroupCorrectionRequiredAlert(
                        item: item,
                        items: items,
                        nextIndex: nextIndex,
                        instructions: instructions
                    )
                    return
                }
                // Never resend a copied V5 envelope. The backend rebuilds the
                // typed correction from this owner assertion for preview and
                // terminal confirmation.
                correctedValue = [item.primaryField.rawValue: .string(normalizedValue)]
                correctedValueSchemaVersion = item.contentSchemaVersion
            } else {
                correctedValue = nil
                correctedValueSchemaVersion = nil
            }
            let instruction = try OwnerTruthCandidateRelatedGroupReviewInstruction(
                candidate: item,
                action: action,
                correctedValue: correctedValue,
                correctedValueSchemaVersion: correctedValueSchemaVersion,
                reasonCode: action == .correct
                    ? "ownerCorrectedRelatedGroup"
                    : "ownerReviewedRelatedGroup"
            )
            presentRelatedGroupActionPicker(
                items: items,
                nextIndex: nextIndex + 1,
                instructions: instructions + [instruction]
            )
        } catch {
            showRelatedGroupRequestFailedAlert()
        }
    }

    private func showRelatedGroupCorrectionRequiredAlert(
        item: OwnerTruthCandidateInboxItemViewState,
        items: [OwnerTruthCandidateInboxItemViewState],
        nextIndex: Int,
        instructions: [OwnerTruthCandidateRelatedGroupReviewInstruction]
    ) {
        let alert = UIAlertController(
            title: "请填写更正内容",
            message: "更正不能提交为空。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "继续编辑", style: .default) { [weak self] _ in
            self?.presentRelatedGroupCorrectionEditor(
                item: item,
                items: items,
                nextIndex: nextIndex,
                instructions: instructions
            )
        })
        present(alert, animated: true)
    }

    private func previewRelatedGroup(
        instructions: [OwnerTruthCandidateRelatedGroupReviewInstruction]
    ) {
        guard instructions.count >= 2 else {
            showRelatedGroupSelectionRequiredAlert()
            return
        }
        guard !isRelatedGroupRequestInFlight else { return }
        let generation = reviewContextGeneration
        let requestID = UUID()
        relatedGroupRequestID = requestID
        isRelatedGroupRequestInFlight = true
        updateBatchNavigation(isSubmitting: true)
        relatedGroupReviewUseCase.preview(instructions: instructions) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.relatedGroupRequestID == requestID else { return }
                self.relatedGroupRequestID = nil
                self.isRelatedGroupRequestInFlight = false
                self.updateBatchNavigation(isSubmitting: false)
                guard generation == self.reviewContextGeneration else { return }
                switch result {
                case .success(let proposal):
                    self.showRelatedGroupPreview(proposal)
                case .failure(let error):
                    self.handleRelatedGroupRequestFailure(error) { [weak self] in
                        self?.previewRelatedGroup(instructions: instructions)
                    }
                }
            }
        }
    }

    @objc private func cancelBatchSelectionTapped() {
        if isSelectingRelatedGroup {
            endRelatedGroupSelection()
        } else {
            endBatchSelection()
        }
    }

    private var orderedSelectedBatchCandidateIDs: [OwnerTruthRecordID] {
        renderedState.items.compactMap { item in
            guard item.supportsBatchAcceptance,
                  selectedBatchCandidateIDs.contains(item.id) else {
                return nil
            }
            return item.id
        }
    }

    private var orderedSelectedRelatedGroupItems: [OwnerTruthCandidateInboxItemViewState] {
        renderedState.items.filter {
            $0.supportsRelatedGroupReview && selectedRelatedGroupCandidateIDs.contains($0.id)
        }
    }

    private func pruneBatchSelection() {
        let visibleBatchCandidateIDs = Set(
            renderedState.items
                .filter(\.supportsBatchAcceptance)
                .map(\.id)
        )
        selectedBatchCandidateIDs.formIntersection(visibleBatchCandidateIDs)
    }

    private func pruneRelatedGroupSelection() {
        let visibleRelatedCandidateIDs = Set(
            renderedState.items
                .filter(\.supportsRelatedGroupReview)
                .map(\.id)
        )
        selectedRelatedGroupCandidateIDs.formIntersection(visibleRelatedCandidateIDs)
    }

    private func restoreBatchSelection() {
        guard isSelectingBatch || isSelectingRelatedGroup else { return }
        for (index, item) in renderedState.items.enumerated()
        where selectedBatchCandidateIDs.contains(item.id)
            || selectedRelatedGroupCandidateIDs.contains(item.id) {
            tableView.selectRow(
                at: IndexPath(row: index, section: 0),
                animated: false,
                scrollPosition: .none
            )
        }
    }

    private func updateBatchNavigation(isSubmitting: Bool) {
        refreshButton.isEnabled = !isSubmitting
        if liveScope != nil {
            navigationItem.rightBarButtonItems = [refreshButton,
                UIBarButtonItem(title: "查看全部", style: .plain, target: self, action: #selector(showAllCandidates))]
            return
        }
        if isSelectingRelatedGroup {
            tableView.setEditing(true, animated: false)
            navigationItem.leftBarButtonItem = cancelBatchSelectionButton
            navigationItem.rightBarButtonItems = [relatedGroupPreviewButton]
            relatedGroupPreviewButton.title = Self.relatedGroupPreviewButtonTitle(
                orderedSelectedRelatedGroupItems.count
            )
            relatedGroupPreviewButton.isEnabled = !isSubmitting
                && orderedSelectedRelatedGroupItems.count >= 2
            cancelBatchSelectionButton.isEnabled = !isSubmitting
        } else if isSelectingBatch {
            tableView.setEditing(true, animated: false)
            navigationItem.leftBarButtonItem = cancelBatchSelectionButton
            navigationItem.rightBarButtonItems = [batchConfirmButton]
            batchConfirmButton.title = "确认 \(orderedSelectedBatchCandidateIDs.count) 条"
            batchConfirmButton.isEnabled = !isSubmitting && !orderedSelectedBatchCandidateIDs.isEmpty
            cancelBatchSelectionButton.isEnabled = !isSubmitting
        } else {
            tableView.setEditing(false, animated: false)
            navigationItem.leftBarButtonItem = nil
            var items = [refreshButton, batchSelectionButton]
            if renderedState.items.filter(\.supportsRelatedGroupReview).count >= 2 {
                items.append(relatedGroupSelectionButton)
            }
            navigationItem.rightBarButtonItems = items
            batchSelectionButton.isEnabled = !isSubmitting
                && renderedState.items.contains(where: \.supportsBatchAcceptance)
            relatedGroupSelectionButton.isEnabled = !isSubmitting
                && renderedState.items.filter(\.supportsRelatedGroupReview).count >= 2
            historyButton.isEnabled = !isSubmitting
        }
    }

    private func endBatchSelection() {
        isSelectingBatch = false
        selectedBatchCandidateIDs.removeAll()
        tableView.setEditing(false, animated: true)
        updateBatchNavigation(isSubmitting: false)
    }

    private func endRelatedGroupSelection() {
        isSelectingRelatedGroup = false
        selectedRelatedGroupCandidateIDs.removeAll()
        tableView.setEditing(false, animated: true)
        updateBatchNavigation(isSubmitting: false)
    }

    private func showBatchSelectionRequiredAlert() {
        let alert = UIAlertController(
            title: "请选择候选记忆",
            message: "只有标准候选记忆可以批量确认；需要更正或敏感内容请逐条审核。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private func showRelatedGroupSelectionRequiredAlert() {
        let alert = UIAlertController(
            title: "请选择至少两条关联候选",
            message: "关联确认只用于确实相互依赖的 V5 候选。请按列表顺序选择，系统会先预览每条对正式记忆的影响，再把整组原子提交。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private func showRelatedGroupRequestFailedAlert() {
        let alert = UIAlertController(
            title: "关联确认暂未完成",
            message: "预览或提交时发现候选、正式记忆版本或授权状态已变化。不会写入部分结果，请重新载入后再预览。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private func handleRelatedGroupRequestFailure(
        _ error: Error,
        retry: @escaping () -> Void
    ) {
        let disposition = OwnerTruthCandidateRelatedGroupReviewFailureDisposition(error: error)
        let alert: UIAlertController
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        relatedGroupFailureActionForUIQA = nil
        #endif
        switch disposition {
        case .stalePreview:
            alert = UIAlertController(
                title: "预览已过期",
                message: "候选记忆或正式记忆版本已经变化，本次没有写入任何内容。请重新载入并确认新的变更预览。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "重新载入", style: .default) { [weak self] _ in
                self?.useCase.send(.refresh)
            })
            #if UI_QA_SIMULATOR && targetEnvironment(simulator)
            relatedGroupFailureActionForUIQA = { [weak self] in
                self?.useCase.send(.refresh)
            }
            #endif
        case .unavailable:
            alert = UIAlertController(
                title: "关联确认暂不可用",
                message: "当前账号授权或发布策略已变化，本次没有写入任何内容。请稍后重新进入待确认记忆。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "知道了", style: .default))
        case .outcomeUnknown:
            alert = UIAlertController(
                title: "关联确认结果待核实",
                message: "提交请求可能已经到达服务端。为避免重复写入，当前只能核实原请求结果，不能再次提交。你可以安全返回，稍后重新进入查看。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "稍后查看", style: .cancel))
            alert.addAction(UIAlertAction(title: "核实结果", style: .default) { [weak self] _ in
                self?.useCase.resumePendingReviewResultIfNeeded()
            })
            #if UI_QA_SIMULATOR && targetEnvironment(simulator)
            relatedGroupFailureActionForUIQA = { [weak self] in
                self?.useCase.resumePendingReviewResultIfNeeded()
            }
            #endif
        case .retryable:
            alert = UIAlertController(
                title: "关联确认暂未完成",
                message: "网络或服务暂时不可用，本次尚未确认写入。你可以保留当前预览并用同一提交请求重试。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "稍后重试", style: .cancel))
            alert.addAction(UIAlertAction(title: "重试", style: .default) { _ in
                retry()
            })
            #if UI_QA_SIMULATOR && targetEnvironment(simulator)
            relatedGroupFailureActionForUIQA = retry
            #endif
        }
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        present(alert, animated: true) { [weak self, weak alert] in
            self?.onRelatedGroupFailureRenderedForUIQA?(
                disposition,
                alert?.message ?? ""
            )
        }
        #else
        present(alert, animated: true)
        #endif
    }

    private func showRelatedGroupPreview(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal
    ) {
        let generation = reviewContextGeneration
        let message = relatedGroupPreviewText(proposal)
        let isReviewable = proposal.reviewability == .reviewable
        let previewController = OwnerTruthReviewPreviewViewController(
            title: "确认关联候选的变更预览",
            statusText: "请完整核对以下变化。提交后，请核对以下内容后确认。",
            previewText: message,
            isReviewable: isReviewable,
            returnTitle: "返回调整",
            confirmTitle: "原子提交",
            accessibilityPrefix: "owner-truth-related-group",
            onConfirm: { [weak self] in
                guard let self, generation == self.reviewContextGeneration else { return }
                self.confirmRelatedGroup(proposal)
            }
        )
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        present(previewController, animated: true) { [weak self] in
            self?.onRelatedGroupPreviewRenderedForUIQA?(
                proposal,
                message
            )
        }
        #else
        present(previewController, animated: true)
        #endif
    }

    private func confirmRelatedGroup(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal
    ) {
        guard !isRelatedGroupRequestInFlight else { return }
        let generation = reviewContextGeneration
        let requestID = UUID()
        relatedGroupRequestID = requestID
        isRelatedGroupRequestInFlight = true
        updateBatchNavigation(isSubmitting: true)
        relatedGroupReviewUseCase.confirm(proposal: proposal) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.relatedGroupRequestID == requestID else { return }
                self.relatedGroupRequestID = nil
                self.isRelatedGroupRequestInFlight = false
                self.updateBatchNavigation(isSubmitting: false)
                guard generation == self.reviewContextGeneration else { return }
                switch result {
                case .success(let receipt):
                    let accepted = receipt.members.filter { $0.decision == .accepted }.count
                    let corrected = receipt.members.filter { $0.decision == .corrected }.count
                    let rejected = receipt.members.filter { $0.decision == .rejected }.count
                    self.relatedGroupNotice = "已处理 \(receipt.members.count) 条记忆：确认 \(accepted) 条、更正 \(corrected) 条、拒绝 \(rejected) 条。正式记忆与审核记录已同步更新。"
                    self.endRelatedGroupSelection()
                    self.useCase.send(.refresh)
                case .failure(let error):
                    self.handleRelatedGroupRequestFailure(error) { [weak self] in
                        self?.confirmRelatedGroup(proposal)
                    }
                }
            }
        }
    }

    private func relatedGroupPreviewText(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal
    ) -> String {
        let memberLines = proposal.members.flatMap { member -> [String] in
            let heading = "第 \(member.operationIndex + 1) 条（\(groupActionText(member.action))）"
            guard member.action != .reject else {
                return ["\(heading)：拒绝候选，不新增正式事实"]
            }
            return [heading] + member.proposedChangeSet.operations.flatMap { operation -> [String] in
                let before = groupFactSummary(operation.factDiff.before)
                    ?? (operation.recognizedKind == .add ? "无对应正式记忆" : "信息不完整")
                let after = groupFactSummary(operation.factDiff.after)
                    ?? (operation.recognizedKind == .noPersonalFact
                        ? "不写入跨会话正式记忆"
                        : "信息不完整")
                let heading = "\(operationTitleTextForGroup(operation.operationKind))：\(before) -> \(after)"
                let fieldLines = operation.factDiff.changedFields.flatMap(ownerTruthStructuredFieldDiffTexts)
                return [heading] + fieldLines
            }
        }
        let dependencyText = proposal.dependencies.count == 1
            ? "第 1 条确认成功后才会提交第 2 条。"
            : "会按显示顺序核验关联关系；任一环节失败，整组都不会提交。"
        return ([
            dependencyText,
        ] + memberLines).joined(separator: "\n\n")
    }

    private func groupActionText(_ action: OwnerTruthCandidateReviewAction) -> String {
        switch action {
        case .accept: return "确认"
        case .correct: return "更正"
        case .reject: return "拒绝"
        }
    }

    private func groupFactSummary(_ value: OwnerTruthJSONValue?) -> String? {
        value?.ownerTruthFactPreviewText
    }

    private func operationTitleTextForGroup(_ operationKind: String) -> String {
        switch OwnerTruthCandidateChangeSetOperationKind(rawValue: operationKind) {
        case .add: return "新增正式记忆"
        case .addEvidence: return "补充来源依据"
        case .refine: return "补充事实细节"
        case .temporalChange: return "记录时间变化"
        case .correct: return "修订正式记忆"
        case .dispute: return "保留冲突记录"
        case .duplicate: return "识别为重复事实"
        case .noPersonalFact: return "不新增跨会话事实"
        case nil: return "无法识别的操作"
        }
    }

    private func openCandidateDetail(_ item: OwnerTruthCandidateInboxItemViewState) {
        let generation = reviewContextGeneration
        let controller = OwnerTruthCandidateDetailViewController(item: item, draftAccountLease: AccountLeaseRuntime.shared.capture())
        var activeReviewIntentID: UUID?
        controller.onAccept = { [weak self, weak controller] in
            guard let self, generation == self.reviewContextGeneration else { return }
            guard controller?.beginReviewSubmission() == true else { return }
            let intentID = UUID()
            activeReviewIntentID = intentID
            self.useCase.send(.accept(
                candidateID: item.id,
                displayedBinding: item.reviewBinding
            ), intentID: intentID)
        }
        controller.onRequestCorrectionPreview = { [weak self] correctedValue, correctedFacetValues, completion in
            guard let self, generation == self.reviewContextGeneration else {
                completion(.failure(OwnerTruthRemoteContractError.invalidCommand(
                    "Candidate review is no longer available"
                )))
                return
            }
            self.useCase.previewCorrection(
                candidateID: item.id,
                correctedPrimaryValue: correctedValue,
                correctedFacetValues: correctedFacetValues,
                completion: completion
            )
        }
        controller.onCorrect = { [weak self, weak controller] correctedValue, correctedFacetValues, verifiedPreview in
            guard let self, generation == self.reviewContextGeneration else { return }
            guard controller?.beginReviewSubmission() == true else { return }
            let intentID = UUID()
            activeReviewIntentID = intentID
            self.useCase.send(.correct(
                candidateID: item.id,
                correctedPrimaryValue: correctedValue,
                correctedFacetValues: correctedFacetValues,
                proposedChangeSet: verifiedPreview?.proposal,
                displayedBinding: nil,
                verifiedCorrectionPreview: verifiedPreview
            ), intentID: intentID)
        }
        controller.onReject = { [weak self, weak controller] in
            guard let self, generation == self.reviewContextGeneration else { return }
            guard controller?.beginReviewSubmission() == true else { return }
            let intentID = UUID()
            activeReviewIntentID = intentID
            self.useCase.send(.reject(
                candidateID: item.id,
                displayedBinding: item.reviewBinding
            ), intentID: intentID)
        }
        useCase.onReviewOperationEvent = { [weak self, weak controller] event in
            guard let self,
                  event.candidateID == item.id,
                  activeReviewIntentID == event.intentID,
                  generation == self.reviewContextGeneration,
                  let controller else { return }
            activeReviewIntentID = nil
            switch event.outcome {
            case .committed:
                controller.reviewDidCommit()
                controller.navigationController?.popViewController(animated: true)
            case .outcomeUnknown(let notice):
                controller.setReviewOutcomeUnknown()
                controller.showReviewSubmissionFailure(self.noticeText(notice))
            case .failed(let notice), .notSent(let notice), .serverRejected(let notice):
                controller.setReviewSubmissionInFlight(false)
                if notice == .candidateVersionChanged || notice == .candidateSourceInactive {
                    if item.evidenceText != nil { controller.concealEvidence() }
                    controller.showReviewSubmissionFailure(self.noticeText(notice)) { [weak self, weak controller] in
                        guard let self, self.reviewContextGeneration == generation else { return }
                        controller?.navigationController?.popViewController(animated: true)
                        self.useCase.send(.refresh)
                    }
                } else {
                    controller.showReviewSubmissionFailure(self.noticeText(notice))
                }
            }
        }
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        controller.onRenderedForUIQA = { [weak self, weak controller] renderedItem in
            guard let controller else { return }
            self?.onCandidateDetailRenderedForUIQA?(renderedItem, controller)
        }
        #endif
        navigationController?.pushViewController(controller, animated: true)
    }

    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    var onCandidateDetailRenderedForUIQA: ((OwnerTruthCandidateInboxItemViewState, OwnerTruthCandidateDetailViewController) -> Void)?
    var onHistoryViewStateRenderedForUIQA: ((OwnerTruthCandidateReviewHistoryViewState, OwnerTruthCandidateReviewHistoryViewController) -> Void)?
    var onMemoryVersionHistoryViewStateRenderedForUIQA: ((OwnerTruthMemoryVersionHistoryViewState) -> Void)?
    var onRelatedGroupPreviewRenderedForUIQA: ((OwnerTruthMemoryChangeSetGroupProposal, String) -> Void)?
    var onRelatedGroupFailureRenderedForUIQA: ((
        OwnerTruthCandidateRelatedGroupReviewFailureDisposition,
        String
    ) -> Void)?

    var formalMemoryNoticeVisibleForUIQA: Bool {
        !formalMemoryNoticeLabel.isHidden && !(formalMemoryNoticeLabel.text ?? "").isEmpty
    }

    var formalMemoryNoticeTextForUIQA: String? {
        formalMemoryNoticeLabel.text
    }

    func runUIQAAcceptFirstCandidate() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled,
              let candidateID = renderedState.items.first?.id else {
            return
        }
        useCase.send(.accept(candidateID: candidateID))
    }

    func runUIQARefreshCandidateInbox() {
        refreshTapped()
    }

    func runUIQAAcceptAllBatchCandidates() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled else { return }
        let candidateIDs = renderedState.items
            .filter(\.supportsBatchAcceptance)
            .map(\.id)
        guard !candidateIDs.isEmpty else { return }
        useCase.send(.acceptBatch(candidateIDs: candidateIDs))
    }

    func runUIQAOpenFirstCandidateDetail() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled,
              let item = renderedState.items.first else {
            return
        }
        openCandidateDetail(item)
    }

    func runUIQAOpenHistory() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled else { return }
        historyTapped()
    }

    /// Simulator-only owner choices for the linked-group audit. The real UI
    /// collects the same instruction objects through its action pickers; this
    /// hook keeps the smoke deterministic without exposing test controls to a
    /// production build.
    func runUIQAPreviewRelatedGroupMixedActions() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled else { return }
        let items = renderedState.items.filter(\.supportsRelatedGroupReview)
        guard items.count == 2 else { return }
        isSelectingBatch = false
        isSelectingRelatedGroup = true
        selectedBatchCandidateIDs.removeAll()
        selectedRelatedGroupCandidateIDs = Set(items.map(\.id))
        updateBatchNavigation(isSubmitting: false)
        do {
            let instructions = [
                try OwnerTruthCandidateRelatedGroupReviewInstruction(
                    candidate: items[0],
                    action: .correct,
                    correctedValue: [
                        items[0].primaryField.rawValue: .string(
                            "我在 2017 年从 A 大学计算机专业毕业。"
                        ),
                    ],
                    correctedValueSchemaVersion: items[0].contentSchemaVersion,
                    reasonCode: "ownerCorrectedRelatedGroup"
                ),
                try OwnerTruthCandidateRelatedGroupReviewInstruction(
                    candidate: items[1],
                    action: .reject,
                    reasonCode: "ownerReviewedRelatedGroup"
                ),
            ]
            previewRelatedGroup(instructions: instructions)
        } catch {
            showRelatedGroupRequestFailedAlert()
        }
    }

    func runUIQAConfirmRelatedGroup(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal
    ) {
        guard OwnerTruthCandidateReviewQAGate.isEnabled else { return }
        let confirm = { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                self?.confirmRelatedGroup(proposal)
            }
        }
        if let alert = presentedViewController {
            alert.dismiss(animated: false, completion: confirm)
        } else {
            confirm()
        }
    }

    func runUIQAShowRelatedGroupPreview(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal
    ) {
        showRelatedGroupPreview(proposal)
    }

    func runUIQAConfirmRelatedGroupTwice(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal
    ) {
        guard OwnerTruthCandidateReviewQAGate.isEnabled else { return }
        let confirmTwice = { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                self?.confirmRelatedGroup(proposal)
                self?.confirmRelatedGroup(proposal)
            }
        }
        if let alert = presentedViewController {
            alert.dismiss(animated: false, completion: confirmTwice)
        } else {
            confirmTwice()
        }
    }

    func runUIQAInvokeRelatedGroupFailureAction() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled,
              let action = relatedGroupFailureActionForUIQA else {
            return
        }
        relatedGroupFailureActionForUIQA = nil
        let invoke = {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                action()
            }
        }
        if let alert = presentedViewController {
            alert.dismiss(animated: false, completion: invoke)
        } else {
            invoke()
        }
    }
    #endif
}

extension OwnerTruthCandidateInboxViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int { themesEnabled ? 2 : 1 }
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 1 && (!themes.isEmpty || themeCursor != nil) ? "对话主题" : nil
    }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 1 ? themes.count + (themeCursor == nil ? 0 : 1) : (liveScope == nil ? renderedState.items.count : 0)
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        if indexPath.section == 1 {
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
            if indexPath.row == themes.count { cell.textLabel?.text = "载入更多主题"; return cell }
            let theme = themes[indexPath.row]
            cell.textLabel?.text = theme.title
            cell.detailTextLabel?.text = [(theme.binding.version > 1 ? "有新补充 · " : "") + theme.summary, OwnerTruthMemoryDisplay.timestamp(theme.sourceCreatedAt, prefix: "记录于")].compactMap { $0 }.joined(separator: "\n")
            cell.backgroundColor = DJDesignTokens.Color.surface
            cell.textLabel?.textColor = DJDesignTokens.Color.textPrimary
            cell.detailTextLabel?.textColor = DJDesignTokens.Color.textSecondary
            cell.detailTextLabel?.numberOfLines = 3; cell.accessoryType = .disclosureIndicator
            cell.accessibilityIdentifier = "live-theme-card-\(theme.binding.topicId)"
            return cell
        }
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OwnerTruthCandidateInboxCell.reuseIdentifier,
            for: indexPath
        ) as! OwnerTruthCandidateInboxCell
        cell.configure(renderedState.items[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if indexPath.section == 1 {
            tableView.deselectRow(at: indexPath, animated: true)
            guard !isSelectingBatch, !isSelectingRelatedGroup else { return }
            if indexPath.row == themes.count { if let cursor = themeCursor { refreshThemes(after: cursor) }; return }
            guard themes.indices.contains(indexPath.row), let client = candidateClient as? OwnerTruthLiveThemeClient else { return }
            let theme = themes[indexPath.row], generation = reviewContextGeneration
            let controller = OwnerTruthLiveThemeDetailViewController(theme: theme, lease: accountLease,
                client: client, runtime: accountLeaseRuntime, pending: pendingResultStore)
            controller.onVerifiedCompletion = { [weak self] record, commit in
                guard let self, generation == self.reviewContextGeneration,
                      self.useCase.recordVerifiedLiveThemeCompletion(commit, record: record, theme: theme) else { return }
                self.themes.removeAll(where: self.matchesVerifiedGroup)
                self.render(self.useCase.viewState)
            }
            controller.onCompleted = { [weak self] in
                guard let self, self.reviewContextGeneration == generation else { return }
                self.refreshThemes()
                if self.liveScope == nil { self.useCase.send(.refresh) }
            }
            navigationController?.pushViewController(controller, animated: true); return
        }
        guard renderedState.items.indices.contains(indexPath.row) else {
            return
        }
        let item = renderedState.items[indexPath.row]
        if isSelectingBatch {
            guard item.supportsBatchAcceptance else {
                tableView.deselectRow(at: indexPath, animated: false)
                showBatchSelectionRequiredAlert()
                return
            }
            selectedBatchCandidateIDs.insert(item.id)
            updateBatchNavigation(isSubmitting: false)
            return
        }
        if isSelectingRelatedGroup {
            guard item.supportsRelatedGroupReview else {
                tableView.deselectRow(at: indexPath, animated: false)
                showRelatedGroupSelectionRequiredAlert()
                return
            }
            selectedRelatedGroupCandidateIDs.insert(item.id)
            updateBatchNavigation(isSubmitting: false)
            return
        }
        tableView.deselectRow(at: indexPath, animated: true)
        openCandidateDetail(item)
    }

    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        guard indexPath.section == 0 else { return }
        guard (isSelectingBatch || isSelectingRelatedGroup),
              renderedState.items.indices.contains(indexPath.row) else {
            return
        }
        let item = renderedState.items[indexPath.row]
        if isSelectingBatch {
            selectedBatchCandidateIDs.remove(item.id)
        } else {
            selectedRelatedGroupCandidateIDs.remove(item.id)
        }
        updateBatchNavigation(isSubmitting: false)
    }

    func tableView(
        _ tableView: UITableView,
        willSelectRowAt indexPath: IndexPath
    ) -> IndexPath? {
        if indexPath.section == 1 { return (isSelectingBatch || isSelectingRelatedGroup) ? nil : indexPath }
        guard (isSelectingBatch || isSelectingRelatedGroup),
              renderedState.items.indices.contains(indexPath.row) else {
            return indexPath
        }
        let item = renderedState.items[indexPath.row]
        guard isSelectingBatch ? item.supportsBatchAcceptance : item.supportsRelatedGroupReview else {
            if isSelectingBatch {
                showBatchSelectionRequiredAlert()
            } else {
                showRelatedGroupSelectionRequiredAlert()
            }
            return nil
        }
        return indexPath
    }
}

final class OwnerTruthCandidateDetailViewController: UIViewController, UITextViewDelegate {
    static func changeSetBaseRevisionText(_ revision: Int) -> String {
        "基于正式记忆第 \(revision) 次修订快照"
    }

    static func changeSetTargetVersionText(_ version: Int) -> String {
        "目标：正式记忆第 \(version) 版"
    }

    static func changeSetBeforeText(_ text: String) -> String {
        "确认前：\(text)"
    }

    static func changeSetAfterText(_ text: String) -> String {
        "确认后：\(text)"
    }

    static func changeSetChangedFieldsText(_ paths: String) -> String {
        "字段变化：\(paths)"
    }

    private let draftLeaseIsValid: (AccountLease) -> Bool
    private let draftAccountLease: AccountLease?
    private let draftStore: OwnerTruthCandidateEditDraftStore
    private var editDraft: OwnerTruthCandidateEditDraftStore.Draft?
    private var draftReadFailed = false
    private var editDirty = false
    private var submittedDraft: OwnerTruthCandidateEditDraftStore.Draft?
    private var draftSave: DispatchWorkItem?
    private let item: OwnerTruthCandidateInboxItemViewState
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let correctionCard = UIView()
    private let correctionTextView = UITextView()
    private let correctionErrorLabel = UILabel()
    private var facetTextFields: [OwnerTruthMemoryFacetKind: UITextField] = [:]
    private var correctionPreviewGeneration: UInt = 0
    private var didEmitRenderedForUIQA = false
    private var reviewSubmissionInFlight = false
    private var reviewOutcomeUnknown = false

    var onAccept: (() -> Void)?
    var onRequestCorrectionPreview: ((
        String,
        [OwnerTruthMemoryFacetKind: [String]]?,
        @escaping (Result<OwnerTruthVerifiedCorrectionPreview, Error>) -> Void
    ) -> Void)?
    var onCorrect: ((
        String,
        [OwnerTruthMemoryFacetKind: [String]]?,
        OwnerTruthVerifiedCorrectionPreview?
    ) -> Void)?
    var onReject: (() -> Void)?
    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    var onRenderedForUIQA: ((OwnerTruthCandidateInboxItemViewState) -> Void)?
    var onCorrectionPreviewRenderedForUIQA: ((OwnerTruthCandidateChangeSetProposal, String) -> Void)?

    var displayedBindingForUIQA: OwnerTruthCandidateReviewBinding? { item.reviewBinding }

    var renderedTextForUIQA: String {
        labelTexts(in: view).joined(separator: "\n")
    }

    var contentIsScrollableForUIQA: Bool {
        view.layoutIfNeeded()
        return scrollView.contentSize.height > scrollView.bounds.height
    }

    func runUIQAShowCorrectionPreview(
        _ proposal: OwnerTruthCandidateChangeSetProposal
    ) {
        presentCorrectionPreviewForUIQA(
            proposal,
            onConfirm: nil
        )
    }

    func scrollToAcceptActionForUIQA() -> Bool {
        view.layoutIfNeeded()
        guard let button = descendant(
            in: view,
            accessibilityIdentifier: "owner-truth-candidate-detail-accept"
        ) else { return false }
        let buttonRect = button.convert(button.bounds, to: scrollView)
        scrollView.scrollRectToVisible(buttonRect.insetBy(dx: 0, dy: -16), animated: false)
        view.layoutIfNeeded()
        return scrollView.bounds.intersects(buttonRect)
    }

    private func labelTexts(in root: UIView) -> [String] {
        let ownText = (root as? UILabel)?.text.map { [$0] } ?? []
        return ownText + root.subviews.flatMap(labelTexts(in:))
    }

    private func descendant(in root: UIView, accessibilityIdentifier: String) -> UIView? {
        if root.accessibilityIdentifier == accessibilityIdentifier { return root }
        for child in root.subviews {
            if let match = descendant(in: child, accessibilityIdentifier: accessibilityIdentifier) {
                return match
            }
        }
        return nil
    }
    #endif

    init(item: OwnerTruthCandidateInboxItemViewState, draftAccountLease: AccountLease? = nil,
         draftStore: OwnerTruthCandidateEditDraftStore = .shared,
         draftLeaseIsValid: @escaping (AccountLease) -> Bool = { AccountLeaseRuntime.shared.validate($0, at: .commit).allowed }) {
        self.item = item
        self.draftAccountLease = draftAccountLease
        self.draftStore = draftStore
        self.draftLeaseIsValid = draftLeaseIsValid
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setReviewSubmissionInFlight(_ inFlight: Bool) {
        reviewSubmissionInFlight = inFlight
        view.isUserInteractionEnabled = !inFlight
        navigationItem.hidesBackButton = inFlight
        view.accessibilityElementsHidden = false
        setReviewWriteActionsEnabled(!inFlight && !reviewOutcomeUnknown)
    }

    func beginReviewSubmission() -> Bool {
        guard !reviewSubmissionInFlight, !reviewOutcomeUnknown else { return false }
        guard !editDirty, !draftReadFailed, draftStillMatches() else { return false }
        submittedDraft = editDraft
        setReviewSubmissionInFlight(true)
        return true
    }

    func setReviewOutcomeUnknown() {
        reviewSubmissionInFlight = false
        reviewOutcomeUnknown = true
        view.isUserInteractionEnabled = true
        navigationItem.hidesBackButton = false
        setReviewWriteActionsEnabled(false)
    }

    private func setReviewWriteActionsEnabled(_ enabled: Bool) {
        for identifier in [
            "owner-truth-candidate-detail-accept",
            "owner-truth-candidate-detail-correct",
            "owner-truth-candidate-detail-reject",
        ] {
            let enabled = enabled && (identifier.hasSuffix("-correct") || !hasLocalChanges)
            descendantView(in: view, accessibilityIdentifier: identifier)?.isUserInteractionEnabled = enabled
            (descendantView(in: view, accessibilityIdentifier: identifier) as? UIControl)?.isEnabled = enabled
        }
    }

    private func descendantView(
        in root: UIView,
        accessibilityIdentifier: String
    ) -> UIView? {
        if root.accessibilityIdentifier == accessibilityIdentifier { return root }
        for child in root.subviews {
            if let match = descendantView(in: child, accessibilityIdentifier: accessibilityIdentifier) {
                return match
            }
        }
        return nil
    }

    func showReviewSubmissionFailure(_ message: String?, reload: (() -> Void)? = nil) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(
            title: "本条尚未完成提交",
            message: message ?? "请核对当前候选状态后再试。",
            preferredStyle: .alert
        )
        if let reload {
            correctionPreviewGeneration &+= 1
            setReviewWriteActionsEnabled(false)
            alert.addAction(UIAlertAction(title: "重新载入", style: .default) { [weak self] _ in
                self?.flushDraft()
                guard self?.editDirty == false else { return }
                reload()
            })
        } else {
            alert.addAction(UIAlertAction(title: "继续核对", style: .default))
        }
        present(alert, animated: true)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "待确认记忆"
        view.backgroundColor = DJDesignTokens.Color.background
        configureLayout()
        configureContent()
        restoreEditDraft()
        if hasLocalChanges { setReviewWriteActionsEnabled(true) }
        NotificationCenter.default.addObserver(self, selector: #selector(flushDraft),
            name: UIApplication.willResignActiveNotification, object: nil)
        if item.evidenceText != nil {
            for name in [Notification.Name.djAccountLifecycleWillTeardown, .djRecoveryAuthorityEpochDidChange, .djUserDidLogout] {
                NotificationCenter.default.addObserver(self, selector: #selector(concealEvidence), name: name, object: nil)
            }
        }
    }

    @objc fileprivate func concealEvidence() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.concealEvidence() }
            return
        }
        correctionPreviewGeneration &+= 1
        if presentedViewController is OwnerTruthReviewPreviewViewController { dismiss(animated: false) }
        view.endEditing(true)
        scrollView.isHidden = true
        setReviewOutcomeUnknown()
        title = "请返回重新核对"
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flushDraft()
        if isMovingFromParent || isBeingDismissed { correctionPreviewGeneration &+= 1 }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        guard !didEmitRenderedForUIQA else { return }
        didEmitRenderedForUIQA = true
        onRenderedForUIQA?(item)
        #endif
    }

    private func configureLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.keyboardDismissMode = .interactive

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.isLayoutMarginsRelativeArrangement = true
        contentStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 18,
            leading: DJDesignTokens.Spacing.page,
            bottom: 32,
            trailing: DJDesignTokens.Spacing.page
        )

        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func configureContent() {
        let heading = UILabel()
        heading.text = "确认这段记忆"
        heading.font = DJDesignTokens.Font.title(24)
        heading.textColor = DJDesignTokens.Color.textPrimary

        let introduction = UILabel()
        introduction.text = "看看是否准确，你可以修改内容，或选择不保存。"
        introduction.font = DJDesignTokens.Font.body(14)
        introduction.textColor = DJDesignTokens.Color.textTertiary
        introduction.numberOfLines = 0

        contentStack.addArrangedSubview(heading)
        contentStack.addArrangedSubview(introduction)
        contentStack.addArrangedSubview(makePrimaryContentCard())
        if item.evidenceText != nil || item.requiresIndividualReview {
            contentStack.addArrangedSubview(makeSourcesCard())
        }
        contentStack.addArrangedSubview(makeChangeSetCard())
        contentStack.addArrangedSubview(makeFacetsCard())

        configureCorrectionCard()
        correctionCard.isHidden = true
        contentStack.addArrangedSubview(correctionCard)
        contentStack.addArrangedSubview(makeActions())
    }

    private func makePrimaryContentCard() -> UIView {
        let titleLabel = sectionTitle(item.primaryFieldTitle)
        let valueLabel = UILabel()
        valueLabel.text = item.primaryValue
        valueLabel.font = DJDesignTokens.Font.body(17)
        valueLabel.textColor = DJDesignTokens.Color.textPrimary
        valueLabel.numberOfLines = 0
        valueLabel.accessibilityIdentifier = "owner-truth-candidate-primary-value"

        let versionLabel = UILabel()
        versionLabel.text = OwnerTruthMemoryDisplay.timestamp(item.createdAt, prefix: "整理于")
        versionLabel.isHidden = item.createdAt == nil
        versionLabel.font = DJDesignTokens.Font.label(12)
        versionLabel.textColor = DJDesignTokens.Color.textTertiary

        return card(containing: [titleLabel, valueLabel, versionLabel])
    }

    private func makeChangeSetCard() -> UIView {
        let titleLabel = sectionTitle("确认后将保存的变化")
        guard let proposal = item.proposedChangeSet else {
            let unavailable = messageLabel(
                item.contentSchemaVersion == "owner-truth-v5"
                    ? "正式记忆变更预览尚未加载。为避免确认到未知版本，本条暂不能提交，请返回后重新载入。"
                    : "该历史候选尚未提供正式记忆变更预览。"
            )
            unavailable.accessibilityIdentifier = "owner-truth-candidate-changeset-unavailable"
            return card(containing: [titleLabel, unavailable])
        }
        guard proposal.reviewability == .reviewable else {
            let unavailable = messageLabel("变更预览不完整，请重新载入后再确认。")
            unavailable.accessibilityIdentifier = "owner-truth-candidate-changeset-invalid"
            return card(containing: [titleLabel, unavailable])
        }

        if proposal.operations.count == 1, let operation = proposal.operations.first,
           operation.recognizedKind == .add,
           factSummary(operation.factDiff.after) == item.primaryValue,
           operation.factDiff.changedFields.flatMap(ownerTruthStructuredFieldDiffTexts).isEmpty {
            let empty = UIView(); empty.isHidden = true; return empty
        }
        var rows: [UIView] = [titleLabel]

        for operation in proposal.operations {
            let operationTitle = UILabel()
            operationTitle.text = operationTitleText(operation.operationKind)
            operationTitle.font = DJDesignTokens.Font.body(15)
            operationTitle.textColor = DJDesignTokens.Color.textPrimary
            operationTitle.numberOfLines = 0
            operationTitle.accessibilityIdentifier =
                "owner-truth-candidate-operation-\(operation.operationIndex)-title"
            rows.append(operationTitle)

            let targetLabel = messageLabel(operationTargetText(operation))
            targetLabel.accessibilityIdentifier =
                "owner-truth-candidate-operation-\(operation.operationIndex)-target"
            rows.append(targetLabel)
            let beforeText = factSummary(operation.factDiff.before)
            let afterText = factSummary(operation.factDiff.after)
            let beforeLabel = messageLabel(operationBeforeText(operation, summary: beforeText))
            beforeLabel.accessibilityIdentifier =
                "owner-truth-candidate-operation-\(operation.operationIndex)-before"
            rows.append(beforeLabel)
            let afterLabel = messageLabel(operationAfterText(operation, summary: afterText))
            afterLabel.accessibilityIdentifier =
                "owner-truth-candidate-operation-\(operation.operationIndex)-after"
            rows.append(afterLabel)
            if !operation.factDiff.changedFields.isEmpty {
                for (fieldIndex, field) in operation.factDiff.changedFields.enumerated() {
                    for (changeIndex, text) in ownerTruthStructuredFieldDiffTexts(field).enumerated() {
                        let fieldLabel = messageLabel(text)
                        fieldLabel.accessibilityIdentifier =
                            "owner-truth-candidate-operation-\(operation.operationIndex)-field-\(fieldIndex)-change-\(changeIndex)"
                        rows.append(fieldLabel)
                    }
                }
            }

        }
        if !proposal.dependencies.isEmpty {
            rows.append(messageLabel("本次变更包含前后依赖关系，系统会按显示顺序核验。"))
        }
        return card(containing: rows)
    }

    private func makeMetadataCard() -> UIView {
        let rows = [
            metadataRow(title: "记忆类型", value: memoryKindText(item.memoryKind)),
            metadataRow(title: "叙述视角", value: perspectiveText(item.perspective)),
            metadataRow(title: "确定程度", value: epistemicText(item.epistemicStatus)),
            metadataRow(title: "敏感程度", value: sensitivityText(item.sensitivity)),
        ]
        return card(containing: [sectionTitle("候选属性")] + rows)
    }

    private func makeFacetsCard() -> UIView {
        var views: [UIView] = [sectionTitle("请核对以下补充")]
        switch item.facetsState {
        case .available(let facets):
            for kind in OwnerTruthMemoryFacetKind.allCases {
                let values = facets.values(for: kind).filter {
                    $0.evidenceMode == .inferred || !item.primaryValue.contains($0.value)
                }
                guard !values.isEmpty else { continue }
                views.append(metadataRow(title: kind.title, value: values.map(\.value).joined(separator: "、")))
            }
        case .invalid:
            views.append(messageLabel("部分内容暂时无法读取，请刷新后再确认。"))
        case .unsupportedSchema:
            views.append(messageLabel("部分内容需要更新 App 后查看。"))
        case .legacyNotAvailable:
            break
        }
        let result = card(containing: views)
        result.isHidden = views.count == 1
        result.accessibilityIdentifier = "owner-truth-candidate-facets-card"
        return result
    }

    private func makeSourcesCard() -> UIView {
        var views: [UIView] = [sectionTitle("来源依据")]
        if item.requiresIndividualReview {
            views.append(messageLabel("整理结果与原话可能不同，请逐项核对后再保存。"))
        }
        if let text = item.evidenceText {
            let original = messageLabel("原话：\(text)")
            original.accessibilityIdentifier = "candidate-owner-evidence"
            views.append(original)
        }
        for reference in item.sourceReferences {
            let sourceLabel = UILabel()
            sourceLabel.font = DJDesignTokens.Font.body(14)
            sourceLabel.textColor = DJDesignTokens.Color.textPrimary
            sourceLabel.numberOfLines = 0
            let spanText: String
            if let start = reference.spanStart, let end = reference.spanEnd {
                spanText = " · 对应原内容第 \(start + 1)–\(max(start + 1, end)) 字符"
            } else {
                spanText = " · 引用整段素材"
            }
            sourceLabel.text = "来源 \(reference.ordinal) · 素材第 \(reference.sourceVersion) 版\(spanText)"
            sourceLabel.accessibilityIdentifier = "owner-truth-candidate-source-reference"
            views.append(sourceLabel)
        }
        let noteLabel = UILabel()
        noteLabel.text = "来源仅用于核对和追溯，不会向其他账号展示内部标识。"
        noteLabel.font = DJDesignTokens.Font.label(12)
        noteLabel.textColor = DJDesignTokens.Color.textTertiary
        noteLabel.numberOfLines = 0
        views.append(noteLabel)
        return card(containing: views)
    }

    private func configureCorrectionCard() {
        correctionCard.backgroundColor = DJDesignTokens.Color.surface
        correctionCard.layer.cornerRadius = 18
        correctionCard.layer.borderWidth = 1
        correctionCard.layer.borderColor = DJDesignTokens.Color.accent.withAlphaComponent(0.28).cgColor
        correctionCard.accessibilityIdentifier = "owner-truth-candidate-correction-card"

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10

        let titleLabel = sectionTitle("更正\(item.primaryFieldTitle)")
        let helpLabel = UILabel()
        helpLabel.text = "修改需要调整的内容，确认前还可以核对。"
        helpLabel.font = DJDesignTokens.Font.label(12)
        helpLabel.textColor = DJDesignTokens.Color.textTertiary
        helpLabel.numberOfLines = 0

        correctionTextView.delegate = self
        correctionTextView.text = item.primaryValue
        correctionTextView.font = DJDesignTokens.Font.body(16)
        correctionTextView.textColor = DJDesignTokens.Color.textPrimary
        correctionTextView.backgroundColor = DJDesignTokens.Color.background
        correctionTextView.layer.cornerRadius = 12
        correctionTextView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        correctionTextView.accessibilityIdentifier = "owner-truth-candidate-correction-input"
        correctionTextView.heightAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true

        correctionErrorLabel.font = DJDesignTokens.Font.label(12)
        correctionErrorLabel.textColor = .systemRed
        correctionErrorLabel.numberOfLines = 0
        correctionErrorLabel.isHidden = true

        let submitButton = actionButton(
            title: "提交更正并确认",
            backgroundColor: DJDesignTokens.Color.accent,
            foregroundColor: DJDesignTokens.Color.accentDeep,
            selector: #selector(submitCorrectionTapped)
        )
        submitButton.accessibilityIdentifier = "owner-truth-candidate-correction-submit"

        let cancelButton = actionButton(
            title: "取消更正",
            backgroundColor: .clear,
            foregroundColor: DJDesignTokens.Color.textSecondary,
            selector: #selector(cancelCorrectionTapped)
        )

        [titleLabel, helpLabel, correctionTextView].forEach(stack.addArrangedSubview)
        if case .available(let facets) = item.facetsState {
            let facetTitle = sectionTitle("补充内容")
            stack.addArrangedSubview(facetTitle)
            let facetHelp = messageLabel("多项内容请使用逗号分隔；留空表示移除该类线索。")
            stack.addArrangedSubview(facetHelp)
            for kind in OwnerTruthMemoryFacetKind.allCases {
                stack.addArrangedSubview(makeFacetEditor(kind: kind, facets: facets))
            }
        }
        [correctionErrorLabel, submitButton, cancelButton].forEach(stack.addArrangedSubview)
        correctionCard.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: correctionCard.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: correctionCard.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: correctionCard.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: correctionCard.bottomAnchor, constant: -16),
        ])
    }

    private func makeFacetEditor(
        kind: OwnerTruthMemoryFacetKind,
        facets: OwnerTruthMemoryFacets
    ) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 6

        let label = UILabel()
        label.text = kind.title
        label.font = DJDesignTokens.Font.label(12)
        label.textColor = DJDesignTokens.Color.textSecondary

        let textField = UITextField()
        textField.text = facets.values(for: kind).map(\.value).joined(separator: "，")
        textField.placeholder = "暂无\(kind.title)线索"
        textField.font = DJDesignTokens.Font.body(15)
        textField.textColor = DJDesignTokens.Color.textPrimary
        textField.backgroundColor = DJDesignTokens.Color.background
        textField.layer.cornerRadius = 10
        textField.clearButtonMode = .whileEditing
        textField.accessibilityIdentifier = "owner-truth-candidate-facet-\(kind.rawValue)-input"
        textField.heightAnchor.constraint(equalToConstant: 44).isActive = true
        textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        textField.leftViewMode = .always

        textField.addTarget(self, action: #selector(editDraftChanged), for: .editingChanged)
        facetTextFields[kind] = textField
        stack.addArrangedSubview(label)
        stack.addArrangedSubview(textField)
        return stack
    }

    private func makeActions() -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10

        let acceptButton = actionButton(
            title: "确认保存",
            backgroundColor: DJDesignTokens.Color.accent,
            foregroundColor: DJDesignTokens.Color.accentDeep,
            selector: #selector(acceptTapped)
        )
        acceptButton.accessibilityIdentifier = "owner-truth-candidate-detail-accept"
        setChangeSetActionAvailability(acceptButton)
        stack.addArrangedSubview(acceptButton)

        if item.supportsCorrection {
            let correctionButton = actionButton(
                title: "修改内容",
                backgroundColor: DJDesignTokens.Color.surface,
                foregroundColor: DJDesignTokens.Color.accentDeep,
                selector: #selector(showCorrectionTapped)
            )
            correctionButton.layer.borderWidth = 1
            correctionButton.layer.borderColor = DJDesignTokens.Color.accent.withAlphaComponent(0.32).cgColor
            correctionButton.accessibilityIdentifier = "owner-truth-candidate-detail-correct"
            setChangeSetActionAvailability(correctionButton)
            stack.addArrangedSubview(correctionButton)
        }

        let rejectButton = actionButton(
            title: "不保存",
            backgroundColor: .clear,
            foregroundColor: .systemRed,
            selector: #selector(rejectTapped)
        )
        rejectButton.accessibilityIdentifier = "owner-truth-candidate-detail-reject"
        setChangeSetActionAvailability(rejectButton)
        stack.addArrangedSubview(rejectButton)
        return stack
    }

    private func setChangeSetActionAvailability(_ button: UIButton) {
        guard item.contentSchemaVersion == "owner-truth-v5" else {
            return
        }
        let enabled = item.proposedChangeSet?.reviewability == .reviewable
            && item.reviewBinding != nil
        button.isEnabled = enabled
        button.alpha = enabled ? 1 : 0.45
    }

    private func operationTitleText(_ operationKind: String) -> String {
        switch operationKind {
        case "add": return "新增一条正式记忆"
        case "addEvidence": return "为现有正式记忆补充证据"
        case "refine": return "补充现有正式记忆的缺失细节"
        case "temporalChange": return "新增一条与原记录有关的时间变化"
        case "correct": return "更正已有记忆"
        case "dispute": return "保留一条与现有事实相冲突的待辨记录"
        case "duplicate": return "与已有记忆相同，不重复保存"
        case "noPersonalFact": return "不写入跨会话正式记忆"
        default: return "无法识别的正式记忆操作"
        }
    }

    private func factSummary(_ value: OwnerTruthJSONValue?) -> String? {
        value?.ownerTruthFactPreviewText
    }

    private func operationTargetText(_ operation: OwnerTruthCandidateChangeSetOperation) -> String {
        switch operation.recognizedKind {
        case .add:
            return "目标：新建一条独立正式记忆"
        case .noPersonalFact:
            return "目标：本次审核不新增跨会话正式记忆"
        default:
            guard let targetVersion = operation.targetMemoryVersion else {
                return "目标：信息不完整"
            }
            _ = targetVersion // The version still participates in binding, never in display.
            return "目标：已有记忆"
        }
    }

    private func operationBeforeText(
        _ operation: OwnerTruthCandidateChangeSetOperation,
        summary: String?
    ) -> String {
        if let summary { return Self.changeSetBeforeText(summary) }
        if operation.recognizedKind == .add { return "确认前：无对应正式记忆" }
        if operation.recognizedKind == .noPersonalFact { return "确认前：无跨会话正式事实" }
        return "确认前：信息不完整"
    }

    private func operationAfterText(
        _ operation: OwnerTruthCandidateChangeSetOperation,
        summary: String?
    ) -> String {
        if let summary { return Self.changeSetAfterText(summary) }
        if operation.recognizedKind == .noPersonalFact {
            return "确认后：不写入跨会话正式记忆"
        }
        return "确认后：信息不完整"
    }

    private func card(containing views: [UIView]) -> UIView {
        let cardView = UIView()
        cardView.backgroundColor = DJDesignTokens.Color.surface
        cardView.layer.cornerRadius = 18
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DJDesignTokens.Color.textTertiary.withAlphaComponent(0.16).cgColor

        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 10
        cardView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16),
        ])
        return cardView
    }

    private func sectionTitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.title(17)
        label.textColor = DJDesignTokens.Color.textPrimary
        return label
    }

    private func messageLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.label(12)
        label.textColor = DJDesignTokens.Color.textTertiary
        label.numberOfLines = 0
        return label
    }

    private func metadataRow(title: String, value: String) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 12
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = DJDesignTokens.Font.body(14)
        titleLabel.textColor = DJDesignTokens.Color.textTertiary
        let valueLabel = UILabel()
        valueLabel.text = value
        valueLabel.font = DJDesignTokens.Font.body(14)
        valueLabel.textColor = DJDesignTokens.Color.textPrimary
        valueLabel.textAlignment = .right
        valueLabel.numberOfLines = 0
        row.addArrangedSubview(titleLabel)
        row.addArrangedSubview(valueLabel)
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        return row
    }

    private func actionButton(
        title: String,
        backgroundColor: UIColor,
        foregroundColor: UIColor,
        selector: Selector
    ) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(foregroundColor, for: .normal)
        button.titleLabel?.font = DJDesignTokens.Font.label(15)
        button.backgroundColor = backgroundColor
        button.layer.cornerRadius = 12
        button.heightAnchor.constraint(equalToConstant: 48).isActive = true
        button.addTarget(self, action: selector, for: .touchUpInside)
        return button
    }

    private func restoreEditDraft() {
        guard let lease = draftAccountLease,
              draftLeaseIsValid(lease) else { return }
        do {
            guard let draft = try draftStore.load(candidateID: item.id.rawValue.uuidString, for: lease) else { return }
            editDraft = draft
            correctionTextView.text = draft.primaryValue
            for (key, value) in draft.facetValues {
                if let kind = OwnerTruthMemoryFacetKind(rawValue: key) { facetTextFields[kind]?.text = value }
            }
            correctionCard.isHidden = false
            if draft.baseProposalVersion != item.candidateVersion || draft.baseContentHash != item.candidateContentHash {
                correctionErrorLabel.text = "候选已有更新，已保留你的编辑。提交前请核对新的变更预览。"
                correctionErrorLabel.isHidden = false
            }
        } catch {
            draftReadFailed = true
            correctionCard.isHidden = false
            correctionErrorLabel.text = "未能读取上次编辑，原草稿仍保留，暂不覆盖。"
            correctionErrorLabel.isHidden = false
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        guard textView === correctionTextView else { return }
        editDraftChanged()
    }

    private var hasLocalChanges: Bool { editDirty || editDraft != nil || draftReadFailed }

    private func draftStillMatches() -> Bool {
        guard let lease = draftAccountLease else { return true }
        guard draftLeaseIsValid(lease) else { return false }
        do {
            return try draftStore.load(candidateID: item.id.rawValue.uuidString, for: lease) == editDraft
        } catch { return false }
    }

    @objc private func editDraftChanged() {
        correctionPreviewGeneration &+= 1
        editDirty = true
        setReviewWriteActionsEnabled(!reviewSubmissionInFlight && !reviewOutcomeUnknown)
        draftSave?.cancel()
        guard correctionTextView.markedTextRange == nil else { return }
        if editDraft == nil { flushDraft(); return }
        let task = DispatchWorkItem { [weak self] in self?.flushDraft() }
        draftSave = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: task)
    }

    @objc private func flushDraft() {
        guard editDirty, correctionTextView.markedTextRange == nil,
              !facetTextFields.values.contains(where: { $0.markedTextRange != nil }) else { return }
        persistEditDraft()
    }

    private func persistEditDraft() {
        guard draftAccountLease != nil else { editDirty = false; return }
        guard !draftReadFailed, let lease = draftAccountLease,
              draftLeaseIsValid(lease) else { return }
        do {
            editDraft = try draftStore.save(candidateID: item.id.rawValue.uuidString,
                baseProposalVersion: editDraft?.baseProposalVersion ?? item.candidateVersion,
                baseContentHash: editDraft?.baseContentHash ?? item.candidateContentHash,
                primaryValue: correctionTextView.text ?? "",
                facetValues: Dictionary(uniqueKeysWithValues: facetTextFields.map { ($0.key.rawValue, $0.value.text ?? "") }),
                expectedEditRevision: editDraft?.editRevision ?? 0, for: lease)
            editDirty = false
            correctionErrorLabel.isHidden = true
        } catch {
            editDirty = true
            correctionErrorLabel.text = "尚未保存，请检查单条是否超过 4000 字，缩短内容或稍后重试。"
            correctionErrorLabel.isHidden = false
        }
    }

    @discardableResult
    private func discardEditDraft() -> Bool {
        guard let lease = draftAccountLease, let draft = editDraft else { return !draftReadFailed }
        do {
            try draftStore.discard(candidateID: item.id.rawValue.uuidString,
                expectedEditRevision: draft.editRevision, for: lease)
            editDraft = nil
            return true
        } catch {
            correctionErrorLabel.text = "未能清理编辑草稿，原内容仍保留。"
            correctionErrorLabel.isHidden = false
            return false
        }
    }

    func reviewDidCommit() {
        guard let lease = draftAccountLease, let submittedDraft, submittedDraft == editDraft,
              !editDirty, draftLeaseIsValid(lease) else { return }
        try? draftStore.discardReviewedLiveDraft(submittedDraft, for: lease)
    }

    @objc private func showCorrectionTapped() {
        correctionCard.isHidden = false
        correctionErrorLabel.isHidden = true
        setReviewWriteActionsEnabled(true)
        correctionTextView.becomeFirstResponder()
        scrollView.scrollRectToVisible(correctionCard.frame.insetBy(dx: 0, dy: -20), animated: true)
    }

    @objc private func cancelCorrectionTapped() {
        guard discardEditDraft() else { return }
        draftSave?.cancel()
        editDirty = false
        setReviewWriteActionsEnabled(!reviewSubmissionInFlight && !reviewOutcomeUnknown)
        correctionPreviewGeneration &+= 1
        correctionTextView.text = item.primaryValue
        if case .available(let facets) = item.facetsState {
            for kind in OwnerTruthMemoryFacetKind.allCases {
                facetTextFields[kind]?.text = facets.values(for: kind)
                    .map(\.value)
                    .joined(separator: "，")
            }
        }
        correctionErrorLabel.isHidden = true
        correctionCard.isHidden = true
        view.endEditing(true)
    }

    @objc private func submitCorrectionTapped() {
        let value = correctionTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            correctionErrorLabel.text = "请填写更正后的\(item.primaryFieldTitle)。"
            correctionErrorLabel.isHidden = false
            return
        }
        view.endEditing(true)
        flushDraft()
        guard !editDirty, !draftReadFailed, draftStillMatches() else {
            correctionErrorLabel.text = "当前编辑未保存或已有新稿，请核对后再提交。"
            correctionErrorLabel.isHidden = false
            return
        }
        let correctedFacetValues: [OwnerTruthMemoryFacetKind: [String]]?
        if case .available(let facets) = item.facetsState {
            let changedValues = OwnerTruthMemoryFacetKind.allCases.compactMap { kind -> (
                OwnerTruthMemoryFacetKind,
                [String]
            )? in
                    let rawValue = facetTextFields[kind]?.text ?? ""
                    let values = rawValue.components(
                        separatedBy: CharacterSet(charactersIn: ",，、\n")
                    ).map {
                        $0.trimmingCharacters(in: .whitespacesAndNewlines)
                    }.filter { !$0.isEmpty }
                    let existing = facets.values(for: kind).map(\.value)
                    guard normalizedFacetValues(values) != normalizedFacetValues(existing) else {
                        return nil
                    }
                    return (kind, values)
                }
            correctedFacetValues = changedValues.isEmpty
                ? nil
                : Dictionary(uniqueKeysWithValues: changedValues)
        } else {
            correctedFacetValues = nil
        }
        guard item.contentSchemaVersion == "owner-truth-v5" else {
            onCorrect?(value, correctedFacetValues, nil)
            return
        }
        guard let onRequestCorrectionPreview else {
            correctionErrorLabel.text = "暂时无法生成更正方案，请返回后重新载入。"
            correctionErrorLabel.isHidden = false
            return
        }
        correctionErrorLabel.text = "正在生成更正后的正式记忆差异…"
        correctionErrorLabel.textColor = DJDesignTokens.Color.textTertiary
        correctionErrorLabel.isHidden = false
        correctionPreviewGeneration &+= 1
        let previewGeneration = correctionPreviewGeneration
        onRequestCorrectionPreview(value, correctedFacetValues) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, previewGeneration == self.correctionPreviewGeneration else { return }
                switch result {
                case .success(let verifiedPreview):
                    let proposal = verifiedPreview.proposal
                    guard proposal.reviewability == .reviewable else {
                        self.correctionErrorLabel.textColor = .systemRed
                        self.correctionErrorLabel.text = "变更预览不完整，请重新载入后再确认。"
                        self.correctionErrorLabel.isHidden = false
                        return
                    }
                    self.correctionErrorLabel.isHidden = true
                    self.presentCorrectionPreview(
                        verifiedPreview,
                        correctedValue: value,
                        correctedFacetValues: correctedFacetValues
                    )
                case .failure:
                    self.correctionErrorLabel.textColor = .systemRed
                    self.correctionErrorLabel.text = "更正方案未生成，未写入任何正式记忆。请重新载入后再试。"
                    self.correctionErrorLabel.isHidden = false
                }
            }
        }
    }

    private func normalizedFacetValues(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        return values.compactMap { rawValue in
            let normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = normalized.folding(
                options: [.caseInsensitive, .widthInsensitive],
                locale: .current
            ).lowercased()
            guard !normalized.isEmpty, seen.insert(key).inserted else { return nil }
            return key
        }
    }

    private func presentCorrectionPreview(
        _ verifiedPreview: OwnerTruthVerifiedCorrectionPreview,
        correctedValue: String,
        correctedFacetValues: [OwnerTruthMemoryFacetKind: [String]]?
    ) {
        let generation = correctionPreviewGeneration
        let reviewed = editDraft
        presentCorrectionPreviewForUIQA(
            verifiedPreview.proposal,
            onConfirm: { [weak self] in
                guard let self, self.correctionPreviewGeneration == generation,
                      self.editDraft == reviewed, !self.editDirty, self.draftStillMatches() else { return }
                self.onCorrect?(correctedValue, correctedFacetValues, verifiedPreview)
            }
        )
    }

    private func presentCorrectionPreviewForUIQA(
        _ proposal: OwnerTruthCandidateChangeSetProposal,
        onConfirm: (() -> Void)?
    ) {
        let message = correctionPreviewMessage(proposal)
        let previewController = OwnerTruthReviewPreviewViewController(
            title: "核对更正方案",
            statusText: "请完整核对以下变化，确认后才会写入正式记忆。",
            previewText: message,
            isReviewable: proposal.reviewability == .reviewable,
            returnTitle: "继续编辑",
            confirmTitle: "确认写入",
            accessibilityPrefix: "owner-truth-correction",
            onConfirm: onConfirm ?? {}
        )
        #if UI_QA_SIMULATOR && targetEnvironment(simulator)
        present(previewController, animated: true) { [weak self] in
            self?.onCorrectionPreviewRenderedForUIQA?(proposal, message)
        }
        #else
        present(previewController, animated: true)
        #endif
    }

    private func correctionPreviewMessage(
        _ proposal: OwnerTruthCandidateChangeSetProposal
    ) -> String {
        var lines: [String] = []
        for operation in proposal.operations {
            lines.append(operationTitleText(operation.operationKind))
            lines.append(operationTargetText(operation))
            lines.append(operationBeforeText(operation, summary: factSummary(operation.factDiff.before)))
            lines.append(operationAfterText(operation, summary: factSummary(operation.factDiff.after)))
            lines.append(contentsOf: operation.factDiff.changedFields.flatMap(ownerTruthStructuredFieldDiffTexts))

        }
        if !proposal.dependencies.isEmpty {
            lines.append("本次包含前后依赖，系统会按方案整体校验。")
        }
        return lines.joined(separator: "\n")
    }

    @objc private func acceptTapped() {
        guard !hasLocalChanges else { return }
        presentConfirmation(
            title: "确认纳入正式记忆",
            message: "确认后会保存到正式记忆。",
            actionTitle: "确认"
        ) { [weak self] in self?.onAccept?() }
    }

    @objc private func rejectTapped() {
        guard !hasLocalChanges else { return }
        presentConfirmation(
            title: "拒绝候选记忆",
            message: "拒绝结果会保留在审核记录中，但不会进入正式记忆或回响。",
            actionTitle: "拒绝",
            actionStyle: .destructive
        ) { [weak self] in self?.onReject?() }
    }

    private func presentConfirmation(
        title: String,
        message: String,
        actionTitle: String,
        actionStyle: UIAlertAction.Style = .default,
        completion: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: actionTitle, style: actionStyle) { _ in completion() })
        present(alert, animated: true)
    }

    private func memoryKindText(_ value: OwnerTruthMemoryKind) -> String {
        switch value {
        case .experience: return "经历"
        case .knowledge: return "知识"
        case .emotion: return "感受"
        }
    }

    private func perspectiveText(_ value: OwnerTruthPerspectiveType) -> String {
        switch value {
        case .firstPerson: return "本人视角"
        case .reported: return "转述"
        case .inferred: return "推断"
        }
    }

    private func epistemicText(_ value: OwnerTruthEpistemicStatus) -> String {
        switch value {
        case .observed: return "亲历或观察"
        case .recalled: return "本人回忆"
        case .reported: return "他人转述"
        case .inferred: return "系统推断"
        case .uncertain: return "尚不确定"
        }
    }

    private func sensitivityText(_ value: OwnerTruthSensitivityLevel) -> String {
        switch value {
        case .standard: return "标准"
        case .sensitive: return "敏感"
        case .restricted: return "严格受限"
        }
    }
}

private final class OwnerTruthCandidateInboxCell: UITableViewCell {
    static let reuseIdentifier = "OwnerTruthCandidateInboxCell"

    private let cardView = UIView()
    private let summaryLabel = UILabel()
    private let metadataLabel = UILabel()
    private let evidenceLabel = UILabel()
    private let reviewBadgeLabel = PaddingLabel(horizontalInset: 8, verticalInset: 4)
    private let chevronImageView = UIImageView(image: UIImage(systemName: "chevron.right"))

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.backgroundColor = DJDesignTokens.Color.surface
        cardView.layer.cornerRadius = 18
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DJDesignTokens.Color.textTertiary.withAlphaComponent(0.16).cgColor

        summaryLabel.font = DJDesignTokens.Font.body(16)
        summaryLabel.textColor = DJDesignTokens.Color.textPrimary
        summaryLabel.numberOfLines = 3

        metadataLabel.font = DJDesignTokens.Font.label(12)
        metadataLabel.textColor = DJDesignTokens.Color.textSecondary
        metadataLabel.numberOfLines = 2

        evidenceLabel.font = DJDesignTokens.Font.label(12)
        evidenceLabel.textColor = DJDesignTokens.Color.textTertiary

        reviewBadgeLabel.font = DJDesignTokens.Font.label(11)
        reviewBadgeLabel.textColor = DJDesignTokens.Color.accentDeep
        reviewBadgeLabel.backgroundColor = DJDesignTokens.Color.accent.withAlphaComponent(0.16)
        reviewBadgeLabel.layer.cornerRadius = 10
        reviewBadgeLabel.layer.masksToBounds = true

        chevronImageView.tintColor = DJDesignTokens.Color.textTertiary
        chevronImageView.contentMode = .scaleAspectFit

        contentView.addSubview(cardView)
        [summaryLabel, metadataLabel, evidenceLabel, reviewBadgeLabel, chevronImageView].forEach {
            cardView.addSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        cardView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),

            reviewBadgeLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),
            reviewBadgeLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),

            summaryLabel.topAnchor.constraint(equalTo: reviewBadgeLabel.bottomAnchor, constant: 10),
            summaryLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            summaryLabel.trailingAnchor.constraint(equalTo: chevronImageView.leadingAnchor, constant: -12),

            metadataLabel.topAnchor.constraint(equalTo: summaryLabel.bottomAnchor, constant: 8),
            metadataLabel.leadingAnchor.constraint(equalTo: summaryLabel.leadingAnchor),
            metadataLabel.trailingAnchor.constraint(equalTo: summaryLabel.trailingAnchor),

            evidenceLabel.topAnchor.constraint(equalTo: metadataLabel.bottomAnchor, constant: 6),
            evidenceLabel.leadingAnchor.constraint(equalTo: summaryLabel.leadingAnchor),
            evidenceLabel.trailingAnchor.constraint(equalTo: summaryLabel.trailingAnchor),
            evidenceLabel.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16),

            chevronImageView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            chevronImageView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            chevronImageView.widthAnchor.constraint(equalToConstant: 12),
            chevronImageView.heightAnchor.constraint(equalToConstant: 18),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ item: OwnerTruthCandidateInboxItemViewState) {
        summaryLabel.text = item.proposalPreview
        metadataLabel.text = OwnerTruthMemoryDisplay.timestamp(item.createdAt, prefix: "整理于")
        metadataLabel.isHidden = item.createdAt == nil
        evidenceLabel.text = nil
        evidenceLabel.isHidden = true
        reviewBadgeLabel.text = "待确认"
        accessibilityIdentifier = "owner-truth-candidate-inbox-item"
        accessibilityLabel = [item.proposalPreview, metadataLabel.text].compactMap { $0 }.joined(separator: "，")

    }

    private func memoryKindText(_ value: OwnerTruthMemoryKind) -> String {
        switch value {
        case .experience: return "经历"
        case .knowledge: return "知识"
        case .emotion: return "感受"
        }
    }

    private func perspectiveText(_ value: OwnerTruthPerspectiveType) -> String {
        switch value {
        case .firstPerson: return "本人视角"
        case .reported: return "转述"
        case .inferred: return "推断"
        }
    }

    private func epistemicText(_ value: OwnerTruthEpistemicStatus) -> String {
        switch value {
        case .observed: return "观察"
        case .recalled: return "回忆"
        case .reported: return "转述"
        case .inferred: return "推断"
        case .uncertain: return "待核实"
        }
    }

    private func sensitivityText(_ value: OwnerTruthSensitivityLevel) -> String {
        switch value {
        case .standard: return "普通敏感度"
        case .sensitive: return "敏感内容"
        case .restricted: return "受限内容"
        }
    }
}

/// Owner-scoped audit surface for terminal Candidate decisions. Rejected
/// candidates remain visible here but never become a MemoryVersion.
final class OwnerTruthCandidateReviewHistoryViewController: UIViewController {
    private let accountLease: AccountLease
    private let candidateClient: OwnerTruthCandidateReviewClient
    private let accountLeaseRuntime: AccountLeaseRuntimePort
    private let qaGateEnabled: () -> Bool
    private let useCase: OwnerTruthCandidateReviewHistoryUseCase
    private let headerStack = UIStackView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statusLabel = UILabel()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let emptyStateLabel = UILabel()
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )
    private var renderedState = OwnerTruthCandidateReviewHistoryViewState.idle
    var onViewStateRendered: ((OwnerTruthCandidateReviewHistoryViewState) -> Void)?
    var onMemoryVersionHistoryViewStateRenderedForUIQA: ((OwnerTruthMemoryVersionHistoryViewState) -> Void)?

    init(
        accountLease: AccountLease,
        client: OwnerTruthCandidateReviewClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        qaGateEnabled: @escaping () -> Bool = { OwnerTruthCandidateReviewQAGate.isEnabled }
    ) {
        self.accountLease = accountLease
        self.candidateClient = client
        self.accountLeaseRuntime = accountLeaseRuntime
        self.qaGateEnabled = qaGateEnabled
        self.useCase = OwnerTruthCandidateReviewHistoryUseCase(
            accountLease: accountLease,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "审核记录"
        view.backgroundColor = DJDesignTokens.Color.background
        refreshButton.accessibilityIdentifier = "owner-truth-candidate-review-history-refresh"
        navigationItem.rightBarButtonItem = refreshButton
        configureHeader()
        configureTableView()
        useCase.onViewStateChange = { [weak self] state in
            if Thread.isMainThread {
                self?.render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
        render(useCase.viewState)
        useCase.refresh()
    }

    private func configureHeader() {
        headerStack.axis = .vertical
        headerStack.alignment = .fill
        headerStack.spacing = 6
        headerStack.isLayoutMarginsRelativeArrangement = true
        headerStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 18,
            leading: DJDesignTokens.Spacing.page,
            bottom: 14,
            trailing: DJDesignTokens.Spacing.page
        )

        titleLabel.text = "已审核记忆"
        titleLabel.font = DJDesignTokens.Font.title(24)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary

        subtitleLabel.text = "确认、更正和拒绝结果都会保留；只有已形成正式记忆的内容可用于回顾与回响。"
        subtitleLabel.font = DJDesignTokens.Font.body(14)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        statusLabel.font = DJDesignTokens.Font.label(12)
        statusLabel.textColor = DJDesignTokens.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-candidate-review-history-status"

        [titleLabel, subtitleLabel, statusLabel].forEach(headerStack.addArrangedSubview)
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.alwaysBounceVertical = true
        tableView.showsVerticalScrollIndicator = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(
            OwnerTruthCandidateReviewHistoryCell.self,
            forCellReuseIdentifier: OwnerTruthCandidateReviewHistoryCell.reuseIdentifier
        )
        tableView.accessibilityIdentifier = "owner-truth-candidate-review-history-list"

        emptyStateLabel.font = DJDesignTokens.Font.body(15)
        emptyStateLabel.textColor = DJDesignTokens.Color.textTertiary
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0
        emptyStateLabel.isHidden = true
        emptyStateLabel.accessibilityIdentifier = "owner-truth-candidate-review-history-empty"
        tableView.backgroundView = emptyStateLabel

        view.addSubview(headerStack)
        view.addSubview(tableView)
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: headerStack.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func render(_ state: OwnerTruthCandidateReviewHistoryViewState) {
        renderedState = state
        refreshButton.isEnabled = state.phase != .loading
        switch state.phase {
        case .idle:
            statusLabel.text = "准备读取审核记录"
            emptyStateLabel.text = nil
        case .unavailable:
            statusLabel.text = "当前账号暂不可查看审核记录"
            emptyStateLabel.text = "账号或权限已变化，请重新进入。"
        case .loading:
            statusLabel.text = "正在读取审核记录"
            emptyStateLabel.text = nil
        case .ready:
            statusLabel.text = "共保留 \(state.items.count) 条审核记录"
            emptyStateLabel.text = nil
        case .empty:
            statusLabel.text = "暂无审核记录"
            emptyStateLabel.text = "确认、更正或拒绝候选记忆后，结果会保留在这里。"
        case .failed:
            statusLabel.text = "审核记录加载失败"
            emptyStateLabel.text = state.items.isEmpty
                ? "暂时无法读取审核记录，请点右上角重新载入。"
                : nil
        }
        statusLabel.accessibilityLabel = statusLabel.text
        emptyStateLabel.isHidden = emptyStateLabel.text == nil
        tableView.reloadData()
        onViewStateRendered?(state)
    }

    @objc private func refreshTapped() {
        useCase.refresh()
    }

    func runUIQAOpenFirstMemoryVersionHistory() {
        guard let index = renderedState.items.firstIndex(where: { $0.memoryID != nil }) else {
            return
        }
        openMemoryVersionHistory(at: IndexPath(row: index, section: 0), animated: false)
    }

    private func openMemoryVersionHistory(at indexPath: IndexPath, animated: Bool) {
        guard renderedState.items.indices.contains(indexPath.row),
              let memoryID = renderedState.items[indexPath.row].memoryID else {
            return
        }
        let controller = OwnerTruthMemoryVersionHistoryViewController(
            accountLease: accountLease,
            memoryID: memoryID,
            client: candidateClient,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        controller.onViewStateRendered = { [weak self] state in
            self?.onMemoryVersionHistoryViewStateRenderedForUIQA?(state)
        }
        navigationController?.pushViewController(controller, animated: animated)
    }
}

extension OwnerTruthCandidateReviewHistoryViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        renderedState.items.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OwnerTruthCandidateReviewHistoryCell.reuseIdentifier,
            for: indexPath
        ) as! OwnerTruthCandidateReviewHistoryCell
        cell.configure(renderedState.items[indexPath.row])
        return cell
    }
}

extension OwnerTruthCandidateReviewHistoryViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        openMemoryVersionHistory(at: indexPath, animated: true)
    }
}

private final class OwnerTruthCandidateReviewHistoryCell: UITableViewCell {
    static let reuseIdentifier = "OwnerTruthCandidateReviewHistoryCell"
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }()

    private let cardView = UIView()
    private let decisionLabel = PaddingLabel(horizontalInset: 8, verticalInset: 4)
    private let summaryLabel = UILabel()
    private let memoryStatusLabel = UILabel()
    private let metadataLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.backgroundColor = DJDesignTokens.Color.surface
        cardView.layer.cornerRadius = 18
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DJDesignTokens.Color.textTertiary.withAlphaComponent(0.16).cgColor

        decisionLabel.font = DJDesignTokens.Font.label(11)
        decisionLabel.layer.cornerRadius = 10
        decisionLabel.layer.masksToBounds = true

        summaryLabel.font = DJDesignTokens.Font.body(16)
        summaryLabel.textColor = DJDesignTokens.Color.textPrimary
        summaryLabel.numberOfLines = 3

        memoryStatusLabel.font = DJDesignTokens.Font.label(13)
        memoryStatusLabel.numberOfLines = 2

        metadataLabel.font = DJDesignTokens.Font.label(12)
        metadataLabel.textColor = DJDesignTokens.Color.textTertiary
        metadataLabel.numberOfLines = 2

        contentView.addSubview(cardView)
        [decisionLabel, summaryLabel, memoryStatusLabel, metadataLabel].forEach {
            cardView.addSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        cardView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),

            decisionLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),
            decisionLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            decisionLabel.trailingAnchor.constraint(lessThanOrEqualTo: cardView.trailingAnchor, constant: -16),

            summaryLabel.topAnchor.constraint(equalTo: decisionLabel.bottomAnchor, constant: 10),
            summaryLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            summaryLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),

            memoryStatusLabel.topAnchor.constraint(equalTo: summaryLabel.bottomAnchor, constant: 8),
            memoryStatusLabel.leadingAnchor.constraint(equalTo: summaryLabel.leadingAnchor),
            memoryStatusLabel.trailingAnchor.constraint(equalTo: summaryLabel.trailingAnchor),

            metadataLabel.topAnchor.constraint(equalTo: memoryStatusLabel.bottomAnchor, constant: 6),
            metadataLabel.leadingAnchor.constraint(equalTo: summaryLabel.leadingAnchor),
            metadataLabel.trailingAnchor.constraint(equalTo: summaryLabel.trailingAnchor),
            metadataLabel.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ item: OwnerTruthCandidateReviewHistoryItemViewState) {
        let decision = decisionText(item.decision)
        let activation = memoryActivationText(item.memoryActivationStatus)
        decisionLabel.text = decision
        decisionLabel.textColor = item.decision == .rejected || item.decision == .invalidated
            ? DJDesignTokens.Color.danger
            : DJDesignTokens.Color.accentDeep
        decisionLabel.backgroundColor = decisionLabel.textColor.withAlphaComponent(0.12)
        summaryLabel.text = item.proposalPreview
        memoryStatusLabel.text = activation
        memoryStatusLabel.textColor = item.memoryActivationStatus == .notApplicable
            ? DJDesignTokens.Color.textSecondary
            : DJDesignTokens.Color.accentDeep
        metadataLabel.text = "\(memoryKindText(item.memoryKind)) · \(sensitivityText(item.sensitivity)) · 来源 \(item.sourceCount) 条\n\(Self.dateFormatter.string(from: item.decidedAt))"
        selectionStyle = item.memoryID == nil ? .none : .default
        accessoryType = item.memoryID == nil ? .none : .disclosureIndicator
        accessibilityIdentifier = "owner-truth-candidate-review-history-item"
        accessibilityLabel = "\(decision)，\(item.proposalPreview)，\(activation)\(item.memoryID == nil ? "" : "，可查看版本历史")"
    }

    private func decisionText(_ decision: OwnerTruthCandidateDecision) -> String {
        switch decision {
        case .accepted: return "已确认"
        case .corrected: return "已更正"
        case .rejected: return "已拒绝"
        case .invalidated: return "已失效"
        case .pending: return "待确认"
        }
    }

    private func memoryActivationText(
        _ status: OwnerTruthCandidateMemoryActivationStatus
    ) -> String {
        switch status {
        case .current: return "已形成正式记忆"
        case .deduplicated: return "已合并到已有正式记忆"
        case .superseded: return "正式记忆已有新版本"
        case .pending: return "等待形成正式记忆"
        case .notApplicable: return "未写入正式记忆"
        }
    }

    private func memoryKindText(_ value: OwnerTruthMemoryKind) -> String {
        switch value {
        case .experience: return "经历"
        case .knowledge: return "知识"
        case .emotion: return "感受"
        }
    }

    private func sensitivityText(_ value: OwnerTruthSensitivityLevel) -> String {
        switch value {
        case .standard: return "普通敏感度"
        case .sensitive: return "敏感内容"
        case .restricted: return "受限内容"
        }
    }
}

final class OwnerTruthMemoryVersionHistoryViewController: UIViewController {
    private let useCase: OwnerTruthMemoryVersionHistoryUseCase
    private let headerStack = UIStackView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statusLabel = UILabel()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )
    private var renderedState = OwnerTruthMemoryVersionHistoryViewState.idle
    var onViewStateRendered: ((OwnerTruthMemoryVersionHistoryViewState) -> Void)?

    init(
        accountLease: AccountLease,
        memoryID: OwnerTruthRecordID,
        client: OwnerTruthCandidateReviewClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        qaGateEnabled: @escaping () -> Bool = { OwnerTruthCandidateReviewQAGate.isEnabled }
    ) {
        self.useCase = OwnerTruthMemoryVersionHistoryUseCase(
            accountLease: accountLease,
            memoryID: memoryID,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "版本记录"
        view.backgroundColor = DJDesignTokens.Color.background
        refreshButton.accessibilityIdentifier = "owner-truth-memory-version-history-refresh"
        navigationItem.rightBarButtonItem = refreshButton
        configureHeader()
        configureTableView()
        useCase.onViewStateChange = { [weak self] state in
            if Thread.isMainThread {
                self?.render(state)
            } else {
                DispatchQueue.main.async { [weak self] in self?.render(state) }
            }
        }
        render(useCase.viewState)
        useCase.refresh()
    }

    private func configureHeader() {
        headerStack.axis = .vertical
        headerStack.spacing = 6
        headerStack.isLayoutMarginsRelativeArrangement = true
        headerStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 18,
            leading: DJDesignTokens.Spacing.page,
            bottom: 14,
            trailing: DJDesignTokens.Spacing.page
        )

        titleLabel.text = "正式记忆版本"
        titleLabel.font = DJDesignTokens.Font.title(24)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary

        subtitleLabel.text = "当前版本用于回顾与回响；历史版本只保留更正轨迹，不会再次进入上下文。"
        subtitleLabel.font = DJDesignTokens.Font.body(14)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        statusLabel.font = DJDesignTokens.Font.label(12)
        statusLabel.textColor = DJDesignTokens.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-memory-version-history-status"

        [titleLabel, subtitleLabel, statusLabel].forEach(headerStack.addArrangedSubview)
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.alwaysBounceVertical = true
        tableView.showsVerticalScrollIndicator = false
        tableView.dataSource = self
        tableView.register(
            OwnerTruthMemoryVersionHistoryCell.self,
            forCellReuseIdentifier: OwnerTruthMemoryVersionHistoryCell.reuseIdentifier
        )
        tableView.accessibilityIdentifier = "owner-truth-memory-version-history-list"

        view.addSubview(headerStack)
        view.addSubview(tableView)
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: headerStack.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func render(_ state: OwnerTruthMemoryVersionHistoryViewState) {
        renderedState = state
        refreshButton.isEnabled = state.phase != .loading
        switch state.phase {
        case .idle:
            statusLabel.text = "准备读取版本记录"
        case .unavailable:
            statusLabel.text = "当前账号暂不可查看版本记录"
        case .loading:
            statusLabel.text = "正在读取版本记录"
        case .ready:
            statusLabel.text = "共 \(state.items.count) 个版本"
        case .failed:
            statusLabel.text = "版本记录加载失败，请稍后重试"
        }
        statusLabel.accessibilityLabel = statusLabel.text
        tableView.reloadData()
        onViewStateRendered?(state)
    }

    @objc private func refreshTapped() {
        useCase.refresh()
    }
}

extension OwnerTruthMemoryVersionHistoryViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        renderedState.items.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OwnerTruthMemoryVersionHistoryCell.reuseIdentifier,
            for: indexPath
        ) as! OwnerTruthMemoryVersionHistoryCell
        cell.configure(renderedState.items[indexPath.row])
        return cell
    }
}

private final class OwnerTruthMemoryVersionHistoryCell: UITableViewCell {
    static let reuseIdentifier = "OwnerTruthMemoryVersionHistoryCell"
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }()

    private let cardView = UIView()
    private let stateLabel = PaddingLabel(horizontalInset: 8, verticalInset: 4)
    private let summaryLabel = UILabel()
    private let facetsLabel = UILabel()
    private let metadataLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardView.backgroundColor = DJDesignTokens.Color.surface
        cardView.layer.cornerRadius = 18
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DJDesignTokens.Color.textTertiary.withAlphaComponent(0.16).cgColor

        stateLabel.font = DJDesignTokens.Font.label(11)
        stateLabel.layer.cornerRadius = 10
        stateLabel.layer.masksToBounds = true

        summaryLabel.font = DJDesignTokens.Font.body(16)
        summaryLabel.textColor = DJDesignTokens.Color.textPrimary
        summaryLabel.numberOfLines = 0

        facetsLabel.font = DJDesignTokens.Font.label(12)
        facetsLabel.textColor = DJDesignTokens.Color.textSecondary
        facetsLabel.numberOfLines = 0

        metadataLabel.font = DJDesignTokens.Font.label(12)
        metadataLabel.textColor = DJDesignTokens.Color.textTertiary
        metadataLabel.numberOfLines = 2

        contentView.addSubview(cardView)
        [stateLabel, summaryLabel, facetsLabel, metadataLabel].forEach {
            cardView.addSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        cardView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DJDesignTokens.Spacing.page),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DJDesignTokens.Spacing.page),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),

            stateLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 14),
            stateLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),

            summaryLabel.topAnchor.constraint(equalTo: stateLabel.bottomAnchor, constant: 10),
            summaryLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            summaryLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),

            facetsLabel.topAnchor.constraint(equalTo: summaryLabel.bottomAnchor, constant: 8),
            facetsLabel.leadingAnchor.constraint(equalTo: summaryLabel.leadingAnchor),
            facetsLabel.trailingAnchor.constraint(equalTo: summaryLabel.trailingAnchor),

            metadataLabel.topAnchor.constraint(equalTo: facetsLabel.bottomAnchor, constant: 8),
            metadataLabel.leadingAnchor.constraint(equalTo: summaryLabel.leadingAnchor),
            metadataLabel.trailingAnchor.constraint(equalTo: summaryLabel.trailingAnchor),
            metadataLabel.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ item: OwnerTruthMemoryVersionHistoryItemViewState) {
        let isCurrent = item.status == .current
        stateLabel.text = isCurrent ? "当前版本" : "历史版本"
        stateLabel.textColor = isCurrent
            ? DJDesignTokens.Color.accentDeep
            : DJDesignTokens.Color.textSecondary
        stateLabel.backgroundColor = stateLabel.textColor.withAlphaComponent(0.12)
        summaryLabel.text = item.summary
        facetsLabel.text = Self.facetsText(item.facetsState)
        let decision = item.decision == .corrected ? "本人更正" : "本人确认"
        metadataLabel.text = "第 \(item.versionNumber) 版 · \(decision) · 来源 \(item.sourceCount) 条\n\(Self.dateFormatter.string(from: item.createdAt))"
        accessibilityIdentifier = "owner-truth-memory-version-history-item"
        accessibilityLabel = "\(stateLabel.text ?? "版本")，第 \(item.versionNumber) 版，\(item.summary)"
    }

    private static func facetsText(_ state: OwnerTruthMemoryFacetsState) -> String {
        switch state {
        case .available(let facets):
            let groups = OwnerTruthMemoryFacetKind.allCases.compactMap { kind -> String? in
                let values = facets.values(for: kind).map(\.value)
                guard !values.isEmpty else { return nil }
                return "\(kind.title)：\(values.joined(separator: "、"))"
            }
            return groups.isEmpty ? "结构化线索：暂无" : groups.joined(separator: " · ")
        case .legacyNotAvailable:
            return "结构化线索：旧版本未包含"
        case .invalid:
            return "结构化线索：数据不完整"
        case .unsupportedSchema:
            return "结构化线索：当前版本暂不支持"
        }
    }
}

/// QA-only review surface for the M0-A interview lane.  It intentionally uses
/// a separate use case and client contract from the generic Candidate Inbox:
/// its terminal actions only consume interview DecisionReceipts and never
/// create a MemoryVersion.
final class OwnerTruthInterviewCandidateReviewViewController: UIViewController {
    private let accountLease: AccountLease
    private let useCase: OwnerTruthInterviewCandidateReviewUseCase
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let headerStack = UIStackView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statusLabel = UILabel()
    private let emptyStateLabel = UILabel()
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )

    private var renderedState: OwnerTruthInterviewCandidateReviewViewState = .idle
    var onViewStateRendered: ((OwnerTruthInterviewCandidateReviewViewState) -> Void)?

    init(
        accountLease: AccountLease,
        reviewBatchID: OwnerTruthRecordID,
        client: OwnerTruthInterviewCandidateReviewClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        qaGateEnabled: @escaping () -> Bool = { OwnerTruthCandidateReviewQAGate.isEnabled }
    ) {
        self.accountLease = accountLease
        self.useCase = OwnerTruthInterviewCandidateReviewUseCase(
            accountLease: accountLease,
            reviewBatchID: reviewBatchID,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "访谈候选审核"
        view.backgroundColor = DJDesignTokens.Color.background
        navigationItem.rightBarButtonItem = refreshButton
        refreshButton.accessibilityIdentifier = "owner-truth-interview-candidate-review-refresh"
        configureHeader()
        configureTableView()
        configureUseCase()
        render(useCase.viewState)
        useCase.send(.refresh)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
    }

    private func configureHeader() {
        headerStack.axis = .vertical
        headerStack.alignment = .fill
        headerStack.spacing = 6
        headerStack.isLayoutMarginsRelativeArrangement = true
        headerStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 18,
            leading: DJDesignTokens.Spacing.page,
            bottom: 10,
            trailing: DJDesignTokens.Spacing.page
        )

        titleLabel.text = "访谈后的待确认线索"
        titleLabel.font = DJDesignTokens.Font.title(23)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary

        subtitleLabel.text = "仅用于受控 QA 审核；操作只生成审核回执，不会写入记忆版本或公开档案。"
        subtitleLabel.font = DJDesignTokens.Font.body(14)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        statusLabel.font = DJDesignTokens.Font.label(12)
        statusLabel.textColor = DJDesignTokens.Color.textSecondary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-interview-candidate-review-status"

        [titleLabel, subtitleLabel, statusLabel].forEach(headerStack.addArrangedSubview)
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .singleLine
        tableView.separatorColor = DJDesignTokens.Color.divider.withAlphaComponent(0.55)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(
            OwnerTruthInterviewCandidateReviewCell.self,
            forCellReuseIdentifier: OwnerTruthInterviewCandidateReviewCell.reuseIdentifier
        )
        tableView.accessibilityIdentifier = "owner-truth-interview-candidate-review-list"

        emptyStateLabel.font = DJDesignTokens.Font.body(15)
        emptyStateLabel.textColor = DJDesignTokens.Color.textTertiary
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.numberOfLines = 0
        emptyStateLabel.isHidden = true
        emptyStateLabel.accessibilityIdentifier = "owner-truth-interview-candidate-review-empty"
        tableView.backgroundView = emptyStateLabel

        view.addSubview(headerStack)
        view.addSubview(tableView)
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: headerStack.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthInterviewCandidateReviewViewState) {
        renderedState = state
        let isSubmitting = state.phase == .submitting
        tableView.isUserInteractionEnabled = !isSubmitting
        refreshButton.isEnabled = !isSubmitting
        statusLabel.text = statusText(for: state)
        statusLabel.accessibilityLabel = statusLabel.text
        emptyStateLabel.text = emptyText(for: state)
        emptyStateLabel.isHidden = emptyStateLabel.text == nil
        tableView.reloadData()
        onViewStateRendered?(state)
    }

    private func statusText(for state: OwnerTruthInterviewCandidateReviewViewState) -> String {
        switch state.phase {
        case .idle:
            return "准备读取访谈候选"
        case .unavailable:
            return noticeText(state.notice) ?? "审核入口暂不可用"
        case .loading:
            return "正在读取待确认访谈线索"
        case .ready:
            return "普通候选 \(state.batchItems.count) 条 · 需要逐条确认 \(state.singleItems.count) 条"
        case .submitting:
            return "正在提交审核回执"
        case .empty:
            return noticeText(state.notice) ?? "当前批次没有待确认线索"
        case .failed:
            return noticeText(state.notice) ?? "读取或提交失败，可重新载入"
        }
    }

    private func emptyText(for state: OwnerTruthInterviewCandidateReviewViewState) -> String? {
        guard state.batchItems.isEmpty, state.singleItems.isEmpty else { return nil }
        switch state.phase {
        case .empty:
            return "当前没有需要确认的访谈线索。"
        case .unavailable:
            return "审核入口仅在受控 QA 环境可用。"
        case .failed:
            return "暂时无法读取访谈线索，请点右上角重新载入。"
        default:
            return nil
        }
    }

    private func noticeText(_ notice: OwnerTruthInterviewCandidateReviewNotice?) -> String? {
        guard let notice else { return nil }
        switch notice {
        case .qaOnlyDisabled:
            return "审核入口仅在受控 QA 环境可用"
        case .accountUnavailable, .staleAccountLease:
            return "账号已变化，请重新进入审核入口"
        case .invalidVault:
            return "当前档案空间不可用于访谈审核"
        case .invalidSelection, .candidateUnavailable:
            return "候选状态已变化，请重新载入"
        case .correctionRequired:
            return "请填写更正后的线索描述"
        case .reviewResultMismatch:
            return "审核回执不匹配，未更新候选状态"
        case .requestFailed:
            return "读取或提交失败，可重新载入后重试"
        case .batchAccepted:
            return "已确认所选普通线索；未创建记忆版本"
        case .singleAccepted:
            return "已确认该线索；未创建记忆版本"
        case .singleCorrected:
            return "已记录更正审核回执；未创建记忆版本"
        case .singleRejected:
            return "已拒绝该线索；未创建记忆版本"
        }
    }

    private func item(at indexPath: IndexPath) -> OwnerTruthInterviewCandidateReviewItemViewState? {
        let sections = visibleSections
        guard sections.indices.contains(indexPath.section),
              sections[indexPath.section].items.indices.contains(indexPath.row) else {
            return nil
        }
        return sections[indexPath.section].items[indexPath.row]
    }

    private var visibleSections: [(title: String, items: [OwnerTruthInterviewCandidateReviewItemViewState])] {
        var sections: [(String, [OwnerTruthInterviewCandidateReviewItemViewState])] = []
        if !renderedState.batchItems.isEmpty {
            sections.append(("可批量确认", renderedState.batchItems))
        }
        if !renderedState.singleItems.isEmpty {
            sections.append(("需要逐条确认", renderedState.singleItems))
        }
        return sections
    }

    @objc private func refreshTapped() {
        useCase.send(.refresh)
    }

    private func showActions(
        for item: OwnerTruthInterviewCandidateReviewItemViewState,
        sourceView: UIView
    ) {
        switch item.reviewPath {
        case .batch:
            let alert = UIAlertController(
                title: "确认普通线索",
                message: "这会将本条加入当前批量审核回执；不会生成记忆版本。",
                preferredStyle: .actionSheet
            )
            alert.addAction(UIAlertAction(title: "确认本条", style: .default) { [weak self] _ in
                self?.useCase.send(.acceptBatch(candidateIDs: [item.id]))
            })
            alert.addAction(UIAlertAction(title: "取消", style: .cancel))
            if let popover = alert.popoverPresentationController {
                popover.sourceView = sourceView
                popover.sourceRect = sourceView.bounds
            }
            present(alert, animated: true)
        case .single:
            let alert = UIAlertController(
                title: "逐条审核线索",
                message: "敏感或需要明确确认的线索必须单独审核；不会生成记忆版本。",
                preferredStyle: .actionSheet
            )
            alert.addAction(UIAlertAction(title: "确认", style: .default) { [weak self] _ in
                self?.useCase.send(.acceptSingle(candidateID: item.id))
            })
            if item.supportsCorrection {
                alert.addAction(UIAlertAction(title: "更正后确认", style: .default) { [weak self] _ in
                    self?.presentCorrectionAlert(for: item)
                })
            }
            alert.addAction(UIAlertAction(title: "拒绝", style: .destructive) { [weak self] _ in
                self?.useCase.send(.rejectSingle(candidateID: item.id))
            })
            alert.addAction(UIAlertAction(title: "取消", style: .cancel))
            if let popover = alert.popoverPresentationController {
                popover.sourceView = sourceView
                popover.sourceRect = sourceView.bounds
            }
            present(alert, animated: true)
        }
    }

    private func presentCorrectionAlert(for item: OwnerTruthInterviewCandidateReviewItemViewState) {
        let alert = UIAlertController(
            title: "更正访谈线索",
            message: "更正内容只随审核回执保存，仍不会创建记忆版本。",
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.text = item.proposalPreview
            textField.clearButtonMode = .whileEditing
            textField.accessibilityIdentifier = "owner-truth-interview-candidate-review-correction-input"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "提交更正", style: .default) { [weak self, weak alert] _ in
            self?.useCase.send(.correctSingle(
                candidateID: item.id,
                correctedSummary: alert?.textFields?.first?.text ?? ""
            ))
        })
        present(alert, animated: true)
    }

    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    func runUIQAAcceptFirstBatchCandidate() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled,
              let candidateID = renderedState.batchItems.first?.id else {
            return
        }
        useCase.send(.acceptBatch(candidateIDs: [candidateID]))
    }

    func runUIQARejectFirstSingleCandidate() {
        guard OwnerTruthCandidateReviewQAGate.isEnabled,
              let candidateID = renderedState.singleItems.first?.id else {
            return
        }
        useCase.send(.rejectSingle(candidateID: candidateID))
    }
    #endif
}

extension OwnerTruthInterviewCandidateReviewViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        max(1, visibleSections.count)
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard visibleSections.indices.contains(section) else { return nil }
        return visibleSections[section].title
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard visibleSections.indices.contains(section) else { return 0 }
        return visibleSections[section].items.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OwnerTruthInterviewCandidateReviewCell.reuseIdentifier,
            for: indexPath
        ) as! OwnerTruthInterviewCandidateReviewCell
        if let item = item(at: indexPath) {
            cell.configure(item)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let item = item(at: indexPath),
              let cell = tableView.cellForRow(at: indexPath) else {
            return
        }
        tableView.deselectRow(at: indexPath, animated: true)
        showActions(for: item, sourceView: cell)
    }
}

private final class OwnerTruthInterviewCandidateReviewCell: UITableViewCell {
    static let reuseIdentifier = "OwnerTruthInterviewCandidateReviewCell"

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        accessoryType = .disclosureIndicator
        backgroundColor = DJDesignTokens.Color.surface
        selectionStyle = .default
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ item: OwnerTruthInterviewCandidateReviewItemViewState) {
        var content = UIListContentConfiguration.subtitleCell()
        content.text = item.proposalPreview
        content.textProperties.font = DJDesignTokens.Font.body(16)
        content.textProperties.color = DJDesignTokens.Color.textPrimary
        content.secondaryText = "\(memoryKindText(item.memoryKind)) · \(sensitivityText(item.sensitivity)) · \(item.evidenceCount) 条证据"
        content.secondaryTextProperties.font = DJDesignTokens.Font.label(12)
        content.secondaryTextProperties.color = DJDesignTokens.Color.textSecondary
        content.image = UIImage(systemName: item.reviewPath == .batch ? "checklist" : "exclamationmark.bubble")
        content.imageProperties.tintColor = item.reviewPath == .batch
            ? DJDesignTokens.Color.accentDeep
            : DJDesignTokens.Color.textSecondary
        contentConfiguration = content
        accessibilityIdentifier = "owner-truth-interview-candidate-review-item-\(item.reviewPath.rawValue)"
        accessibilityLabel = "\(item.reviewPath == .batch ? "可批量确认" : "需要逐条确认")，\(item.proposalPreview)"
    }

    private func memoryKindText(_ value: OwnerTruthMemoryKind) -> String {
        switch value {
        case .experience: return "经历"
        case .knowledge: return "知识"
        case .emotion: return "感受"
        }
    }

    private func sensitivityText(_ value: OwnerTruthSensitivityLevel) -> String {
        switch value {
        case .standard: return "普通"
        case .sensitive: return "敏感"
        case .restricted: return "受限"
        }
    }
}

/// Default-off ending-summary surface for one Owner interview. The request
/// path carries the private session identifier, while this view only renders
/// the value-minimized presentation contract.
final class OwnerTruthInterviewOutcomeViewController: UIViewController {
    private let useCase: OwnerTruthInterviewOutcomePresentationUseCase
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let introductionLabel = UILabel()
    private let statusLabel = UILabel()
    private let detailLabel = UILabel()
    private let thisSessionCard = UIStackView()
    private let laterContinueCard = UIStackView()
    private let thisSessionDetailLabel = UILabel()
    private let laterContinueDetailLabel = UILabel()

    init(
        accountLease: AccountLease,
        sessionID: OwnerTruthRecordID,
        client: OwnerTruthInterviewOutcomePresentationClient = DreamJourneyBackendClient.shared,
        releasePolicyAvailable: @escaping () -> Bool
    ) {
        useCase = OwnerTruthInterviewOutcomePresentationUseCase(
            accountLease: accountLease,
            sessionID: sessionID,
            client: client,
            releasePolicyAvailable: releasePolicyAvailable
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "本次回顾"
        view.backgroundColor = DJDesignTokens.Color.background
        configureView()
        configureUseCase()
        render(useCase.viewState)
        useCase.refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .refresh,
            target: self,
            action: #selector(refreshTapped)
        )
    }

    private func configureView() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.spacing = 14
        stackView.isLayoutMarginsRelativeArrangement = true
        stackView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 24,
            leading: DJDesignTokens.Spacing.page,
            bottom: 24,
            trailing: DJDesignTokens.Spacing.page
        )
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        introductionLabel.font = DJDesignTokens.Font.body(15)
        introductionLabel.textColor = DJDesignTokens.Color.textSecondary
        introductionLabel.numberOfLines = 0
        introductionLabel.text = "这里只呈现本次真实确认的变化，不把推测当作事实。"

        statusLabel.font = DJDesignTokens.Font.title(20)
        statusLabel.textColor = DJDesignTokens.Color.textPrimary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-interview-outcome-status"

        detailLabel.font = DJDesignTokens.Font.body(15)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        detailLabel.accessibilityIdentifier = "owner-truth-interview-outcome-detail"

        configureSection(
            thisSessionCard,
            title: "本次补充",
            detailLabel: thisSessionDetailLabel,
            accessibilityIdentifier: "owner-truth-interview-outcome-this-session"
        )
        configureSection(
            laterContinueCard,
            title: "以后可续",
            detailLabel: laterContinueDetailLabel,
            accessibilityIdentifier: "owner-truth-interview-outcome-later-continue"
        )

        [
            introductionLabel,
            statusLabel,
            detailLabel,
            thisSessionCard,
            laterContinueCard,
        ].forEach(stackView.addArrangedSubview)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func configureSection(
        _ container: UIStackView,
        title: String,
        detailLabel: UILabel,
        accessibilityIdentifier: String
    ) {
        container.axis = .vertical
        container.alignment = .fill
        container.spacing = 6
        container.isLayoutMarginsRelativeArrangement = true
        container.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 14,
            leading: 14,
            bottom: 14,
            trailing: 14
        )
        container.backgroundColor = DJDesignTokens.Color.surface
        container.layer.cornerRadius = 10
        container.accessibilityIdentifier = accessibilityIdentifier

        let titleLabel = UILabel()
        titleLabel.font = DJDesignTokens.Font.label(13)
        titleLabel.textColor = DJDesignTokens.Color.textTertiary
        titleLabel.text = title

        detailLabel.font = DJDesignTokens.Font.body(16)
        detailLabel.textColor = DJDesignTokens.Color.textPrimary
        detailLabel.numberOfLines = 0

        container.addArrangedSubview(titleLabel)
        container.addArrangedSubview(detailLabel)
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            if Thread.isMainThread {
                self?.render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthInterviewOutcomePresentationViewState) {
        let isLoading = state.phase == .loading
        navigationItem.rightBarButtonItem?.isEnabled = !isLoading
        thisSessionCard.isHidden = false
        laterContinueCard.isHidden = false

        switch state.phase {
        case .idle:
            statusLabel.text = "整理本次回顾"
            detailLabel.text = "完成本轮访谈后，这里会显示已确认的变化。"
            thisSessionDetailLabel.text = "本次暂无可确认的内容。"
            laterContinueDetailLabel.text = "想继续时，可以再回来。"
        case .loading:
            statusLabel.text = "正在整理本次回顾"
            detailLabel.text = "请稍候。"
            thisSessionCard.isHidden = true
            laterContinueCard.isHidden = true
        case .ready:
            guard let presentation = state.presentation else {
                renderUnavailable()
                return
            }
            statusLabel.text = "本次回顾已整理"
            detailLabel.text = "只统计当前已确认的内容。"
            if presentation.confirmedMemoryCount > 0 {
                thisSessionDetailLabel.text = "已确认 \(presentation.confirmedMemoryCount) 条内容。"
            } else {
                thisSessionDetailLabel.text = "本次暂无可确认的内容。"
            }
            if presentation.pendingReviewBatchCount > 0 {
                thisSessionDetailLabel.text? += " 有 \(presentation.pendingReviewBatchCount) 批内容等待确认。"
            }
            if presentation.canContinueLater {
                laterContinueDetailLabel.text = "想继续时，可以再回来。"
                if presentation.eligibleCueCount > 0 {
                    laterContinueDetailLabel.text? += " 已保留 \(presentation.eligibleCueCount) 条可继续线索。"
                }
            } else {
                laterContinueDetailLabel.text = "本次暂不保留继续线索。"
            }
        case .rebuilding:
            statusLabel.text = "正在整理本次回顾"
            detailLabel.text = "整理完成后，会显示当前已确认的变化。"
            thisSessionCard.isHidden = true
            laterContinueCard.isHidden = true
        case .unavailable:
            renderUnavailable()
        case .failed:
            statusLabel.text = "暂时无法整理本次回顾"
            detailLabel.text = "请稍后重试。"
            thisSessionCard.isHidden = true
            laterContinueCard.isHidden = true
        }
    }

    private func renderUnavailable() {
        statusLabel.text = "本次回顾暂不可用"
        detailLabel.text = "当前不会显示不完整或不属于你的访谈结果。"
        thisSessionCard.isHidden = true
        laterContinueCard.isHidden = true
    }

    @objc private func refreshTapped() {
        useCase.refresh()
    }

    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    var renderedStatusForUIQA: String {
        statusLabel.text ?? ""
    }

    var renderedDetailForUIQA: String {
        detailLabel.text ?? ""
    }

    var renderedThisSessionForUIQA: String {
        thisSessionDetailLabel.text ?? ""
    }

    var renderedLaterContinueForUIQA: String {
        laterContinueDetailLabel.text ?? ""
    }
    #endif
}

#if UI_QA_SIMULATOR && targetEnvironment(simulator)
struct OwnerTruthCandidateInboxUIQASmokeResult: Codable {
    static let fileName = "owner-truth-candidate-inbox-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let candidateVisible: Bool
    let candidatePreviewVisible: Bool
    let candidateDetailVisible: Bool
    let structuredPrimaryFieldVisible: Bool
    let structuredFacetsVisible: Bool
    let sourceReferenceDetailsVisible: Bool
    let reviewActionsAvailable: Bool
    let reviewSubmitted: Bool
    let reviewAction: String?
    let terminalDecision: String?
    let receiptConsumed: Bool
    let memoryVersionCreated: Bool
    let formalMemoryPresentationVisible: Bool
    let formalMemoryPresentationText: String?
    let candidateRemovedAfterReview: Bool
    let batchCandidateCount: Int
    let batchAcceptedCount: Int
    let batchSequenceCompleted: Bool
    let reviewHistoryVisible: Bool
    let reviewHistoryCount: Int
    let reviewHistoryTerminalStatesVisible: Bool
    let reviewHistoryMemoryStateVisible: Bool
    let memoryVersionHistoryVisible: Bool
    let memoryVersionHistoryCount: Int
    let memoryVersionHistoryCurrentStateVisible: Bool
    let launchArgument: String
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthCandidateInboxUIQASmoke {
    static func makeViewController(accountLease: AccountLease) -> OwnerTruthCandidateInboxViewController {
        let client = CandidateInboxUIQAClient(vaultID: OwnerTruthVaultID(accountLease.vaultId))
        let controller = OwnerTruthCandidateInboxViewController(
            accountLease: accountLease,
            client: client,
            qaGateEnabled: { OwnerTruthCandidateReviewQAGate.isEnabled }
        )
        let scenario = CandidateInboxUIQAScenario()
        controller.onViewStateRendered = { [weak controller] state in
            scenario.consume(state, controller: controller)
        }
        controller.onCandidateDetailRenderedForUIQA = { [weak controller] item, detailController in
            scenario.consumeCandidateDetail(
                item,
                detailController: detailController,
                inboxController: controller
            )
        }
        controller.onHistoryViewStateRenderedForUIQA = { state, historyController in
            scenario.consumeHistory(state, controller: historyController)
        }
        controller.onMemoryVersionHistoryViewStateRenderedForUIQA = { state in
            scenario.consumeMemoryVersionHistory(state)
        }
        return controller
    }

    static func writeFailure(_ reason: String) {
        let result = OwnerTruthCandidateInboxUIQASmokeResult(
            completed: false,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            candidateVisible: false,
            candidatePreviewVisible: false,
            candidateDetailVisible: false,
            structuredPrimaryFieldVisible: false,
            structuredFacetsVisible: false,
            sourceReferenceDetailsVisible: false,
            reviewActionsAvailable: false,
            reviewSubmitted: false,
            reviewAction: nil,
            terminalDecision: nil,
            receiptConsumed: false,
            memoryVersionCreated: false,
            formalMemoryPresentationVisible: false,
            formalMemoryPresentationText: nil,
            candidateRemovedAfterReview: false,
            batchCandidateCount: 0,
            batchAcceptedCount: 0,
            batchSequenceCompleted: false,
            reviewHistoryVisible: false,
            reviewHistoryCount: 0,
            reviewHistoryTerminalStatesVisible: false,
            reviewHistoryMemoryStateVisible: false,
            memoryVersionHistoryVisible: false,
            memoryVersionHistoryCount: 0,
            memoryVersionHistoryCurrentStateVisible: false,
            launchArgument: OwnerTruthCandidateReviewQAGate.launchArgument,
            failureReason: reason
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthCandidateInboxSmoke failed result=\(resultURL.path) reason=\(reason)")
        } catch {
            print("[UI_QA] OwnerTruthCandidateInboxSmoke failed reason=\(reason) write=\(error.localizedDescription)")
        }
    }
}

private final class CandidateInboxUIQAScenario {
    private var didWrite = false
    private var didSubmit = false
    private var candidateVisible = false
    private var candidatePreviewVisible = false
    private var candidateDetailVisible = false
    private var structuredPrimaryFieldVisible = false
    private var structuredFacetsVisible = false
    private var sourceReferenceDetailsVisible = false
    private var reviewActionsAvailable = false
    private var batchCandidateCount = 0
    private var didOpenHistory = false
    private var terminalDecision: String?
    private var memoryVersionCreated = false
    private var formalMemoryPresentationVisible = false
    private var formalMemoryPresentationText: String?
    private var batchAcceptedCount = 0
    private var batchSequenceCompleted = false
    private var reviewHistoryCount = 0
    private var reviewHistoryTerminalStatesVisible = false
    private var reviewHistoryMemoryStateVisible = false
    private var didRequestCandidateDetail = false
    private let holdAtCandidateDetail = ProcessInfo.processInfo.arguments.contains(
        "DJOwnerTruthCandidateInboxUIQAHoldAtDetail"
    )

    func consume(
        _ state: OwnerTruthCandidateInboxViewState,
        controller: OwnerTruthCandidateInboxViewController?
    ) {
        if case .ready = state.phase,
           let firstItem = state.items.first,
           !didSubmit {
            let batchItems = state.items.filter(\.supportsBatchAcceptance)
            candidateVisible = true
            candidatePreviewVisible = !firstItem.proposalPreview.isEmpty
            reviewActionsAvailable = firstItem.supportsCorrection
            batchCandidateCount = batchItems.count
            guard batchCandidateCount > 0 else {
                OwnerTruthCandidateInboxUIQASmoke.writeFailure("batchCandidateUnavailable")
                didWrite = true
                return
            }
            guard !didRequestCandidateDetail else { return }
            didRequestCandidateDetail = true
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQAOpenFirstCandidateDetail()
            }
            return
        }

        guard !didWrite, !didOpenHistory else { return }
        guard case .empty = state.phase,
              let receipt = state.latestReceipt,
              let batchSummary = state.latestBatchSummary,
              receipt.decision == .accepted,
              receipt.createdMemoryVersion,
              batchSummary.acceptedCount == batchCandidateCount,
              batchSummary.pendingCandidateIDs.isEmpty,
              state.items.isEmpty else {
            return
        }

        didOpenHistory = true
        terminalDecision = receipt.decision.rawValue
        memoryVersionCreated = receipt.createdMemoryVersion
        formalMemoryPresentationVisible = controller?.formalMemoryNoticeVisibleForUIQA == true
        formalMemoryPresentationText = controller?.formalMemoryNoticeTextForUIQA
        batchAcceptedCount = batchSummary.acceptedCount
        batchSequenceCompleted = batchSummary.pendingCandidateIDs.isEmpty
        DispatchQueue.main.async { [weak controller] in
            controller?.runUIQAOpenHistory()
        }
    }

    func consumeCandidateDetail(
        _ item: OwnerTruthCandidateInboxItemViewState,
        detailController: OwnerTruthCandidateDetailViewController,
        inboxController: OwnerTruthCandidateInboxViewController?
    ) {
        guard !didWrite, !didSubmit else { return }
        candidateDetailVisible = true
        structuredPrimaryFieldVisible = !item.primaryFieldTitle.isEmpty
            && !item.primaryValue.isEmpty
            && item.proposalPreview == item.primaryValue
        if case .available(let facets) = item.facetsState {
            let renderedText = detailController.renderedTextForUIQA
            structuredFacetsVisible = facets.values(for: .people).contains { $0.value == "外公" }
                && facets.values(for: .places).contains {
                    $0.value == "杭州" && $0.evidenceMode == .inferred
                }
                && renderedText.contains("人物")
                && renderedText.contains("外公（本人表达）")
                && renderedText.contains("杭州（系统推断）")
        }
        sourceReferenceDetailsVisible = !item.sourceReferences.isEmpty
            && item.sourceReferences.enumerated().allSatisfy { index, reference in
                reference.ordinal == index + 1 && reference.sourceVersion > 0
            }
        guard structuredPrimaryFieldVisible,
              structuredFacetsVisible,
              sourceReferenceDetailsVisible else {
            didWrite = true
            OwnerTruthCandidateInboxUIQASmoke.writeFailure("candidateDetailContractMismatch")
            return
        }
        if holdAtCandidateDetail {
            print("[UI_QA] OwnerTruthCandidateInboxSmoke holding at structured detail")
            return
        }
        didSubmit = true
        detailController.navigationController?.popViewController(animated: false)
        DispatchQueue.main.async { [weak inboxController] in
            inboxController?.runUIQAAcceptAllBatchCandidates()
        }
    }

    func consumeHistory(
        _ state: OwnerTruthCandidateReviewHistoryViewState,
        controller: OwnerTruthCandidateReviewHistoryViewController?
    ) {
        guard !didWrite else { return }
        if state.phase == .failed || state.phase == .unavailable {
            didWrite = true
            OwnerTruthCandidateInboxUIQASmoke.writeFailure("reviewHistoryUnavailable")
            return
        }
        guard state.phase == .ready else { return }
        let terminalStatesVisible = state.items.allSatisfy { $0.decision.isTerminal }
        let memoryStateVisible = state.items.allSatisfy {
            $0.memoryActivationStatus == .current
        }
        guard state.items.count == batchCandidateCount,
              terminalStatesVisible,
              memoryStateVisible else {
            didWrite = true
            OwnerTruthCandidateInboxUIQASmoke.writeFailure("reviewHistoryContractMismatch")
            return
        }

        reviewHistoryCount = state.items.count
        reviewHistoryTerminalStatesVisible = terminalStatesVisible
        reviewHistoryMemoryStateVisible = memoryStateVisible
        DispatchQueue.main.async { [weak controller] in
            controller?.runUIQAOpenFirstMemoryVersionHistory()
        }
    }

    func consumeMemoryVersionHistory(_ state: OwnerTruthMemoryVersionHistoryViewState) {
        guard !didWrite else { return }
        if state.phase == .failed || state.phase == .unavailable {
            didWrite = true
            OwnerTruthCandidateInboxUIQASmoke.writeFailure("memoryVersionHistoryUnavailable")
            return
        }
        guard state.phase == .ready else { return }
        let currentStateVisible = state.items.first?.status == .current
            && state.items.filter({ $0.status == .current }).count == 1
        guard !state.items.isEmpty, currentStateVisible else {
            didWrite = true
            OwnerTruthCandidateInboxUIQASmoke.writeFailure("memoryVersionHistoryContractMismatch")
            return
        }

        didWrite = true
        let result = OwnerTruthCandidateInboxUIQASmokeResult(
            completed: OwnerTruthCandidateReviewQAGate.isEnabled
                && didSubmit
                && candidateVisible
                && candidatePreviewVisible
                && candidateDetailVisible
                && structuredPrimaryFieldVisible
                && structuredFacetsVisible
                && sourceReferenceDetailsVisible
                && reviewActionsAvailable
                && batchAcceptedCount == batchCandidateCount
                && formalMemoryPresentationVisible
                && reviewHistoryTerminalStatesVisible
                && reviewHistoryMemoryStateVisible
                && currentStateVisible,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            candidateVisible: candidateVisible,
            candidatePreviewVisible: candidatePreviewVisible,
            candidateDetailVisible: candidateDetailVisible,
            structuredPrimaryFieldVisible: structuredPrimaryFieldVisible,
            structuredFacetsVisible: structuredFacetsVisible,
            sourceReferenceDetailsVisible: sourceReferenceDetailsVisible,
            reviewActionsAvailable: reviewActionsAvailable,
            reviewSubmitted: didSubmit,
            reviewAction: "acceptBatch",
            terminalDecision: terminalDecision,
            receiptConsumed: true,
            memoryVersionCreated: memoryVersionCreated,
            formalMemoryPresentationVisible: formalMemoryPresentationVisible,
            formalMemoryPresentationText: formalMemoryPresentationText,
            candidateRemovedAfterReview: true,
            batchCandidateCount: batchCandidateCount,
            batchAcceptedCount: batchAcceptedCount,
            batchSequenceCompleted: batchSequenceCompleted,
            reviewHistoryVisible: true,
            reviewHistoryCount: reviewHistoryCount,
            reviewHistoryTerminalStatesVisible: reviewHistoryTerminalStatesVisible,
            reviewHistoryMemoryStateVisible: reviewHistoryMemoryStateVisible,
            memoryVersionHistoryVisible: true,
            memoryVersionHistoryCount: state.items.count,
            memoryVersionHistoryCurrentStateVisible: currentStateVisible,
            launchArgument: OwnerTruthCandidateReviewQAGate.launchArgument,
            failureReason: nil
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthCandidateInboxSmoke completed result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthCandidateInboxSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }
}

private final class CandidateInboxUIQAClient: OwnerTruthCandidateReviewClient {
    private let vaultID: OwnerTruthVaultID?
    private var pendingCandidateIDs = [
        "00000000-0000-0000-0000-000000000151",
        "00000000-0000-0000-0000-000000000156",
    ]
    private var reviewedCandidateIDs: [String] = []

    init(vaultID: OwnerTruthVaultID?) {
        self.vaultID = vaultID
    }

    func fetchOwnerTruthCandidateInbox(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthCandidateInbox, Error>) -> Void
    ) {
        guard self.vaultID == vaultID else {
            completion(.failure(CandidateInboxUIQAClientError.invalidVault))
            return
        }
        do {
            let inbox = try OwnerTruthCandidateInbox(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthCandidateInbox.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "candidates": pendingCandidateIDs.map(candidateObject),
                ],
                expectedVaultID: vaultID
            )
            completion(.success(inbox))
        } catch {
            completion(.failure(error))
        }
    }

    func fetchOwnerTruthCandidateReviewHistory(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthCandidateReviewHistory, Error>) -> Void
    ) {
        guard self.vaultID == vaultID else {
            completion(.failure(CandidateInboxUIQAClientError.invalidVault))
            return
        }
        do {
            let history = try OwnerTruthCandidateReviewHistory(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthCandidateReviewHistory.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "reviews": reviewedCandidateIDs.map { candidateID -> [String: Any] in
                        let isFirstCandidate = candidateID
                            == "00000000-0000-0000-0000-000000000151"
                        return [
                            "candidate": candidateObject(candidateID),
                            "decision": OwnerTruthCandidateDecision.accepted.rawValue,
                            "decidedAt": "2026-08-08T10:30:00Z",
                            "memoryActivation": [
                                "status": OwnerTruthCandidateMemoryActivationStatus.current.rawValue,
                                "memoryId": isFirstCandidate
                                    ? "00000000-0000-0000-0000-000000000154"
                                    : "00000000-0000-0000-0000-000000000158",
                                "memoryVersionId": isFirstCandidate
                                    ? "00000000-0000-0000-0000-000000000155"
                                    : "00000000-0000-0000-0000-000000000159",
                                "memoryVersion": 1,
                            ],
                        ]
                    },
                ],
                expectedVaultID: vaultID
            )
            completion(.success(history))
        } catch {
            completion(.failure(error))
        }
    }

    func fetchOwnerTruthMemoryVersionHistory(
        vaultID: OwnerTruthVaultID,
        memoryID: OwnerTruthRecordID,
        completion: @escaping (Result<OwnerTruthMemoryVersionHistory, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              reviewedCandidateIDs.count == 2 else {
            completion(.failure(CandidateInboxUIQAClientError.invalidVault))
            return
        }
        let allowedMemoryIDs: Set<String> = [
            "00000000-0000-0000-0000-000000000154",
            "00000000-0000-0000-0000-000000000158",
        ]
        guard allowedMemoryIDs.contains(memoryID.rawValue.uuidString.lowercased()) else {
            completion(.failure(CandidateInboxUIQAClientError.invalidReview))
            return
        }
        do {
            let history = try OwnerTruthMemoryVersionHistory(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthMemoryVersionHistory.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "memoryKind": OwnerTruthMemoryKind.experience.rawValue,
                    "perspectiveType": OwnerTruthPerspectiveType.firstPerson.rawValue,
                    "epistemicStatus": OwnerTruthEpistemicStatus.recalled.rawValue,
                    "sensitivity": OwnerTruthSensitivityLevel.standard.rawValue,
                    "memoryStatus": "active",
                    "versions": [[
                        "versionNumber": 1,
                        "status": OwnerTruthMemoryVersionHistoryStatus.current.rawValue,
                        "decision": OwnerTruthCandidateDecision.accepted.rawValue,
                        "contentSchemaVersion": "owner-truth-v2",
                        "content": candidateContent(isFirstCandidate: true),
                        "sourceCount": 1,
                        "createdAt": "2026-08-08T10:30:00Z",
                    ]],
                ],
                expectedVaultID: vaultID
            )
            completion(.success(history))
        } catch {
            completion(.failure(error))
        }
    }

    func reviewOwnerTruthCandidate(
        vaultID: OwnerTruthVaultID,
        candidateID: OwnerTruthRecordID,
        command: OwnerTruthCandidateReviewCommand,
        completion: @escaping (Result<OwnerTruthCandidateDecisionResult, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              let pendingIndex = pendingCandidateIDs.firstIndex(
                  of: candidateID.rawValue.uuidString.lowercased()
              ),
              command.action == .accept,
              command.expectedCandidateVersion == 1 else {
            completion(.failure(CandidateInboxUIQAClientError.invalidReview))
            return
        }

        pendingCandidateIDs.remove(at: pendingIndex)
        reviewedCandidateIDs.append(candidateID.rawValue.uuidString.lowercased())
        let isFirstCandidate = candidateID.rawValue.uuidString.lowercased()
            == "00000000-0000-0000-0000-000000000151"
        let receiptID = isFirstCandidate
            ? "00000000-0000-0000-0000-000000000153"
            : "00000000-0000-0000-0000-000000000157"
        let memoryID = isFirstCandidate
            ? "00000000-0000-0000-0000-000000000154"
            : "00000000-0000-0000-0000-000000000158"
        let memoryVersionID = isFirstCandidate
            ? "00000000-0000-0000-0000-000000000155"
            : "00000000-0000-0000-0000-000000000159"
        do {
            let result = try OwnerTruthCandidateDecisionResult(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthCandidateDecisionResult.schemaVersion,
                    "status": OwnerTruthCommandOutcome.created.rawValue,
                    "receipt": [
                        "receiptId": receiptID,
                        "candidateId": candidateID.rawValue.uuidString,
                        "decision": OwnerTruthCandidateDecision.accepted.rawValue,
                        "candidateVersion": 2,
                        "candidateBeforeHash": "uiqa-owner-truth-candidate-before-hash",
                        "candidateAfterHash": "uiqa-owner-truth-candidate-after-hash",
                        "correctedValueId": NSNull(),
                    ],
                    "memoryActivation": [
                        "status": OwnerTruthMemoryActivationOutcome.created.rawValue,
                        "memoryId": memoryID,
                        "memoryVersionId": memoryVersionID,
                        "contentHash": "uiqa-owner-truth-memory-version-hash",
                    ],
                ],
                expectedCandidateID: candidateID
            )
            completion(.success(result))
        } catch {
            completion(.failure(error))
        }
    }

    func previewOwnerTruthCandidateChangeSet(
        vaultID: OwnerTruthVaultID,
        candidateID: OwnerTruthRecordID,
        correctedValue: [String: OwnerTruthJSONValue]?,
        correctedValueSchemaVersion: String?,
        completion: @escaping (Result<OwnerTruthCandidateChangeSetProposal, Error>) -> Void
    ) {
        completion(.failure(CandidateInboxUIQAClientError.invalidReview))
    }

    func previewOwnerTruthCandidateCorrectionChangeSet(
        accountLease: AccountLease,
        vaultID: OwnerTruthVaultID,
        candidateID: OwnerTruthRecordID,
        frozenCorrection: OwnerTruthFrozenCorrectionInput,
        traceID: String,
        completion: @escaping (Result<OwnerTruthCandidateCorrectionPreviewEnvelope, Error>) -> Void
    ) {
        completion(.failure(CandidateInboxUIQAClientError.invalidReview))
    }

    func previewOwnerTruthCandidateChangeSetGroup(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthMemoryChangeSetGroupCommand,
        completion: @escaping (Result<OwnerTruthMemoryChangeSetGroupProposal, Error>) -> Void
    ) {
        completion(.failure(CandidateInboxUIQAClientError.invalidReview))
    }

    func confirmOwnerTruthCandidateChangeSetGroup(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthMemoryChangeSetGroupCommand,
        expectedProposal: OwnerTruthMemoryChangeSetGroupProposal,
        completion: @escaping (Result<OwnerTruthMemoryChangeSetGroupCommitResult, Error>) -> Void
    ) {
        completion(.failure(CandidateInboxUIQAClientError.invalidReview))
    }

    private func candidateObject(_ candidateID: String) -> [String: Any] {
        let isFirstCandidate = candidateID
            == "00000000-0000-0000-0000-000000000151"
        return [
            "candidateId": candidateID,
            "sourceId": "00000000-0000-0000-0000-000000000152",
            "memoryKind": OwnerTruthMemoryKind.experience.rawValue,
            "perspectiveType": OwnerTruthPerspectiveType.firstPerson.rawValue,
            "epistemicStatus": OwnerTruthEpistemicStatus.recalled.rawValue,
            "sensitivity": OwnerTruthSensitivityLevel.standard.rawValue,
            "contentSchemaVersion": "owner-truth-v2",
            "content": candidateContent(isFirstCandidate: isFirstCandidate),
            "contentHash": isFirstCandidate
                ? "uiqa-owner-truth-candidate-hash-0"
                : "uiqa-owner-truth-candidate-hash-1",
            "sourceRefs": [[
                "sourceId": "00000000-0000-0000-0000-000000000152",
                "sourceVersion": 1,
                "span": ["start": 0, "end": 14],
            ]],
            "reviewMode": "batch",
            "candidateVersion": 1,
        ]
    }

    private func candidateContent(isFirstCandidate: Bool) -> [String: Any] {
        [
            "summary": isFirstCandidate
                ? "小时候在院子里听家人讲故事"
                : "夏天在院子里一起乘凉",
            "facets": [
                "people": [[
                    "value": "外公",
                    "evidenceMode": "ownerStated",
                    "confidence": 1.0,
                ]],
                "time": [],
                "places": [[
                    "value": "杭州",
                    "evidenceMode": "inferred",
                    "confidence": 0.72,
                ]],
                "relationships": [],
                "emotions": [],
                "values": [],
                "personality": [],
                "confidence": 0.88,
            ],
        ]
    }
}

private enum CandidateInboxUIQAClientError: Error {
    case invalidVault
    case invalidReview
}

/// A separate, simulator-only proof for the linked V5 review path. It uses a
/// synthetic account and an in-memory client so no user data or network is
/// involved, while still driving the Archive controller's preview, atomic
/// confirmation, history and formal-version UIKit surfaces.
struct OwnerTruthCandidateRelatedGroupUIQASmokeResult: Codable {
    static let fileName = "owner-truth-candidate-related-group-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let v5DetailVisible: Bool
    let v5RevisionVisible: Bool
    let v5FacetsVisible: Bool
    let v5ActionsBound: Bool
    let linkedCandidatesVisible: Bool
    let relatedGroupSelectionVisible: Bool
    let groupPreviewVisible: Bool
    let previewShowsCorrectedStatement: Bool
    let previewShowsStructuredTimeChange: Bool
    let previewShowsStructuredConfidenceChange: Bool
    let previewShowsRejectedNoWrite: Bool
    let correctionPayloadOnlyPrimaryField: Bool
    let atomicCommitSubmitted: Bool
    let atomicCommitAppliedOnce: Bool
    let correctedReceiptVisible: Bool
    let rejectedReceiptVisible: Bool
    let formalMemoryPresentationVisible: Bool
    let candidateRemovedAfterCommit: Bool
    let reviewHistoryVisible: Bool
    let correctedHistoryVisible: Bool
    let rejectedHistoryVisible: Bool
    let memoryVersionHistoryVisible: Bool
    let memoryVersionHistoryCurrentStateVisible: Bool
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthCandidateRelatedGroupUIQASmoke {
    static let resilienceLaunchArgument = "DJRunOwnerTruthCandidateRelatedGroupResilience"

    static func makeViewController(
        accountLease: AccountLease
    ) -> OwnerTruthCandidateInboxViewController {
        if ProcessInfo.processInfo.arguments.contains(resilienceLaunchArgument) {
            return OwnerTruthCandidateRelatedGroupResilienceUIQASmoke.makeViewController(
                accountLease: accountLease
            )
        }
        let client = CandidateRelatedGroupUIQAClient(
            vaultID: OwnerTruthVaultID(accountLease.vaultId)
        )
        let controller = OwnerTruthCandidateInboxViewController(
            accountLease: accountLease,
            client: client,
            qaGateEnabled: { OwnerTruthCandidateReviewQAGate.isEnabled }
        )
        let scenario = CandidateRelatedGroupUIQAScenario(client: client)
        controller.onViewStateRendered = { [weak controller] state in
            scenario.consume(state, controller: controller)
        }
        controller.onCandidateDetailRenderedForUIQA = { [weak controller] item, detailController in
            scenario.consumeCandidateDetail(
                item,
                detailController: detailController,
                controller: controller
            )
        }
        controller.onRelatedGroupPreviewRenderedForUIQA = { [weak controller] proposal, message in
            scenario.consumePreview(
                proposal,
                message: message,
                controller: controller
            )
        }
        controller.onHistoryViewStateRenderedForUIQA = { state, historyController in
            scenario.consumeHistory(state, controller: historyController)
        }
        controller.onMemoryVersionHistoryViewStateRenderedForUIQA = { state in
            scenario.consumeMemoryVersionHistory(state)
        }
        return controller
    }

    static func writeFailure(_ reason: String) {
        let result = OwnerTruthCandidateRelatedGroupUIQASmokeResult(
            completed: false,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            v5DetailVisible: false,
            v5RevisionVisible: false,
            v5FacetsVisible: false,
            v5ActionsBound: false,
            linkedCandidatesVisible: false,
            relatedGroupSelectionVisible: false,
            groupPreviewVisible: false,
            previewShowsCorrectedStatement: false,
            previewShowsStructuredTimeChange: false,
            previewShowsStructuredConfidenceChange: false,
            previewShowsRejectedNoWrite: false,
            correctionPayloadOnlyPrimaryField: false,
            atomicCommitSubmitted: false,
            atomicCommitAppliedOnce: false,
            correctedReceiptVisible: false,
            rejectedReceiptVisible: false,
            formalMemoryPresentationVisible: false,
            candidateRemovedAfterCommit: false,
            reviewHistoryVisible: false,
            correctedHistoryVisible: false,
            rejectedHistoryVisible: false,
            memoryVersionHistoryVisible: false,
            memoryVersionHistoryCurrentStateVisible: false,
            launchArguments: [
                QALaunchScenario.ownerTruthCandidateRelatedGroupSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: reason
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthCandidateRelatedGroupSmoke failed result=\(resultURL.path) reason=\(reason)")
        } catch {
            print("[UI_QA] OwnerTruthCandidateRelatedGroupSmoke failed reason=\(reason) write=\(error.localizedDescription)")
        }
    }
}

private final class CandidateRelatedGroupUIQAScenario {
    private let client: CandidateRelatedGroupUIQAClient
    private var didWrite = false
    private var didStart = false
    private var didRequestCandidateDetail = false
    private var v5DetailVisible = false
    private var v5RevisionVisible = false
    private var v5FacetsVisible = false
    private var v5ActionsBound = false
    private var didConfirm = false
    private var linkedCandidatesVisible = false
    private var relatedGroupSelectionVisible = false
    private var groupPreviewVisible = false
    private var previewShowsCorrectedStatement = false
    private var previewShowsStructuredTimeChange = false
    private var previewShowsStructuredConfidenceChange = false
    private var previewShowsRejectedNoWrite = false
    private var correctionPayloadOnlyPrimaryField = false
    private var formalMemoryPresentationVisible = false
    private var candidateRemovedAfterCommit = false
    private var correctedReceiptVisible = false
    private var rejectedReceiptVisible = false
    private var reviewHistoryVisible = false
    private var correctedHistoryVisible = false
    private var rejectedHistoryVisible = false
    private let holdAtV5Detail = ProcessInfo.processInfo.arguments.contains(
        "DJOwnerTruthCandidateRelatedGroupUIQAHoldAtV5Detail"
    )
    private let holdAtStructuredGroupPreview = ProcessInfo.processInfo.arguments.contains(
        "DJOwnerTruthCandidateRelatedGroupUIQAHoldAtStructuredGroupPreview"
    )

    init(client: CandidateRelatedGroupUIQAClient) {
        self.client = client
    }

    func consume(
        _ state: OwnerTruthCandidateInboxViewState,
        controller: OwnerTruthCandidateInboxViewController?
    ) {
        if case .ready = state.phase,
           !didStart {
            let linkedItems = state.items.filter(\.supportsRelatedGroupReview)
            linkedCandidatesVisible = linkedItems.count == 2
            guard linkedCandidatesVisible else {
                writeFailure("linkedCandidatesUnavailable")
                return
            }
            relatedGroupSelectionVisible = true
            guard !didRequestCandidateDetail else { return }
            didRequestCandidateDetail = true
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQAOpenFirstCandidateDetail()
            }
            return
        }

        guard !didWrite,
              didConfirm,
              case .empty = state.phase,
              state.items.isEmpty else {
            return
        }
        candidateRemovedAfterCommit = true
        let notice = controller?.formalMemoryNoticeTextForUIQA ?? ""
        formalMemoryPresentationVisible = controller?.formalMemoryNoticeVisibleForUIQA == true
            && notice.contains("更正 1 条")
            && notice.contains("拒绝 1 条")
        correctedReceiptVisible = client.reviewedDecision(for: client.firstCandidateID) == .corrected
        rejectedReceiptVisible = client.reviewedDecision(for: client.secondCandidateID) == .rejected
        guard formalMemoryPresentationVisible,
              correctedReceiptVisible,
              rejectedReceiptVisible,
              client.didCommitAtomically,
              client.atomicApplyCount == 1 else {
            writeFailure("atomicCommitPresentationMismatch")
            return
        }
        DispatchQueue.main.async { [weak controller] in
            controller?.runUIQAOpenHistory()
        }
    }

    func consumeCandidateDetail(
        _ item: OwnerTruthCandidateInboxItemViewState,
        detailController: OwnerTruthCandidateDetailViewController,
        controller: OwnerTruthCandidateInboxViewController?
    ) {
        guard !didWrite, !didStart else { return }
        let rendered = detailController.renderedTextForUIQA
        v5DetailVisible = item.contentSchemaVersion == "owner-truth-v5"
        v5RevisionVisible = rendered.contains("基于正式记忆第 9 次修订快照")
            && rendered.contains("确认后：我在 2016 年从 A 大学计算机专业毕业。")
        if case .available(let facets) = item.facetsState {
            v5FacetsVisible = facets.values(for: .people).contains { $0.value == "外公" }
                && facets.values(for: .places).contains {
                    $0.value == "杭州" && $0.evidenceMode == .inferred
                }
                && rendered.contains("外公（本人表达）")
                && rendered.contains("杭州（系统推断）")
        }
        v5ActionsBound = item.reviewBinding != nil
            && item.proposedChangeSet?.reviewability == .reviewable
        guard v5DetailVisible, v5RevisionVisible, v5FacetsVisible, v5ActionsBound else {
            writeFailure("v5CandidateDetailContractMismatch")
            return
        }
        if holdAtV5Detail {
            print("[UI_QA] OwnerTruthCandidateRelatedGroupSmoke holding at V5 detail")
            return
        }
        didStart = true
        detailController.navigationController?.popViewController(animated: false)
        DispatchQueue.main.async { [weak controller] in
            controller?.runUIQAPreviewRelatedGroupMixedActions()
        }
    }

    func consumePreview(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal,
        message: String,
        controller: OwnerTruthCandidateInboxViewController?
    ) {
        guard !didWrite, !didConfirm else { return }
        groupPreviewVisible = controller?.presentedViewController?.view.accessibilityIdentifier
            == "owner-truth-related-group-preview"
        previewShowsCorrectedStatement = message.contains("2017 年从 A 大学计算机专业毕业")
        previewShowsStructuredTimeChange = message.contains(
            "字段变化：有效时间｜确认前：2016年｜确认后：2018年"
        )
        previewShowsStructuredConfidenceChange = message.contains(
            "字段变化：习惯与偏好可信度｜确认前：0.721｜确认后：0.724"
        )
        previewShowsRejectedNoWrite = message.contains("第 2 条（拒绝）：拒绝候选，不新增正式事实")
        correctionPayloadOnlyPrimaryField = client.lastCorrectionPayloadOnlyPrimaryField
        guard groupPreviewVisible,
              previewShowsCorrectedStatement,
              previewShowsStructuredTimeChange,
              previewShowsStructuredConfidenceChange,
              previewShowsRejectedNoWrite,
              correctionPayloadOnlyPrimaryField else {
            writeFailure("relatedGroupPreviewContractMismatch")
            return
        }
        if holdAtStructuredGroupPreview {
            (controller?.presentedViewController as? OwnerTruthReviewPreviewViewController)?
                .scrollToTextForUIQA("字段变化：习惯与偏好可信度｜确认前：0.721｜确认后：0.724")
            NSLog("[UI_QA] OwnerTruthCandidateRelatedGroupSmoke holding at structured group preview")
            return
        }
        didConfirm = true
        DispatchQueue.main.async { [weak controller] in
            controller?.runUIQAConfirmRelatedGroup(proposal)
        }
    }

    func consumeHistory(
        _ state: OwnerTruthCandidateReviewHistoryViewState,
        controller: OwnerTruthCandidateReviewHistoryViewController?
    ) {
        guard !didWrite else { return }
        if state.phase == .failed || state.phase == .unavailable {
            writeFailure("relatedGroupReviewHistoryUnavailable")
            return
        }
        guard state.phase == .ready else { return }
        reviewHistoryVisible = state.items.count == 2
        correctedHistoryVisible = state.items.contains {
            $0.id == client.firstCandidateID && $0.decision == .corrected && $0.memoryID != nil
        }
        rejectedHistoryVisible = state.items.contains {
            $0.id == client.secondCandidateID && $0.decision == .rejected && $0.memoryID == nil
        }
        guard reviewHistoryVisible, correctedHistoryVisible, rejectedHistoryVisible else {
            writeFailure("relatedGroupReviewHistoryContractMismatch")
            return
        }
        DispatchQueue.main.async { [weak controller] in
            controller?.runUIQAOpenFirstMemoryVersionHistory()
        }
    }

    func consumeMemoryVersionHistory(_ state: OwnerTruthMemoryVersionHistoryViewState) {
        guard !didWrite else { return }
        if state.phase == .failed || state.phase == .unavailable {
            writeFailure("relatedGroupMemoryVersionHistoryUnavailable")
            return
        }
        guard state.phase == .ready else { return }
        let currentStateVisible = state.items.count == 1
            && state.items.first?.status == .current
            && state.items.first?.decision == .corrected
            && state.items.first?.summary.contains("2017 年从 A 大学计算机专业毕业") == true
        guard currentStateVisible else {
            writeFailure("relatedGroupMemoryVersionHistoryContractMismatch")
            return
        }

        didWrite = true
        let result = OwnerTruthCandidateRelatedGroupUIQASmokeResult(
            completed: OwnerTruthCandidateReviewQAGate.isEnabled
                && v5DetailVisible
                && v5RevisionVisible
                && v5FacetsVisible
                && v5ActionsBound
                && linkedCandidatesVisible
                && relatedGroupSelectionVisible
                && groupPreviewVisible
                && previewShowsCorrectedStatement
                && previewShowsStructuredTimeChange
                && previewShowsStructuredConfidenceChange
                && previewShowsRejectedNoWrite
                && correctionPayloadOnlyPrimaryField
                && didConfirm
                && client.didCommitAtomically
                && client.atomicApplyCount == 1
                && correctedReceiptVisible
                && rejectedReceiptVisible
                && formalMemoryPresentationVisible
                && candidateRemovedAfterCommit
                && reviewHistoryVisible
                && correctedHistoryVisible
                && rejectedHistoryVisible
                && currentStateVisible,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            v5DetailVisible: v5DetailVisible,
            v5RevisionVisible: v5RevisionVisible,
            v5FacetsVisible: v5FacetsVisible,
            v5ActionsBound: v5ActionsBound,
            linkedCandidatesVisible: linkedCandidatesVisible,
            relatedGroupSelectionVisible: relatedGroupSelectionVisible,
            groupPreviewVisible: groupPreviewVisible,
            previewShowsCorrectedStatement: previewShowsCorrectedStatement,
            previewShowsStructuredTimeChange: previewShowsStructuredTimeChange,
            previewShowsStructuredConfidenceChange: previewShowsStructuredConfidenceChange,
            previewShowsRejectedNoWrite: previewShowsRejectedNoWrite,
            correctionPayloadOnlyPrimaryField: correctionPayloadOnlyPrimaryField,
            atomicCommitSubmitted: didConfirm,
            atomicCommitAppliedOnce: client.didCommitAtomically && client.atomicApplyCount == 1,
            correctedReceiptVisible: correctedReceiptVisible,
            rejectedReceiptVisible: rejectedReceiptVisible,
            formalMemoryPresentationVisible: formalMemoryPresentationVisible,
            candidateRemovedAfterCommit: candidateRemovedAfterCommit,
            reviewHistoryVisible: reviewHistoryVisible,
            correctedHistoryVisible: correctedHistoryVisible,
            rejectedHistoryVisible: rejectedHistoryVisible,
            memoryVersionHistoryVisible: true,
            memoryVersionHistoryCurrentStateVisible: currentStateVisible,
            launchArguments: [
                QALaunchScenario.ownerTruthCandidateRelatedGroupSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: nil
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthCandidateRelatedGroupSmoke completed result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthCandidateRelatedGroupSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }

    private func writeFailure(_ reason: String) {
        guard !didWrite else { return }
        didWrite = true
        OwnerTruthCandidateRelatedGroupUIQASmoke.writeFailure(reason)
    }
}

struct OwnerTruthCandidateRelatedGroupResilienceUIQASmokeResult: Codable {
    static let fileName = "owner-truth-candidate-related-group-resilience-uiqa-result.json"

    let completed: Bool
    let previewRevisionRendered: Bool
    let duplicateTapSuppressed: Bool
    let transientFailureRendered: Bool
    let retryCommandStable: Bool
    let staleConflictRendered: Bool
    let repreviewRequired: Bool
    let refreshedRevisionRendered: Bool
    let finalCommandRotated: Bool
    let atomicCommitAppliedOnce: Bool
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthCandidateRelatedGroupResilienceUIQASmoke {
    static func makeViewController(
        accountLease: AccountLease
    ) -> OwnerTruthCandidateInboxViewController {
        let client = CandidateRelatedGroupUIQAClient(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            mode: .resilience
        )
        let controller = OwnerTruthCandidateInboxViewController(
            accountLease: accountLease,
            client: client,
            qaGateEnabled: { OwnerTruthCandidateReviewQAGate.isEnabled }
        )
        let scenario = CandidateRelatedGroupResilienceUIQAScenario(client: client)
        controller.onViewStateRendered = { [weak controller] state in
            scenario.consume(state, controller: controller)
        }
        controller.onRelatedGroupPreviewRenderedForUIQA = { [weak controller] proposal, message in
            scenario.consumePreview(proposal, message: message, controller: controller)
        }
        controller.onRelatedGroupFailureRenderedForUIQA = { [weak controller] disposition, message in
            scenario.consumeFailure(disposition, message: message, controller: controller)
        }
        return controller
    }

    static func writeFailure(_ reason: String) {
        write(OwnerTruthCandidateRelatedGroupResilienceUIQASmokeResult(
            completed: false,
            previewRevisionRendered: false,
            duplicateTapSuppressed: false,
            transientFailureRendered: false,
            retryCommandStable: false,
            staleConflictRendered: false,
            repreviewRequired: false,
            refreshedRevisionRendered: false,
            finalCommandRotated: false,
            atomicCommitAppliedOnce: false,
            launchArguments: launchArguments,
            failureReason: reason
        ))
    }

    static func write(_ result: OwnerTruthCandidateRelatedGroupResilienceUIQASmokeResult) {
        do {
            let resultURL = try result.writeToDocuments()
            let outcome = result.completed ? "completed" : "failed"
            print("[UI_QA] OwnerTruthCandidateRelatedGroupResilienceSmoke \(outcome) result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthCandidateRelatedGroupResilienceSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }

    private static var launchArguments: [String] {
        [
            QALaunchScenario.ownerTruthCandidateRelatedGroupSmoke.rawValue,
            OwnerTruthCandidateRelatedGroupUIQASmoke.resilienceLaunchArgument,
            OwnerTruthCandidateReviewQAGate.launchArgument,
        ]
    }
}

private final class CandidateRelatedGroupResilienceUIQAScenario {
    private let client: CandidateRelatedGroupUIQAClient
    private var didStart = false
    private var awaitingReload = false
    private var didWrite = false
    private var firstProposalID: OwnerTruthRecordID?
    private var previewRevisionRendered = false
    private var duplicateTapSuppressed = false
    private var transientFailureRendered = false
    private var retryCommandStable = false
    private var staleConflictRendered = false
    private var repreviewRequired = false
    private var refreshedRevisionRendered = false

    init(client: CandidateRelatedGroupUIQAClient) {
        self.client = client
    }

    func consume(
        _ state: OwnerTruthCandidateInboxViewState,
        controller: OwnerTruthCandidateInboxViewController?
    ) {
        guard !didWrite else { return }
        if case .ready = state.phase,
           state.items.count == 2,
           !didStart {
            NSLog("[UI_QA] OwnerTruthGroupResilience initial-ready")
            didStart = true
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQAPreviewRelatedGroupMixedActions()
            }
            return
        }
        if case .ready = state.phase,
           state.items.count == 2,
           awaitingReload,
           client.currentMemoryRevision == 10 {
            NSLog("[UI_QA] OwnerTruthGroupResilience refreshed-ready")
            awaitingReload = false
            repreviewRequired = client.previewRequestCount == 1
                && client.confirmationRequestCount == 2
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQAPreviewRelatedGroupMixedActions()
            }
            return
        }
        guard case .empty = state.phase,
              client.didCommitAtomically else {
            return
        }
        finish()
    }

    func consumePreview(
        _ proposal: OwnerTruthMemoryChangeSetGroupProposal,
        message: String,
        controller: OwnerTruthCandidateInboxViewController?
    ) {
        guard !didWrite else { return }
        if client.previewRequestCount == 1 {
            NSLog("[UI_QA] OwnerTruthGroupResilience initial-preview")
            firstProposalID = proposal.proposalID
            previewRevisionRendered = message.contains("第 9 次修订快照")
            guard previewRevisionRendered else {
                fail("initialRevisionNotRendered")
                return
            }
            DispatchQueue.main.async { [weak controller, weak client] in
                controller?.runUIQAConfirmRelatedGroupTwice(proposal)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    client?.completeDeferredFirstConfirmationWithTimeout()
                }
            }
            return
        }
        guard client.previewRequestCount == 2 else {
            fail("unexpectedPreviewCount")
            return
        }
        NSLog("[UI_QA] OwnerTruthGroupResilience refreshed-preview")
        refreshedRevisionRendered = message.contains("第 10 次修订快照")
            && proposal.proposalID != firstProposalID
        guard refreshedRevisionRendered else {
            fail("refreshedRevisionNotRendered")
            return
        }
        DispatchQueue.main.async { [weak controller] in
            controller?.runUIQAConfirmRelatedGroup(proposal)
        }
    }

    func consumeFailure(
        _ disposition: OwnerTruthCandidateRelatedGroupReviewFailureDisposition,
        message: String,
        controller: OwnerTruthCandidateInboxViewController?
    ) {
        guard !didWrite else { return }
        switch disposition {
        case .retryable:
            NSLog("[UI_QA] OwnerTruthGroupResilience transient-failure")
            duplicateTapSuppressed = client.confirmationRequestCount == 1
            transientFailureRendered = message.contains("尚未确认写入")
                && message.contains("同一提交请求重试")
            guard duplicateTapSuppressed, transientFailureRendered else {
                fail("transientFailureStateMismatch")
                return
            }
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQAInvokeRelatedGroupFailureAction()
            }
        case .stalePreview:
            NSLog("[UI_QA] OwnerTruthGroupResilience stale-preview")
            retryCommandStable = client.confirmationCommandIDs.count == 2
                && client.confirmationCommandIDs[0] == client.confirmationCommandIDs[1]
            staleConflictRendered = message.contains("版本已经变化")
                && message.contains("没有写入任何内容")
            guard retryCommandStable, staleConflictRendered else {
                fail("staleConflictStateMismatch")
                return
            }
            awaitingReload = true
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQAInvokeRelatedGroupFailureAction()
            }
        case .unavailable:
            fail("unexpectedUnavailableFailure")
        case .outcomeUnknown:
            fail("outcomeUnknownRequiresReadOnlyVerificationScenario")
        }
    }

    private func finish() {
        guard !didWrite else { return }
        didWrite = true
        let finalCommandRotated = client.confirmationCommandIDs.count == 3
            && client.confirmationCommandIDs[2] != client.confirmationCommandIDs[0]
        let atomicCommitAppliedOnce = client.atomicApplyCount == 1
        let completed = previewRevisionRendered
            && duplicateTapSuppressed
            && transientFailureRendered
            && retryCommandStable
            && staleConflictRendered
            && repreviewRequired
            && refreshedRevisionRendered
            && finalCommandRotated
            && atomicCommitAppliedOnce
        OwnerTruthCandidateRelatedGroupResilienceUIQASmoke.write(
            OwnerTruthCandidateRelatedGroupResilienceUIQASmokeResult(
                completed: completed,
                previewRevisionRendered: previewRevisionRendered,
                duplicateTapSuppressed: duplicateTapSuppressed,
                transientFailureRendered: transientFailureRendered,
                retryCommandStable: retryCommandStable,
                staleConflictRendered: staleConflictRendered,
                repreviewRequired: repreviewRequired,
                refreshedRevisionRendered: refreshedRevisionRendered,
                finalCommandRotated: finalCommandRotated,
                atomicCommitAppliedOnce: atomicCommitAppliedOnce,
                launchArguments: [
                    QALaunchScenario.ownerTruthCandidateRelatedGroupSmoke.rawValue,
                    OwnerTruthCandidateRelatedGroupUIQASmoke.resilienceLaunchArgument,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: completed ? nil : "resilienceAssertionsFailed"
            )
        )
    }

    private func fail(_ reason: String) {
        guard !didWrite else { return }
        didWrite = true
        OwnerTruthCandidateRelatedGroupResilienceUIQASmoke.writeFailure(reason)
    }
}

private enum CandidateRelatedGroupUIQAMode: Equatable {
    case happyPath
    case resilience
}

private struct CandidateRelatedGroupUIQAFailure: OwnerTruthBackendFailureClassifying {
    let ownerTruthBackendStatusCode: Int?
    let ownerTruthBackendErrorCode: String?
    let ownerTruthFeaturePolicyDenied = false
}

private final class CandidateRelatedGroupUIQAClient: OwnerTruthCandidateReviewClient {
    private let vaultID: OwnerTruthVaultID?
    private let mode: CandidateRelatedGroupUIQAMode
    let firstCandidateID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000311")!
    )
    let secondCandidateID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000312")!
    )
    private let sourceID = "00000000-0000-0000-0000-000000000313"
    private let correctedStatement = "我在 2017 年从 A 大学计算机专业毕业。"
    private var pendingCandidateIDs: [OwnerTruthRecordID]
    private var reviewedDecisions: [OwnerTruthRecordID: OwnerTruthCandidateDecision] = [:]
    private var lastProposal: OwnerTruthMemoryChangeSetGroupProposal?
    private var cachedCommitResult: OwnerTruthMemoryChangeSetGroupCommitResult?
    private var generation = 0
    private var deferredFirstConfirmation: ((
        Result<OwnerTruthMemoryChangeSetGroupCommitResult, Error>
    ) -> Void)?
    private var deferredFirstWriteConfirmation: ((
        OwnerTruthMemoryChangeSetGroupReviewTransportOutcome
    ) -> Void)?
    private(set) var lastCorrectionPayloadOnlyPrimaryField = false
    private(set) var didCommitAtomically = false
    private(set) var atomicApplyCount = 0
    private(set) var previewRequestCount = 0
    private(set) var confirmationRequestCount = 0
    private(set) var confirmationCommandIDs: [String] = []

    init(
        vaultID: OwnerTruthVaultID?,
        mode: CandidateRelatedGroupUIQAMode = .happyPath
    ) {
        self.vaultID = vaultID
        self.mode = mode
        pendingCandidateIDs = [firstCandidateID, secondCandidateID]
    }

    var currentMemoryRevision: Int { 9 + generation }
    var currentCandidateVersion: Int { 3 + generation }

    func reviewedDecision(for candidateID: OwnerTruthRecordID) -> OwnerTruthCandidateDecision? {
        reviewedDecisions[candidateID]
    }

    func fetchOwnerTruthCandidateInbox(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthCandidateInbox, Error>) -> Void
    ) {
        guard self.vaultID == vaultID else {
            completion(.failure(CandidateInboxUIQAClientError.invalidVault))
            return
        }
        do {
            completion(.success(try OwnerTruthCandidateInbox(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthCandidateInbox.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "memoryRevision": currentMemoryRevision,
                    "candidates": pendingCandidateIDs.map { candidateObject($0) },
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func reviewOwnerTruthCandidate(
        vaultID: OwnerTruthVaultID,
        candidateID: OwnerTruthRecordID,
        command: OwnerTruthCandidateReviewCommand,
        completion: @escaping (Result<OwnerTruthCandidateDecisionResult, Error>) -> Void
    ) {
        completion(.failure(CandidateInboxUIQAClientError.invalidReview))
    }

    func previewOwnerTruthCandidateChangeSet(
        vaultID: OwnerTruthVaultID,
        candidateID: OwnerTruthRecordID,
        correctedValue: [String: OwnerTruthJSONValue]?,
        correctedValueSchemaVersion: String?,
        completion: @escaping (Result<OwnerTruthCandidateChangeSetProposal, Error>) -> Void
    ) {
        completion(.failure(CandidateInboxUIQAClientError.invalidReview))
    }

    func previewOwnerTruthCandidateCorrectionChangeSet(
        accountLease: AccountLease,
        vaultID: OwnerTruthVaultID,
        candidateID: OwnerTruthRecordID,
        frozenCorrection: OwnerTruthFrozenCorrectionInput,
        traceID: String,
        completion: @escaping (Result<OwnerTruthCandidateCorrectionPreviewEnvelope, Error>) -> Void
    ) {
        completion(.failure(CandidateInboxUIQAClientError.invalidReview))
    }

    func previewOwnerTruthCandidateChangeSetGroup(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthMemoryChangeSetGroupCommand,
        completion: @escaping (Result<OwnerTruthMemoryChangeSetGroupProposal, Error>) -> Void
    ) {
        previewRequestCount += 1
        guard self.vaultID == vaultID,
              command.selections.map(\.candidateID) == [firstCandidateID, secondCandidateID],
              command.selections.map(\.expectedCandidateVersion)
                == [currentCandidateVersion, currentCandidateVersion],
              command.selections.map(\.action) == [.correct, .reject],
              command.dependencies.count == 1,
              command.dependencies.first?.beforeCandidateID == firstCandidateID,
              command.dependencies.first?.afterCandidateID == secondCandidateID else {
            completion(.failure(CandidateInboxUIQAClientError.invalidReview))
            return
        }
        let correction = command.selections[0]
        guard correction.correctedValue?.count == 1,
              case .string(let statement)? = correction.correctedValue?["statement"],
              statement == correctedStatement,
              correction.correctedValueSchemaVersion == "owner-truth-v5",
              command.selections[1].correctedValue == nil,
              command.selections[1].correctedValueSchemaVersion == nil else {
            completion(.failure(CandidateInboxUIQAClientError.invalidReview))
            return
        }
        lastCorrectionPayloadOnlyPrimaryField = true
        do {
            let proposal = try makeProposal(vaultID: vaultID, command: command)
            lastProposal = proposal
            completion(.success(proposal))
        } catch {
            completion(.failure(error))
        }
    }

    func confirmOwnerTruthCandidateChangeSetGroup(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthMemoryChangeSetGroupCommand,
        expectedProposal: OwnerTruthMemoryChangeSetGroupProposal,
        completion: @escaping (Result<OwnerTruthMemoryChangeSetGroupCommitResult, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              let lastProposal,
              expectedProposal == lastProposal,
              command.expectedMemoryRevision == lastProposal.baseMemoryRevision,
              command.expectedGroupProposalID == lastProposal.proposalID,
              command.expectedGroupProposalHash == lastProposal.proposalHash else {
            completion(.failure(CandidateInboxUIQAClientError.invalidReview))
            return
        }
        confirmationRequestCount += 1
        confirmationCommandIDs.append(command.commandID)
        if mode == .resilience {
            if confirmationRequestCount == 1 {
                deferredFirstConfirmation = completion
                return
            }
            if confirmationRequestCount == 2 {
                generation = 1
                completion(.failure(CandidateRelatedGroupUIQAFailure(
                    ownerTruthBackendStatusCode: 409,
                    ownerTruthBackendErrorCode: "ownerTruthCandidateReviewConflict"
                )))
                return
            }
        }
        if let cachedCommitResult {
            completion(.success(cachedCommitResult))
            return
        }
        do {
            let result = try makeCommitResult(proposal: lastProposal)
            // Mutate only after the full typed terminal response is valid.
            // This models the all-or-nothing server boundary for the UIKit path.
            pendingCandidateIDs.removeAll()
            reviewedDecisions = [
                firstCandidateID: .corrected,
                secondCandidateID: .rejected,
            ]
            cachedCommitResult = result
            didCommitAtomically = true
            atomicApplyCount += 1
            completion(.success(result))
        } catch {
            completion(.failure(error))
        }
    }

    func confirmOwnerTruthCandidateChangeSetGroupWrite(
        accountLease: AccountLease,
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthMemoryChangeSetGroupCommand,
        expectedProposal: OwnerTruthMemoryChangeSetGroupProposal,
        completion: @escaping (OwnerTruthMemoryChangeSetGroupReviewTransportOutcome) -> Void
    ) {
        guard mode == .resilience else {
            confirmOwnerTruthCandidateChangeSetGroup(
                vaultID: vaultID,
                command: command,
                expectedProposal: expectedProposal
            ) { completion(.classify($0)) }
            return
        }
        guard self.vaultID == vaultID,
              let lastProposal,
              expectedProposal == lastProposal,
              command.expectedMemoryRevision == lastProposal.baseMemoryRevision,
              command.expectedGroupProposalID == lastProposal.proposalID,
              command.expectedGroupProposalHash == lastProposal.proposalHash else {
            completion(.notSent(CandidateInboxUIQAClientError.invalidReview))
            return
        }
        confirmationRequestCount += 1
        confirmationCommandIDs.append(command.commandID)
        if confirmationRequestCount == 1 {
            // This synthetic branch deliberately never starts transport, so a
            // retry is safe. Post-send ambiguity uses the separate read-only
            // decision-result recovery tests and is never mapped here.
            deferredFirstWriteConfirmation = completion
            return
        }
        if confirmationRequestCount == 2 {
            generation = 1
            completion(.serverRejected(CandidateRelatedGroupUIQAFailure(
                ownerTruthBackendStatusCode: 409,
                ownerTruthBackendErrorCode: "ownerTruthCandidateReviewConflict"
            )))
            return
        }
        do {
            let result = try makeCommitResult(proposal: lastProposal)
            pendingCandidateIDs.removeAll()
            reviewedDecisions = [
                firstCandidateID: .corrected,
                secondCandidateID: .rejected,
            ]
            cachedCommitResult = result
            didCommitAtomically = true
            atomicApplyCount += 1
            completion(.committed(result))
        } catch {
            completion(.notSent(error))
        }
    }

    func completeDeferredFirstConfirmationWithTimeout() {
        if let completion = deferredFirstWriteConfirmation {
            deferredFirstWriteConfirmation = nil
            completion(.notSent(URLError(.notConnectedToInternet)))
            return
        }
        let completion = deferredFirstConfirmation
        deferredFirstConfirmation = nil
        completion?(.failure(URLError(.timedOut)))
    }

    func fetchOwnerTruthCandidateReviewHistory(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthCandidateReviewHistory, Error>) -> Void
    ) {
        guard self.vaultID == vaultID, didCommitAtomically else {
            completion(.failure(CandidateInboxUIQAClientError.invalidReview))
            return
        }
        do {
            let reviews: [[String: Any]] = [
                [
                    "candidate": candidateObject(firstCandidateID, statementOverride: correctedStatement),
                    "decision": OwnerTruthCandidateDecision.corrected.rawValue,
                    "decidedAt": "2026-09-08T10:30:00Z",
                    "memoryActivation": [
                        "status": OwnerTruthCandidateMemoryActivationStatus.current.rawValue,
                        "memoryId": formalMemoryID,
                        "memoryVersionId": formalMemoryVersionID,
                        "memoryVersion": 1,
                    ],
                ],
                [
                    "candidate": candidateObject(secondCandidateID),
                    "decision": OwnerTruthCandidateDecision.rejected.rawValue,
                    "decidedAt": "2026-09-08T10:30:01Z",
                    "memoryActivation": [
                        "status": OwnerTruthCandidateMemoryActivationStatus.notApplicable.rawValue,
                        "memoryId": NSNull(),
                        "memoryVersionId": NSNull(),
                        "memoryVersion": NSNull(),
                    ],
                ],
            ]
            completion(.success(try OwnerTruthCandidateReviewHistory(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthCandidateReviewHistory.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "reviews": reviews,
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func fetchOwnerTruthMemoryVersionHistory(
        vaultID: OwnerTruthVaultID,
        memoryID: OwnerTruthRecordID,
        completion: @escaping (Result<OwnerTruthMemoryVersionHistory, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              didCommitAtomically,
              memoryID.rawValue.uuidString.lowercased() == formalMemoryID else {
            completion(.failure(CandidateInboxUIQAClientError.invalidReview))
            return
        }
        do {
            completion(.success(try OwnerTruthMemoryVersionHistory(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthMemoryVersionHistory.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "memoryKind": OwnerTruthMemoryKind.knowledge.rawValue,
                    "perspectiveType": OwnerTruthPerspectiveType.firstPerson.rawValue,
                    "epistemicStatus": OwnerTruthEpistemicStatus.recalled.rawValue,
                    "sensitivity": OwnerTruthSensitivityLevel.standard.rawValue,
                    "memoryStatus": "active",
                    "versions": [[
                        "versionNumber": 1,
                        "status": OwnerTruthMemoryVersionHistoryStatus.current.rawValue,
                        "decision": OwnerTruthCandidateDecision.corrected.rawValue,
                        "contentSchemaVersion": "owner-truth-v5",
                        "content": ["statement": correctedStatement],
                        "sourceCount": 1,
                        "createdAt": "2026-09-08T10:30:00Z",
                    ]],
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    private var formalMemoryID: String {
        "00000000-0000-0000-0000-000000000321"
    }

    private var formalMemoryVersionID: String {
        "00000000-0000-0000-0000-000000000322"
    }

    private func candidateObject(
        _ candidateID: OwnerTruthRecordID,
        statementOverride: String? = nil
    ) -> [String: Any] {
        let isFirst = candidateID == firstCandidateID
        let statement = statementOverride ?? (isFirst
            ? "我在 2016 年从 A 大学计算机专业毕业。"
            : "毕业后我在上海从事软件研发工作。")
        let people: [[String: Any]] = [[
            "value": "外公",
            "evidenceMode": "ownerStated",
            "confidence": 1.0,
        ]]
        let places: [[String: Any]] = [[
            "value": "杭州",
            "evidenceMode": "inferred",
            "confidence": 0.72,
        ]]
        let facets: [String: Any] = [
            "people": people,
            "time": [[String: Any]](),
            "places": places,
            "relationships": [[String: Any]](),
            "emotions": [[String: Any]](),
            "values": [[String: Any]](),
            "personality": [[String: Any]](),
            "habits": [[String: Any]](),
            "goals": [[String: Any]](),
            "identity": [[String: Any]](),
            "reflections": [[String: Any]](),
            "confidence": 0.88,
        ]
        let content: [String: Any] = [
            "statement": statement,
            "facets": facets,
        ]
        let contentHash = String(repeating: isFirst ? "c" : "d", count: 64)
        let proposalHash = String(repeating: isFirst ? "e" : "f", count: 64)
        return [
            "candidateId": candidateID.rawValue.uuidString.lowercased(),
            "sourceId": sourceID,
            "memoryKind": OwnerTruthMemoryKind.knowledge.rawValue,
            "perspectiveType": OwnerTruthPerspectiveType.firstPerson.rawValue,
            "epistemicStatus": OwnerTruthEpistemicStatus.recalled.rawValue,
            "sensitivity": OwnerTruthSensitivityLevel.standard.rawValue,
            "contentSchemaVersion": "owner-truth-v5",
            "content": content,
            "contentHash": contentHash,
            "sourceRefs": [["sourceId": sourceID, "sourceVersion": 1]],
            "reviewMode": "single",
            "candidateVersion": currentCandidateVersion,
            "proposedChangeSet": changeSetPayload(
                candidateID: candidateID,
                content: content,
                contentHash: contentHash,
                proposalHash: proposalHash
            ),
        ]
    }

    private func changeSetPayload(
        candidateID: OwnerTruthRecordID,
        content: [String: Any],
        contentHash: String,
        proposalHash: String
    ) -> [String: Any] {
        let isFirst = candidateID == firstCandidateID
        return [
            "schemaVersion": OwnerTruthCandidateChangeSetProposal.schemaVersion,
            "proposalId": isFirst
                ? "00000000-0000-0000-0000-000000000314"
                : "00000000-0000-0000-0000-000000000315",
            "proposalHash": proposalHash,
            "candidateContentHash": contentHash,
            "candidateVersion": currentCandidateVersion,
            "changeSetId": isFirst
                ? "00000000-0000-0000-0000-000000000316"
                : "00000000-0000-0000-0000-000000000317",
            "baseMemoryRevision": currentMemoryRevision,
            "operations": [changeSetOperation(content: content)],
            "dependencies": [],
        ]
    }

    private func changeSetOperation(content: [String: Any]) -> [String: Any] {
        [
            "operationIndex": 0,
            "operationKind": "add",
            "targetMemoryId": NSNull(),
            "targetMemoryVersionId": NSNull(),
            "targetMemoryVersion": NSNull(),
            "reason": "newFact",
            "changedFields": ["content"],
            "factDiff": [
                "before": NSNull(),
                "after": content,
                "candidate": content,
                "changedFields": [[
                    "path": "content",
                    "before": NSNull(),
                    "after": content,
                ]],
                "evidence": [
                    "beforeCount": 0,
                    "candidateCount": 1,
                    "afterCount": 1,
                    "addedCount": 1,
                ],
            ],
            "anticipatedActivation": "create",
        ]
    }

    private func makeProposal(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthMemoryChangeSetGroupCommand
    ) throws -> OwnerTruthMemoryChangeSetGroupProposal {
        let members: [[String: Any]] = command.selections.enumerated().map { index, selection in
            let candidate = candidateObject(selection.candidateID)
            let originalContent = candidate["content"] as? [String: Any] ?? [:]
            let afterContent: [String: Any]
            if selection.action == .correct,
               let correctedValue = selection.correctedValue {
                afterContent = correctedValue.mapValues(\.backendJSONObject)
            } else {
                afterContent = originalContent
            }
            let contentHash = candidate["contentHash"] as? String ?? ""
            let proposalHash = candidate["proposedChangeSet"] as? [String: Any]
            let candidateProposalHash = proposalHash?["proposalHash"] as? String ?? ""
            return [
                "operationIndex": index,
                "candidateId": selection.candidateID.rawValue.uuidString.lowercased(),
                "action": selection.action.rawValue,
                "reasonCode": selection.reasonCode,
                "candidateVersion": selection.expectedCandidateVersion,
                "proposedChangeSet": [
                    "schemaVersion": OwnerTruthCandidateChangeSetProposal.schemaVersion,
                    "proposalId": memberProposalID(index: index),
                    "proposalHash": candidateProposalHash,
                    "candidateContentHash": contentHash,
                    "candidateVersion": selection.expectedCandidateVersion,
                    "changeSetId": memberChangeSetID(index: index),
                    "baseMemoryRevision": currentMemoryRevision,
                    "operations": [selection.action == .correct
                        ? correctionChangeSetOperation(content: afterContent)
                        : changeSetOperation(content: afterContent)],
                    "dependencies": [],
                ],
                "anticipatedOutcome": "created",
                "appliedMemoryRevision": currentMemoryRevision + 1 + index,
            ]
        }
        return try OwnerTruthMemoryChangeSetGroupProposal(
            backendJSONObject: [
                "schemaVersion": OwnerTruthMemoryChangeSetGroupProposal.schemaVersion,
                "groupProposalId": groupProposalID,
                "groupProposalHash": String(
                    repeating: generation == 0 ? "a" : "b",
                    count: 64
                ),
                "vaultId": vaultID.rawValue,
                "baseMemoryRevision": currentMemoryRevision,
                "members": members,
                "dependencies": command.dependencies.map(\.backendPayload),
            ],
            expectedVaultID: vaultID
        )
    }

    private func correctionChangeSetOperation(
        content: [String: Any]
    ) -> [String: Any] {
        let statement = content["statement"] as? String ?? correctedStatement
        let before: [String: Any] = [
            "statement": statement,
            "facets": [
                "habits": [[
                    "value": "喜欢清淡饮食",
                    "evidenceMode": "inferred",
                    "confidence": 0.721,
                ]],
            ],
            "qualifiers": [
                "validTime": [
                    "expression": "2016年",
                    "precision": "year",
                ],
            ],
        ]
        let after: [String: Any] = [
            "statement": statement,
            "facets": [
                "habits": [[
                    "value": "喜欢清淡饮食",
                    "evidenceMode": "inferred",
                    "confidence": 0.724,
                ]],
            ],
            "qualifiers": [
                "validTime": [
                    "expression": "2018年",
                    "precision": "year",
                ],
            ],
        ]
        return [
            "operationIndex": 0,
            "operationKind": "correct",
            "targetMemoryId": formalMemoryID,
            "targetMemoryVersionId": formalMemoryVersionID,
            "targetMemoryVersion": 1,
            "reason": "ownerCorrection",
            "changedFields": ["content"],
            "factDiff": [
                "before": before,
                "after": after,
                "candidate": after,
                "changedFields": [[
                    "path": "content",
                    "before": before,
                    "after": after,
                ]],
                "evidence": [
                    "beforeCount": 1,
                    "candidateCount": 1,
                    "afterCount": 2,
                    "addedCount": 1,
                ],
            ],
            "anticipatedActivation": "revise",
        ]
    }

    private var groupProposalID: String {
        generation == 0
            ? "00000000-0000-0000-0000-000000000320"
            : "00000000-0000-0000-0000-000000000330"
    }

    private func memberProposalID(index: Int) -> String {
        let suffix = generation == 0
            ? (index == 0 ? 318 : 319)
            : (index == 0 ? 331 : 332)
        return String(format: "00000000-0000-0000-0000-%012d", suffix)
    }

    private func memberChangeSetID(index: Int) -> String {
        let suffix = generation == 0
            ? (index == 0 ? 323 : 324)
            : (index == 0 ? 333 : 334)
        return String(format: "00000000-0000-0000-0000-%012d", suffix)
    }

    private func makeCommitResult(
        proposal: OwnerTruthMemoryChangeSetGroupProposal
    ) throws -> OwnerTruthMemoryChangeSetGroupCommitResult {
        let payload: [String: Any] = [
            "schemaVersion": OwnerTruthMemoryChangeSetGroupCommitResult.schemaVersion,
            "status": OwnerTruthCommandOutcome.created.rawValue,
            "groupReceiptId": "00000000-0000-0000-0000-000000000325",
            "groupProposalId": proposal.proposalID.rawValue.uuidString.lowercased(),
            "groupProposalHash": proposal.proposalHash,
            "baseMemoryRevision": proposal.baseMemoryRevision,
            "appliedMemoryRevision": proposal.baseMemoryRevision + 1,
            "members": proposal.members.enumerated().map { index, member in
                let activatesMemory = member.action != .reject
                return [
                    "candidateId": member.candidateID.rawValue.uuidString.lowercased(),
                    "receiptId": index == 0
                        ? "00000000-0000-0000-0000-000000000326"
                        : "00000000-0000-0000-0000-000000000327",
                    "decision": member.action.terminalDecision.rawValue,
                    "activationOutcome": activatesMemory
                        ? OwnerTruthMemoryActivationOutcome.created.rawValue
                        : OwnerTruthMemoryActivationOutcome.notApplicable.rawValue,
                    "memoryId": activatesMemory ? formalMemoryID : NSNull(),
                    "memoryVersionId": activatesMemory ? formalMemoryVersionID : NSNull(),
                    "memoryVersion": activatesMemory ? 1 : NSNull(),
                ] as [String: Any]
            },
            "projectionEffectCount": 1,
        ]
        return try OwnerTruthMemoryChangeSetGroupCommitResult(
            backendJSONObject: payload,
            expectedProposal: proposal
        )
    }
}

struct OwnerTruthInterviewCandidateReviewUIQASmokeResult: Codable {
    static let fileName = "owner-truth-interview-candidate-review-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let batchCandidateVisible: Bool
    let singleCandidateVisible: Bool
    let batchReceiptConsumed: Bool
    let singleReceiptConsumed: Bool
    let memoryVersionCreated: Bool
    let allCandidatesRemoved: Bool
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthInterviewCandidateReviewUIQASmoke {
    static let reviewBatchID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000261")!
    )

    static func makeViewController(
        accountLease: AccountLease
    ) -> OwnerTruthInterviewCandidateReviewViewController {
        let client = InterviewCandidateReviewUIQAClient(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            reviewBatchID: reviewBatchID
        )
        let controller = OwnerTruthInterviewCandidateReviewViewController(
            accountLease: accountLease,
            reviewBatchID: reviewBatchID,
            client: client,
            qaGateEnabled: { OwnerTruthCandidateReviewQAGate.isEnabled }
        )
        let scenario = InterviewCandidateReviewUIQAScenario()
        controller.onViewStateRendered = { [weak controller] state in
            scenario.consume(state, controller: controller)
        }
        return controller
    }

    static func writeFailure(_ reason: String) {
        let result = OwnerTruthInterviewCandidateReviewUIQASmokeResult(
            completed: false,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            batchCandidateVisible: false,
            singleCandidateVisible: false,
            batchReceiptConsumed: false,
            singleReceiptConsumed: false,
            memoryVersionCreated: false,
            allCandidatesRemoved: false,
            launchArguments: [
                QALaunchScenario.ownerTruthInterviewCandidateReviewSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: reason
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewCandidateReviewSmoke failed result=\(resultURL.path) reason=\(reason)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewCandidateReviewSmoke failed reason=\(reason) write=\(error.localizedDescription)")
        }
    }
}

private final class InterviewCandidateReviewUIQAScenario {
    private var didWrite = false
    private var didSubmitBatch = false
    private var didSubmitSingle = false
    private var batchCandidateVisible = false
    private var singleCandidateVisible = false
    private var batchReceiptConsumed = false
    private var singleReceiptConsumed = false
    private var memoryVersionCreated = false

    func consume(
        _ state: OwnerTruthInterviewCandidateReviewViewState,
        controller: OwnerTruthInterviewCandidateReviewViewController?
    ) {
        if case .ready = state.phase,
           !didSubmitBatch,
           let firstBatchItem = state.batchItems.first {
            batchCandidateVisible = !firstBatchItem.proposalPreview.isEmpty
            singleCandidateVisible = !state.singleItems.isEmpty
            didSubmitBatch = true
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQAAcceptFirstBatchCandidate()
            }
            return
        }

        if case .ready = state.phase,
           state.notice == .batchAccepted,
           !didSubmitSingle,
           let receipt = state.latestReceipt,
           !receipt.memoryVersionCreated,
           !state.singleItems.isEmpty {
            batchReceiptConsumed = true
            memoryVersionCreated = memoryVersionCreated || receipt.memoryVersionCreated
            didSubmitSingle = true
            DispatchQueue.main.async { [weak controller] in
                controller?.runUIQARejectFirstSingleCandidate()
            }
            return
        }

        guard !didWrite,
              case .empty = state.phase,
              state.notice == .singleRejected,
              let receipt = state.latestReceipt,
              !receipt.memoryVersionCreated,
              state.batchItems.isEmpty,
              state.singleItems.isEmpty else {
            return
        }

        didWrite = true
        singleReceiptConsumed = true
        memoryVersionCreated = memoryVersionCreated || receipt.memoryVersionCreated
        let result = OwnerTruthInterviewCandidateReviewUIQASmokeResult(
            completed: OwnerTruthCandidateReviewQAGate.isEnabled
                && didSubmitBatch
                && didSubmitSingle
                && batchCandidateVisible
                && singleCandidateVisible
                && batchReceiptConsumed
                && singleReceiptConsumed
                && !memoryVersionCreated,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            batchCandidateVisible: batchCandidateVisible,
            singleCandidateVisible: singleCandidateVisible,
            batchReceiptConsumed: batchReceiptConsumed,
            singleReceiptConsumed: singleReceiptConsumed,
            memoryVersionCreated: memoryVersionCreated,
            allCandidatesRemoved: state.batchItems.isEmpty && state.singleItems.isEmpty,
            launchArguments: [
                QALaunchScenario.ownerTruthInterviewCandidateReviewSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: nil
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewCandidateReviewSmoke completed result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewCandidateReviewSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }
}

private final class InterviewCandidateReviewUIQAClient: OwnerTruthInterviewCandidateReviewClient {
    private let vaultID: OwnerTruthVaultID?
    private let reviewBatchID: OwnerTruthRecordID
    private let batchCandidateID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000262")!
    )
    private let singleCandidateID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000263")!
    )
    private var batchCandidatePending = true
    private var singleCandidatePending = true

    init(vaultID: OwnerTruthVaultID?, reviewBatchID: OwnerTruthRecordID) {
        self.vaultID = vaultID
        self.reviewBatchID = reviewBatchID
    }

    func fetchOwnerTruthInterviewCandidateReview(
        vaultID: OwnerTruthVaultID,
        reviewBatchID: OwnerTruthRecordID,
        completion: @escaping (Result<OwnerTruthInterviewCandidateReviewBatch, Error>) -> Void
    ) {
        guard self.vaultID == vaultID, self.reviewBatchID == reviewBatchID else {
            completion(.failure(InterviewCandidateReviewUIQAClientError.invalidVault))
            return
        }
        do {
            let batchCandidates: [[String: Any]] = batchCandidatePending ? [candidateJSONObject(
                candidateID: batchCandidateID,
                reviewPath: .batch,
                sensitivity: .standard,
                summary: "在院子里听家人讲故事"
            )] : []
            let singleCandidates: [[String: Any]] = singleCandidatePending ? [candidateJSONObject(
                candidateID: singleCandidateID,
                reviewPath: .single,
                sensitivity: .sensitive,
                summary: "需要明确确认的家庭往事"
            )] : []
            let readiness = batchCandidates.isEmpty && singleCandidates.isEmpty
                ? OwnerTruthInterviewCandidateReviewReadiness.noCandidates
                : .reviewReady
            let batch = try OwnerTruthInterviewCandidateReviewBatch(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewCandidateReviewBatch.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "review": [
                        "schemaVersion": OwnerTruthInterviewCandidateReviewBatch.compositionSchemaVersion,
                        "reviewBatchId": reviewBatchID.rawValue.uuidString,
                        "admissionId": "00000000-0000-0000-0000-000000000264",
                        "sourceId": "00000000-0000-0000-0000-000000000265",
                        "sourceVersion": 1,
                        "authorityEpoch": 0,
                        "readiness": readiness.rawValue,
                        "latestExtractionStatus": "succeeded",
                        "batchCandidateCount": batchCandidates.count,
                        "singleCandidateCount": singleCandidates.count,
                    ],
                    "batchCandidates": batchCandidates,
                    "singleCandidates": singleCandidates,
                ],
                expectedVaultID: vaultID,
                expectedReviewBatchID: reviewBatchID
            )
            completion(.success(batch))
        } catch {
            completion(.failure(error))
        }
    }

    func acceptOwnerTruthInterviewCandidateBatch(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewCandidateBatchAcceptCommand,
        completion: @escaping (Result<OwnerTruthInterviewCandidateBatchAcceptResult, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              command.reviewBatchID == reviewBatchID,
              batchCandidatePending,
              command.selections.count == 1,
              command.selections.first?.candidateID == batchCandidateID,
              command.selections.first?.expectedCandidateVersion == 1 else {
            completion(.failure(InterviewCandidateReviewUIQAClientError.invalidBatchDecision))
            return
        }
        batchCandidatePending = false
        do {
            let result = try OwnerTruthInterviewCandidateBatchAcceptResult(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewCandidateBatchAcceptResult.schemaVersion,
                    "status": OwnerTruthCommandOutcome.created.rawValue,
                    "batchDecisionId": "00000000-0000-0000-0000-000000000266",
                    "reviewBatchId": reviewBatchID.rawValue.uuidString,
                    "acceptedCandidateCount": 1,
                    "receipts": [[
                        "receiptId": "00000000-0000-0000-0000-000000000267",
                        "candidateId": batchCandidateID.rawValue.uuidString,
                        "decision": OwnerTruthCandidateDecision.accepted.rawValue,
                        "candidateVersion": 2,
                        "correctedValueId": NSNull(),
                    ]],
                    "memoryActivation": [
                        "status": OwnerTruthMemoryActivationOutcome.notApplicable.rawValue,
                        "memoryVersionCreated": false,
                    ],
                ],
                expectedCommand: command
            )
            completion(.success(result))
        } catch {
            completion(.failure(error))
        }
    }

    func reviewOwnerTruthInterviewCandidateSingle(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewCandidateSingleReviewCommand,
        completion: @escaping (Result<OwnerTruthInterviewCandidateSingleReviewResult, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              command.reviewBatchID == reviewBatchID,
              singleCandidatePending,
              command.candidateID == singleCandidateID,
              command.review.action == .reject,
              command.review.expectedCandidateVersion == 1 else {
            completion(.failure(InterviewCandidateReviewUIQAClientError.invalidSingleDecision))
            return
        }
        singleCandidatePending = false
        do {
            let result = try OwnerTruthInterviewCandidateSingleReviewResult(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewCandidateSingleReviewResult.schemaVersion,
                    "status": OwnerTruthCommandOutcome.created.rawValue,
                    "batchDecisionId": "00000000-0000-0000-0000-000000000268",
                    "reviewBatchId": reviewBatchID.rawValue.uuidString,
                    "receipt": [
                        "receiptId": "00000000-0000-0000-0000-000000000269",
                        "candidateId": singleCandidateID.rawValue.uuidString,
                        "decision": OwnerTruthCandidateDecision.rejected.rawValue,
                        "candidateVersion": 2,
                        "correctedValueId": NSNull(),
                    ],
                    "memoryActivation": [
                        "status": OwnerTruthMemoryActivationOutcome.notApplicable.rawValue,
                        "memoryVersionCreated": false,
                    ],
                ],
                expectedCommand: command
            )
            completion(.success(result))
        } catch {
            completion(.failure(error))
        }
    }

    private func candidateJSONObject(
        candidateID: OwnerTruthRecordID,
        reviewPath: OwnerTruthInterviewCandidateReviewPath,
        sensitivity: OwnerTruthSensitivityLevel,
        summary: String
    ) -> [String: Any] {
        [
            "candidateId": candidateID.rawValue.uuidString,
            "sourceId": "00000000-0000-0000-0000-000000000265",
            "memoryKind": OwnerTruthMemoryKind.experience.rawValue,
            "perspectiveType": OwnerTruthPerspectiveType.firstPerson.rawValue,
            "epistemicStatus": OwnerTruthEpistemicStatus.recalled.rawValue,
            "sensitivity": sensitivity.rawValue,
            "contentSchemaVersion": "owner-truth-candidate-content-v1",
            "content": ["summary": summary],
            "contentHash": "uiqa-interview-candidate-\(candidateID.rawValue.uuidString)",
            "sourceRefs": [[
                "sourceId": "00000000-0000-0000-0000-000000000265",
                "sourceVersion": 1,
            ]],
            "reviewMode": reviewPath.rawValue,
            "candidateVersion": 1,
            "extractionId": "00000000-0000-0000-0000-000000000270",
            "reviewPath": reviewPath.rawValue,
        ]
    }
}

private enum InterviewCandidateReviewUIQAClientError: Error {
    case invalidVault
    case invalidBatchDecision
    case invalidSingleDecision
}
#endif

/// Default-off, read-only M0-B navigation surface. It deliberately renders
/// only confirmed aggregate counts; raw memory, Source, thread and policy data
/// remain inside the Owner Truth boundary.
final class OwnerTruthLifeMapViewController: UIViewController {
    private let useCase: OwnerTruthLifeMapPresentationUseCase
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let summaryLabel = UILabel()
    private let detailLabel = UILabel()
    private let dimensionStack = UIStackView()

    init(
        accountLease: AccountLease,
        client: OwnerTruthLifeMapPresentationClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        releasePolicyAvailable: @escaping () -> Bool
    ) {
        useCase = OwnerTruthLifeMapPresentationUseCase(
            accountLease: accountLease,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "人生地图"
        view.backgroundColor = DJDesignTokens.Color.background
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "arrow.clockwise"),
            style: .plain,
            target: self,
            action: #selector(refreshTapped)
        )
        navigationItem.rightBarButtonItem?.accessibilityLabel = "刷新人生地图"
        configureView()
        configureUseCase()
        render(useCase.viewState)
        useCase.refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
    }

    private func configureView() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.spacing = 14
        stackView.isLayoutMarginsRelativeArrangement = true
        stackView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 24,
            leading: DJDesignTokens.Spacing.page,
            bottom: 28,
            trailing: DJDesignTokens.Spacing.page
        )
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        summaryLabel.font = DJDesignTokens.Font.title(22)
        summaryLabel.textColor = DJDesignTokens.Color.textPrimary
        summaryLabel.numberOfLines = 0
        summaryLabel.accessibilityIdentifier = "owner-truth-life-map-summary"

        detailLabel.font = DJDesignTokens.Font.body(15)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        detailLabel.accessibilityIdentifier = "owner-truth-life-map-detail"

        dimensionStack.axis = .vertical
        dimensionStack.alignment = .fill
        dimensionStack.spacing = 10
        dimensionStack.accessibilityIdentifier = "owner-truth-life-map-dimensions"

        stackView.addArrangedSubview(summaryLabel)
        stackView.addArrangedSubview(detailLabel)
        stackView.addArrangedSubview(dimensionStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            if Thread.isMainThread {
                self?.render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthLifeMapPresentationViewState) {
        clearDimensionRows()
        navigationItem.rightBarButtonItem?.isEnabled = state.phase != .loading

        switch state.phase {
        case .idle, .loading:
            summaryLabel.text = "正在整理已确认的故事线索"
            detailLabel.text = "这里只回顾你已确认的内容，不展示完成度。"
        case .ready:
            guard let presentation = state.presentation else {
                renderUnavailable()
                return
            }
            if presentation.storyCount == 0 {
                summaryLabel.text = "还没有可回顾的故事线索"
                detailLabel.text = "当你确认新的故事片段后，它会在这里形成清晰的脉络。"
            } else {
                summaryLabel.text = "已整理 \(presentation.storyCount) 条故事线索"
                detailLabel.text = presentation.associatedStoryCount > 0
                    ? "其中 \(presentation.associatedStoryCount) 处关联帮助你回顾不同阶段的故事。"
                    : "你可以从不同方面回顾已经确认的故事。"
            }
            presentation.dimensions.forEach { dimensionStack.addArrangedSubview(dimensionRow(for: $0)) }
        case .rebuilding:
            summaryLabel.text = "正在更新人生地图"
            detailLabel.text = "已确认的内容整理完成后会显示在这里。"
        case .unavailable:
            renderUnavailable()
        case .failed:
            summaryLabel.text = "暂时无法读取人生地图"
            detailLabel.text = "请稍后刷新重试。"
        }
    }

    private func renderUnavailable() {
        summaryLabel.text = "人生地图暂不可用"
        detailLabel.text = "当前不会显示不完整或过期的故事线索。"
    }

    private func dimensionRow(for dimension: OwnerTruthLifeMapDimension) -> UIView {
        let container = UIStackView()
        container.axis = .vertical
        container.alignment = .fill
        container.spacing = 4
        container.isLayoutMarginsRelativeArrangement = true
        container.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 14,
            leading: 14,
            bottom: 14,
            trailing: 14
        )
        container.backgroundColor = DJDesignTokens.Color.surface
        container.layer.cornerRadius = 10

        let title = UILabel()
        title.font = DJDesignTokens.Font.body(16)
        title.textColor = DJDesignTokens.Color.textPrimary
        title.text = dimension.dimension.lifeMapTitle

        let detail = UILabel()
        detail.font = DJDesignTokens.Font.body(14)
        detail.textColor = DJDesignTokens.Color.textSecondary
        detail.numberOfLines = 0
        detail.text = dimension.confirmedEvidenceCount == 0
            ? "还没有已确认的线索"
            : "已确认 \(dimension.confirmedEvidenceCount) 条线索"

        container.addArrangedSubview(title)
        container.addArrangedSubview(detail)
        return container
    }

    private func clearDimensionRows() {
        dimensionStack.arrangedSubviews.forEach { view in
            dimensionStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
    }

    @objc private func refreshTapped() {
        useCase.refresh()
    }

    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    var renderedSummaryForUIQA: String {
        summaryLabel.text ?? ""
    }

    var renderedDetailForUIQA: String {
        detailLabel.text ?? ""
    }

    var renderedDimensionCountForUIQA: Int {
        dimensionStack.arrangedSubviews.count
    }
    #endif
}

private extension OwnerTruthKnowledgeRecommendationDimension {
    var lifeMapTitle: String {
        switch self {
        case .lifeStage:
            return "人生阶段"
        case .importantPeople:
            return "重要的人"
        case .keyDecisions:
            return "关键决定"
        case .professionalExperience:
            return "职业经历"
        case .values:
            return "价值与感受"
        case .aspirationsAndBoundaries:
            return "愿望与边界"
        }
    }
}

#if UI_QA_SIMULATOR && targetEnvironment(simulator)

/// In-memory preview only. It verifies the default-off read surface without
/// granting a release policy, reading a backend response, or showing raw
/// Owner Truth fields in a simulator screenshot.
enum OwnerTruthLifeMapPresentationUIQASmoke {
    static func run(
        accountLease: AccountLease,
        navigationController: UINavigationController,
        completion: @escaping ([String: Any]) -> Void
    ) {
        guard let vaultID = OwnerTruthVaultID(accountLease.vaultId) else {
            completion([
                "completed": false,
                "failureReason": "invalidVault",
            ])
            return
        }

        let client = FixtureClient(vaultID: vaultID)
        let controller = OwnerTruthLifeMapViewController(
            accountLease: accountLease,
            client: client,
            releasePolicyAvailable: { true }
        )
        navigationController.setViewControllers([controller], animated: false)
        controller.loadViewIfNeeded()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let visibleText = [
                controller.renderedSummaryForUIQA,
                controller.renderedDetailForUIQA,
            ].joined(separator: " ")
            let privateFieldsRendered = visibleText.localizedCaseInsensitiveContains("source")
                || visibleText.localizedCaseInsensitiveContains("thread")
                || visibleText.localizedCaseInsensitiveContains("policy")
                || visibleText.contains("memoryVersionId")
            let dimensionCount = controller.renderedDimensionCountForUIQA
            let completed = client.requestCount == 1
                && controller.title == "人生地图"
                && controller.renderedSummaryForUIQA == "已整理 2 条故事线索"
                && dimensionCount == OwnerTruthKnowledgeRecommendationDimension.allCases.count
                && !privateFieldsRendered
                && !visibleText.contains("%")

            completion([
                "completed": completed,
                "requestCount": client.requestCount,
                "storyCount": 2,
                "dimensionCount": dimensionCount,
                "privateFieldsRendered": privateFieldsRendered,
                "completionPercentageRendered": visibleText.contains("%"),
                "inMemoryPreview": true,
                "releasePolicyBypassedForPreview": true,
                "backendNetworkStarted": false,
                "persistentInterviewWriteStarted": false,
                "publicRouteChanged": false,
                "launchArguments": [
                    QALaunchScenario.ownerTruthLifeMapPresentationSmoke.rawValue,
                ],
            ])
        }
    }

    private final class FixtureClient: OwnerTruthLifeMapPresentationClient {
        private let vaultID: OwnerTruthVaultID
        private(set) var requestCount = 0

        init(vaultID: OwnerTruthVaultID) {
            self.vaultID = vaultID
        }

        func fetchOwnerTruthLifeMapPresentation(
            vaultID: OwnerTruthVaultID,
            completion: @escaping (Result<OwnerTruthLifeMapPresentation, Error>) -> Void
        ) {
            guard vaultID == self.vaultID else {
                completion(.failure(OwnerTruthRemoteContractError.invalidLifeMapPresentation("vault mismatch")))
                return
            }
            requestCount += 1
            do {
                completion(.success(try OwnerTruthLifeMapPresentation(
                    backendJSONObject: [
                        "schemaVersion": OwnerTruthLifeMapPresentation.schemaVersion,
                        "vaultId": vaultID.rawValue,
                        "lifeMap": [
                            "state": "ready",
                            "storyCount": 2,
                            "associatedStoryCount": 1,
                            "dimensions": OwnerTruthKnowledgeRecommendationDimension.allCases.enumerated().map {
                                index,
                                dimension in
                                [
                                    "dimension": dimension.rawValue,
                                    "confirmedEvidenceCount": dimension == .keyDecisions ? 1 : 0,
                                    "coveredFacetCount": index == 0 ? 1 : 0,
                                    "unfilledFacetCount": max(0, dimension.facetOrder.count - (index == 0 ? 1 : 0)),
                                    "relatedStoryCount": index == 0 ? 1 : 0,
                                ]
                            },
                        ],
                    ],
                    expectedVaultID: vaultID
                )))
            } catch {
                completion(.failure(error))
            }
        }
    }
}

#endif

/// Default-off, Owner-only recall tool. It is intentionally a secondary
/// reader: users can revisit confirmed memory previews without creating a
/// parallel editable memory store or exposing internal retrieval evidence.
final class OwnerTruthMemorySearchViewController: UIViewController {
    private let useCase: OwnerTruthMemorySearchPresentationUseCase
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let introductionLabel = UILabel()
    private let queryTextField = UITextField()
    private let searchButton = UIButton(type: .system)
    private let statusLabel = UILabel()
    private let detailLabel = UILabel()
    private let resultsStack = UIStackView()

    init(
        accountLease: AccountLease,
        client: OwnerTruthMemorySearchPresentationClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        releasePolicyAvailable: @escaping () -> Bool
    ) {
        useCase = OwnerTruthMemorySearchPresentationUseCase(
            accountLease: accountLease,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            releasePolicyAvailable: releasePolicyAvailable
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "回顾检索"
        view.backgroundColor = DJDesignTokens.Color.background
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "arrow.clockwise"),
            style: .plain,
            target: self,
            action: #selector(refreshTapped)
        )
        navigationItem.rightBarButtonItem?.accessibilityLabel = "重新检索"
        configureView()
        configureUseCase()
        render(useCase.viewState)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
    }

    private func configureView() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.spacing = 14
        stackView.isLayoutMarginsRelativeArrangement = true
        stackView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 24,
            leading: DJDesignTokens.Spacing.page,
            bottom: 28,
            trailing: DJDesignTokens.Spacing.page
        )
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        introductionLabel.text = "输入一个词或一句回忆，只回顾你已确认的内容。"
        introductionLabel.font = DJDesignTokens.Font.body(15)
        introductionLabel.textColor = DJDesignTokens.Color.textSecondary
        introductionLabel.numberOfLines = 0

        queryTextField.placeholder = "例如：童年、第一次工作"
        queryTextField.font = DJDesignTokens.Font.body(16)
        queryTextField.textColor = DJDesignTokens.Color.textPrimary
        queryTextField.backgroundColor = DJDesignTokens.Color.surface
        queryTextField.layer.cornerRadius = 10
        queryTextField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        queryTextField.leftViewMode = .always
        queryTextField.returnKeyType = .search
        queryTextField.autocorrectionType = .no
        queryTextField.accessibilityIdentifier = "owner-truth-memory-search-query"
        queryTextField.addTarget(self, action: #selector(searchSubmitted), for: .editingDidEndOnExit)

        var searchConfiguration = UIButton.Configuration.filled()
        searchConfiguration.title = "检索"
        searchConfiguration.baseBackgroundColor = DJDesignTokens.Color.accent
        searchConfiguration.baseForegroundColor = .white
        searchConfiguration.contentInsets = NSDirectionalEdgeInsets(
            top: 11,
            leading: 16,
            bottom: 11,
            trailing: 16
        )
        searchButton.configuration = searchConfiguration
        searchButton.layer.cornerRadius = 10
        searchButton.accessibilityIdentifier = "owner-truth-memory-search-submit"
        searchButton.addTarget(self, action: #selector(searchTapped), for: .touchUpInside)

        let searchRow = UIStackView(arrangedSubviews: [queryTextField, searchButton])
        searchRow.axis = .horizontal
        searchRow.alignment = .fill
        searchRow.spacing = 8
        searchButton.widthAnchor.constraint(equalToConstant: 76).isActive = true
        queryTextField.heightAnchor.constraint(equalToConstant: 46).isActive = true

        statusLabel.font = DJDesignTokens.Font.title(20)
        statusLabel.textColor = DJDesignTokens.Color.textPrimary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-memory-search-status"

        detailLabel.font = DJDesignTokens.Font.body(15)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        detailLabel.accessibilityIdentifier = "owner-truth-memory-search-detail"

        resultsStack.axis = .vertical
        resultsStack.alignment = .fill
        resultsStack.spacing = 10
        resultsStack.accessibilityIdentifier = "owner-truth-memory-search-results"

        [introductionLabel, searchRow, statusLabel, detailLabel, resultsStack].forEach {
            stackView.addArrangedSubview($0)
        }

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            if Thread.isMainThread {
                self?.render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthMemorySearchPresentationViewState) {
        clearResultRows()
        let isLoading = state.phase == .loading
        searchButton.isEnabled = !isLoading
        queryTextField.isEnabled = !isLoading
        navigationItem.rightBarButtonItem?.isEnabled = !isLoading

        switch state.phase {
        case .idle:
            statusLabel.text = "回顾已确认的记忆"
            detailLabel.text = "检索结果只用于帮助你回顾，不会创建或修改任何记忆。"
        case .loading:
            statusLabel.text = "正在回顾已确认的故事线索"
            detailLabel.text = "请稍候。"
        case .ready:
            guard let presentation = state.presentation else {
                renderUnavailable()
                return
            }
            if presentation.results.isEmpty {
                statusLabel.text = "没有找到相关的已确认记忆"
                detailLabel.text = "可以换一个词，或在回响中继续补充新的故事。"
            } else {
                statusLabel.text = "找到 \(presentation.results.count) 条已确认线索"
                detailLabel.text = "以下内容仅供你回顾已经确认的记忆。"
                presentation.results.forEach { resultsStack.addArrangedSubview(resultRow(for: $0)) }
            }
        case .rebuilding:
            statusLabel.text = "正在整理回顾索引"
            detailLabel.text = "已确认的内容整理完成后，可再次检索。"
        case .unavailable:
            renderUnavailable()
        case .failed:
            statusLabel.text = "暂时无法完成回顾检索"
            detailLabel.text = "请稍后重试。"
        }
    }

    private func renderUnavailable() {
        statusLabel.text = "回顾检索暂不可用"
        detailLabel.text = "当前不会显示不完整或不属于你的记忆线索。"
    }

    private func resultRow(for result: OwnerTruthMemorySearchPresentationResult) -> UIView {
        let container = UIStackView()
        container.axis = .vertical
        container.alignment = .fill
        container.spacing = 6
        container.isLayoutMarginsRelativeArrangement = true
        container.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 14,
            leading: 14,
            bottom: 14,
            trailing: 14
        )
        container.backgroundColor = DJDesignTokens.Color.surface
        container.layer.cornerRadius = 10

        let title = UILabel()
        title.font = DJDesignTokens.Font.label(13)
        title.textColor = DJDesignTokens.Color.textTertiary
        title.text = "已确认线索 \(result.rank)"

        let preview = UILabel()
        preview.font = DJDesignTokens.Font.body(16)
        preview.textColor = DJDesignTokens.Color.textPrimary
        preview.numberOfLines = 0
        preview.text = result.preview

        container.addArrangedSubview(title)
        container.addArrangedSubview(preview)
        return container
    }

    private func clearResultRows() {
        resultsStack.arrangedSubviews.forEach { view in
            resultsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
    }

    private func performSearch() {
        useCase.search(query: queryTextField.text ?? "")
    }

    @objc private func searchTapped() {
        performSearch()
    }

    @objc private func searchSubmitted() {
        performSearch()
    }

    @objc private func refreshTapped() {
        performSearch()
    }

    #if UI_QA_SIMULATOR && targetEnvironment(simulator)
    var renderedStatusForUIQA: String {
        statusLabel.text ?? ""
    }

    var renderedDetailForUIQA: String {
        detailLabel.text ?? ""
    }

    var renderedResultCountForUIQA: Int {
        resultsStack.arrangedSubviews.count
    }

    func submitQueryForUIQA(_ query: String) {
        queryTextField.text = query
        performSearch()
    }
    #endif
}

#if UI_QA_SIMULATOR && targetEnvironment(simulator)

/// In-memory only. The smoke proves the presentation is bounded and readable
/// without opening a release route or sending any Owner Truth request.
enum OwnerTruthMemorySearchPresentationUIQASmoke {
    static func run(
        accountLease: AccountLease,
        navigationController: UINavigationController,
        completion: @escaping ([String: Any]) -> Void
    ) {
        guard let vaultID = OwnerTruthVaultID(accountLease.vaultId) else {
            completion([
                "completed": false,
                "failureReason": "invalidVault",
            ])
            return
        }

        let client = FixtureClient(vaultID: vaultID)
        let controller = OwnerTruthMemorySearchViewController(
            accountLease: accountLease,
            client: client,
            releasePolicyAvailable: { true }
        )
        navigationController.setViewControllers([controller], animated: false)
        controller.loadViewIfNeeded()
        controller.submitQueryForUIQA("童年")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let visibleText = [
                controller.renderedStatusForUIQA,
                controller.renderedDetailForUIQA,
            ].joined(separator: " ")
            let privateFieldsRendered = visibleText.localizedCaseInsensitiveContains("source")
                || visibleText.localizedCaseInsensitiveContains("thread")
                || visibleText.localizedCaseInsensitiveContains("policy")
                || visibleText.localizedCaseInsensitiveContains("memoryVersionId")
                || visibleText.localizedCaseInsensitiveContains("checkpoint")
            let resultCount = controller.renderedResultCountForUIQA
            let completed = client.requestCount == 1
                && controller.title == "回顾检索"
                && controller.renderedStatusForUIQA == "找到 1 条已确认线索"
                && resultCount == 1
                && !privateFieldsRendered

            completion([
                "completed": completed,
                "requestCount": client.requestCount,
                "resultCount": resultCount,
                "privateFieldsRendered": privateFieldsRendered,
                "inMemoryPreview": true,
                "releasePolicyBypassedForPreview": true,
                "backendNetworkStarted": false,
                "persistentInterviewWriteStarted": false,
                "publicRouteChanged": false,
                "launchArguments": [
                    QALaunchScenario.ownerTruthMemorySearchPresentationSmoke.rawValue,
                ],
            ])
        }
    }

    private final class FixtureClient: OwnerTruthMemorySearchPresentationClient {
        private let vaultID: OwnerTruthVaultID
        private(set) var requestCount = 0

        init(vaultID: OwnerTruthVaultID) {
            self.vaultID = vaultID
        }

        func searchOwnerTruthMemoryPresentation(
            vaultID: OwnerTruthVaultID,
            query: String,
            completion: @escaping (Result<OwnerTruthMemorySearchPresentation, Error>) -> Void
        ) {
            guard vaultID == self.vaultID, query == "童年" else {
                completion(.failure(OwnerTruthRemoteContractError.invalidMemorySearchPresentation(
                    "fixture request mismatch"
                )))
                return
            }
            requestCount += 1
            do {
                completion(.success(try OwnerTruthMemorySearchPresentation(
                    backendJSONObject: [
                        "schemaVersion": OwnerTruthMemorySearchPresentation.schemaVersion,
                        "vaultId": vaultID.rawValue,
                        "memorySearch": [
                            "state": "ready",
                            "retrievalMode": "deterministicTextFallback",
                            "resultCount": 1,
                            "results": [[
                                "rank": 1,
                                "preview": "小时候在院子里听外婆讲故事。",
                                "memoryKind": "knowledge",
                                "perspectiveType": "firstPerson",
                                "sensitivity": "standard",
                                "matchKind": "searchText",
                            ]],
                        ],
                    ],
                    expectedVaultID: vaultID
                )))
            } catch {
                completion(.failure(error))
            }
        }
    }
}

/// In-memory only. This smoke exercises the display-safe ending summary
/// without opening a release route, reading a real interview or writing data.
enum OwnerTruthInterviewOutcomePresentationUIQASmoke {
    static func run(
        accountLease: AccountLease,
        navigationController: UINavigationController,
        completion: @escaping ([String: Any]) -> Void
    ) {
        guard let vaultID = OwnerTruthVaultID(accountLease.vaultId) else {
            completion([
                "completed": false,
                "failureReason": "invalidVault",
            ])
            return
        }
        let sessionID = OwnerTruthRecordID(
            rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000401")!
        )
        let client = FixtureClient(vaultID: vaultID, sessionID: sessionID)
        let controller = OwnerTruthInterviewOutcomeViewController(
            accountLease: accountLease,
            sessionID: sessionID,
            client: client,
            releasePolicyAvailable: { true }
        )
        navigationController.setViewControllers([controller], animated: false)
        controller.loadViewIfNeeded()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let visibleText = [
                controller.renderedStatusForUIQA,
                controller.renderedDetailForUIQA,
                controller.renderedThisSessionForUIQA,
                controller.renderedLaterContinueForUIQA,
            ].joined(separator: " ")
            let privateFieldsRendered = visibleText.localizedCaseInsensitiveContains("source")
                || visibleText.localizedCaseInsensitiveContains("thread")
                || visibleText.localizedCaseInsensitiveContains("policy")
                || visibleText.localizedCaseInsensitiveContains("memoryVersionId")
                || visibleText.localizedCaseInsensitiveContains("candidate")
                || visibleText.localizedCaseInsensitiveContains("sessionId")
            let completed = client.requestCount == 1
                && controller.title == "本次回顾"
                && controller.renderedStatusForUIQA == "本次回顾已整理"
                && controller.renderedThisSessionForUIQA
                    == "已确认 2 条内容。 有 1 批内容等待确认。"
                && controller.renderedLaterContinueForUIQA
                    == "想继续时，可以再回来。 已保留 1 条可继续线索。"
                && !privateFieldsRendered

            completion([
                "completed": completed,
                "requestCount": client.requestCount,
                "confirmedCount": 2,
                "pendingReviewBatchCount": 1,
                "eligibleCueCount": 1,
                "privateFieldsRendered": privateFieldsRendered,
                "inMemoryPreview": true,
                "releasePolicyBypassedForPreview": true,
                "backendNetworkStarted": false,
                "persistentInterviewWriteStarted": false,
                "publicRouteChanged": false,
                "launchArguments": [
                    QALaunchScenario.ownerTruthInterviewOutcomePresentationSmoke.rawValue,
                ],
            ])
        }
    }

    private final class FixtureClient: OwnerTruthInterviewOutcomePresentationClient {
        private let vaultID: OwnerTruthVaultID
        private let sessionID: OwnerTruthRecordID
        private(set) var requestCount = 0

        init(vaultID: OwnerTruthVaultID, sessionID: OwnerTruthRecordID) {
            self.vaultID = vaultID
            self.sessionID = sessionID
        }

        func fetchOwnerTruthInterviewOutcomePresentation(
            vaultID: OwnerTruthVaultID,
            sessionID: OwnerTruthRecordID,
            completion: @escaping (Result<OwnerTruthInterviewOutcomePresentation, Error>) -> Void
        ) {
            guard vaultID == self.vaultID, sessionID == self.sessionID else {
                completion(.failure(OwnerTruthRemoteContractError.invalidInterviewOutcomePresentation(
                    "fixture request mismatch"
                )))
                return
            }
            requestCount += 1
            do {
                completion(.success(try OwnerTruthInterviewOutcomePresentation(
                    backendJSONObject: [
                        "schemaVersion": OwnerTruthInterviewOutcomePresentation.schemaVersion,
                        "vaultId": vaultID.rawValue,
                        "sessionOutcome": [
                            "state": "ready",
                            "thisSession": [
                                "confirmedMemoryCount": 2,
                                "pendingReviewBatchCount": 1,
                            ],
                            "laterContinue": [
                                "canContinueLater": true,
                                "eligibleCueCount": 1,
                            ],
                        ],
                    ],
                    expectedVaultID: vaultID
                )))
            } catch {
                completion(.failure(error))
            }
        }
    }
}

#endif

private enum AutobiographyBookLayout {
    static let pageCornerRadius: CGFloat = 12
    static let pageInset: CGFloat = 24
    static let pageSpacing: CGFloat = 22
    static let photoHeight: CGFloat = 176
    static let itemSpacing: CGFloat = 16
    static let pageNumberTopSpacing: CGFloat = 18
}

private struct AutobiographyBookChapter {
    let indexText: String
    let title: String
    let subtitle: String
    let emptyText: String
    let items: [MemoryArchiveItem]
}

private enum AutobiographyBookChapterKind: Int, CaseIterable {
    case growthAndStudy
    case familyAndLife
    case workAndReflection

    var indexText: String {
        switch self {
        case .growthAndStudy:
            return "CHAPTER I"
        case .familyAndLife:
            return "CHAPTER II"
        case .workAndReflection:
            return "CHAPTER III"
        }
    }

    var title: String {
        switch self {
        case .growthAndStudy:
            return "成长与求学"
        case .familyAndLife:
            return "家庭与生活"
        case .workAndReflection:
            return "工作与感悟"
        }
    }

    var subtitle: String {
        switch self {
        case .growthAndStudy:
            return "Growth & Study"
        case .familyAndLife:
            return "Family & Life"
        case .workAndReflection:
            return "Work & Reflection"
        }
    }
}

private final class AutobiographyBookViewController: UIViewController {
    private let repository: MemoryArchiveRepository
    private let context: DigitalHumanContext
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let mainStack = UIStackView()

    private var isSelfMode: Bool {
        context.isSelfAssistant
    }

    private var personaName: String {
        context.resolvedDisplayName
    }

    private var bookTitle: String {
        isSelfMode ? "我的自传" : "\(personaName)的故事"
    }

    private static let bookDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter
    }()

    init(repository: MemoryArchiveRepository, context: DigitalHumanContext) {
        self.repository = repository
        self.context = context
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = bookTitle
        view.backgroundColor = DJDesignTokens.Color.background
        setupLayout()
        reloadBook()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupLayout() {
        scrollView.backgroundColor = DJDesignTokens.Color.background
        scrollView.showsVerticalScrollIndicator = false

        mainStack.axis = .vertical
        mainStack.spacing = AutobiographyBookLayout.pageSpacing
        mainStack.layoutMargins = UIEdgeInsets(
            top: 18,
            left: DJDesignTokens.Spacing.page,
            bottom: 42,
            right: DJDesignTokens.Spacing.page
        )
        mainStack.isLayoutMarginsRelativeArrangement = true

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(mainStack)

        [scrollView, contentView, mainStack].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            mainStack.topAnchor.constraint(equalTo: contentView.topAnchor),
            mainStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            mainStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            mainStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
    }

    private func reloadBook() {
        let items = repository.allItems().sorted { $0.createdAt < $1.createdAt }
        let chapters = makeChapters(from: items)

        mainStack.removeAllArrangedSubviews()
        mainStack.addArrangedSubview(makeOpeningPage(itemCount: items.count, pageNumber: 1))
        for (index, chapter) in chapters.enumerated() {
            mainStack.addArrangedSubview(makeChapterPage(chapter, pageNumber: index + 2))
        }
    }

    private func makeChapters(from items: [MemoryArchiveItem]) -> [AutobiographyBookChapter] {
        let groupedItems = Dictionary(grouping: items, by: autobiographyChapterKind(for:))
        return AutobiographyBookChapterKind.allCases.map { kind in
            AutobiographyBookChapter(
                indexText: kind.indexText,
                title: kind.title,
                subtitle: kind.subtitle,
                emptyText: isSelfMode
                    ? "这一章还没有可整理的记忆。"
                    : "这一章还没有可阅读的故事。",
                items: (groupedItems[kind] ?? []).sorted(by: autobiographyItemComesBefore)
            )
        }
    }

    private func autobiographyChapterKind(for item: MemoryArchiveItem) -> AutobiographyBookChapterKind {
        let searchableText = ([item.title, item.note, item.analysisSummary ?? ""] + item.tags)
            .joined(separator: " ")
            .lowercased()
        let growthTerms = [
            "出生", "小时候", "童年", "少年", "青年", "成长", "学校", "小学", "中学",
            "高中", "大学", "求学", "读书", "留学", "专业", "毕业", "校园",
        ]
        let familyTerms = [
            "家庭", "家人", "父亲", "母亲", "爸爸", "妈妈", "爷爷", "奶奶", "祖父",
            "祖母", "孩子", "儿子", "女儿", "兄弟", "姐妹", "结婚", "妻子", "丈夫",
            "伴侣", "亲人", "家乡", "生活",
        ]
        let workTerms = [
            "工作", "职业", "公司", "工程", "事业", "创业", "退休", "经验", "感悟",
            "人生", "选择", "希望", "未来", "道理", "坚持", "遗憾", "信念",
        ]

        var scores: [AutobiographyBookChapterKind: Int] = [
            .growthAndStudy: growthTerms.reduce(0) { $0 + (searchableText.contains($1) ? 1 : 0) },
            .familyAndLife: familyTerms.reduce(0) { $0 + (searchableText.contains($1) ? 1 : 0) },
            .workAndReflection: workTerms.reduce(0) { $0 + (searchableText.contains($1) ? 1 : 0) },
        ]
        if item.kind == .timeLetter {
            scores[.workAndReflection, default: 0] += 3
        } else if item.kind == .photo {
            scores[.familyAndLife, default: 0] += 1
        } else if item.kind == .audio || item.kind == .video {
            scores[.growthAndStudy, default: 0] += 1
        }

        let highestScore = scores.values.max() ?? 0
        guard highestScore > 0 else {
            return .familyAndLife
        }
        return AutobiographyBookChapterKind.allCases.first {
            scores[$0, default: 0] == highestScore
        } ?? .familyAndLife
    }

    private func autobiographyItemComesBefore(
        _ left: MemoryArchiveItem,
        _ right: MemoryArchiveItem
    ) -> Bool {
        let leftYear = autobiographyEventYear(for: left)
        let rightYear = autobiographyEventYear(for: right)
        if let leftYear, let rightYear, leftYear != rightYear {
            return leftYear < rightYear
        }
        if leftYear != nil, rightYear == nil {
            return true
        }
        if leftYear == nil, rightYear != nil {
            return false
        }
        return left.createdAt < right.createdAt
    }

    private func autobiographyEventYear(for item: MemoryArchiveItem) -> Int? {
        let currentYear = Calendar.current.component(.year, from: Date())
        for key in ["eventYear", "estimatedYear", "year", "analysisEstimatedYear", "estimatedDecade"] {
            if let rawValue = item.metadata[key],
               let year = Int(rawValue),
               (1900...currentYear).contains(year) {
                return year
            }
        }

        let text = "\(item.title) \(item.note)"
        guard let regex = try? NSRegularExpression(pattern: "(?:19|20)\\d{2}"),
              let match = regex.firstMatch(
                  in: text,
                  range: NSRange(text.startIndex..., in: text)
              ),
              let range = Range(match.range, in: text),
              let year = Int(text[range]),
              (1900...currentYear).contains(year) else {
            return nil
        }
        return year
    }

    private func autobiographyDisplayTitle(for item: MemoryArchiveItem) -> String {
        let genericTitles: Set<String> = [
            "文字记忆", "相册影像", "视频片段", "语音档案", "时间信件",
        ]
        let normalizedTitle = item.archivePresentation.title
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalizedTitle.isEmpty || genericTitles.contains(normalizedTitle) else {
            return normalizedTitle
        }

        let normalizedNote = item.archivePresentation.note
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedNote.isEmpty else {
            return item.archivePresentation.kindLabel + "片段"
        }
        let firstClause = normalizedNote
            .components(separatedBy: CharacterSet(charactersIn: "。！？；.!?;"))
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? normalizedNote
        let limit = 18
        return firstClause.count > limit
            ? String(firstClause.prefix(limit)) + "..."
            : firstClause
    }

    private func makeOpeningPage(itemCount: Int, pageNumber: Int) -> UIView {
        let page = makePaperPage()
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 14
        stack.layoutMargins = UIEdgeInsets(
            top: 34,
            left: AutobiographyBookLayout.pageInset,
            bottom: 22,
            right: AutobiographyBookLayout.pageInset
        )
        stack.isLayoutMarginsRelativeArrangement = true

        let modeLabel = PaddingLabel(horizontalInset: 12, verticalInset: 5)
        modeLabel.text = isSelfMode ? "LIFE BOOK" : "FAMILY MEMORY"
        modeLabel.font = DJDesignTokens.Font.label(11)
        modeLabel.textColor = DJDesignTokens.Color.accentDeep
        modeLabel.backgroundColor = DJDesignTokens.Color.surfaceLow
        modeLabel.layer.cornerRadius = 12
        modeLabel.layer.masksToBounds = true

        let titleLabel = UILabel()
        titleLabel.text = bookTitle
        titleLabel.font = DJDesignTokens.Font.display(32)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        let subtitleLabel = UILabel()
        subtitleLabel.text = isSelfMode
            ? "这不是素材列表，而是把你记录下来的片段整理成一本可以翻阅的书。"
            : "把 \(personaName) 留下的片段整理成一本安静可读的故事。"
        subtitleLabel.font = UIFont.italicSystemFont(ofSize: 14)
        subtitleLabel.textColor = DJDesignTokens.Color.textSecondary
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0

        let divider = UIView()
        divider.backgroundColor = DJDesignTokens.Color.divider.withAlphaComponent(0.42)

        let statsLabel = UILabel()
        statsLabel.text = "3 个章节 · \(max(1, itemCount + 1)) 页线索 · \(itemCount) 段素材"
        statsLabel.font = DJDesignTokens.Font.body(13)
        statsLabel.textColor = DJDesignTokens.Color.textTertiary
        statsLabel.textAlignment = .center
        statsLabel.numberOfLines = 0

        let quoteLabel = UILabel()
        quoteLabel.text = isSelfMode
            ? "所有记忆都先被好好收下，再慢慢长成故事。"
            : "愿每一页都保留原本的温度。"
        quoteLabel.font = DJDesignTokens.Font.title(17)
        quoteLabel.textColor = DJDesignTokens.Color.textPrimary
        quoteLabel.textAlignment = .center
        quoteLabel.numberOfLines = 0

        stack.addArrangedSubview(modeLabel)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(subtitleLabel)
        stack.addArrangedSubview(divider)
        stack.addArrangedSubview(statsLabel)
        stack.addArrangedSubview(quoteLabel)
        stack.addArrangedSubview(makePageNumberLabel(pageNumber))
        page.addSubview(stack)

        [stack, divider].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: page.topAnchor),
            stack.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: page.bottomAnchor),
            divider.widthAnchor.constraint(equalToConstant: 48),
            divider.heightAnchor.constraint(equalToConstant: 1),
        ])

        return page
    }

    private func makeChapterPage(_ chapter: AutobiographyBookChapter, pageNumber: Int) -> UIView {
        let page = makePaperPage()
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 18
        stack.layoutMargins = UIEdgeInsets(
            top: 28,
            left: AutobiographyBookLayout.pageInset,
            bottom: 20,
            right: AutobiographyBookLayout.pageInset
        )
        stack.isLayoutMarginsRelativeArrangement = true

        stack.addArrangedSubview(makeChapterHeader(chapter))

        if chapter.items.isEmpty {
            stack.addArrangedSubview(makeChapterEmptyView(chapter.emptyText))
        } else {
            chapter.items.forEach { item in
                stack.addArrangedSubview(makeBookMemoryView(item))
            }
        }

        stack.addArrangedSubview(makePageNumberLabel(pageNumber))
        page.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: page.topAnchor),
            stack.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: page.bottomAnchor),
        ])

        return page
    }

    private func makePaperPage() -> UIView {
        let page = UIView()
        page.backgroundColor = UIColor(red: 0.98, green: 0.96, blue: 0.91, alpha: 1)
        page.layer.cornerRadius = AutobiographyBookLayout.pageCornerRadius
        page.layer.borderWidth = 1
        page.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.34).cgColor
        DJDesignTokens.applySoftShadow(to: page)
        return page
    }

    private func makeChapterHeader(_ chapter: AutobiographyBookChapter) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12

        let indexLine = UIStackView()
        indexLine.alignment = .center
        indexLine.spacing = 10

        let indexLabel = UILabel()
        indexLabel.text = chapter.indexText
        indexLabel.font = DJDesignTokens.Font.label(12)
        indexLabel.textColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.86)
        indexLabel.setContentHuggingPriority(.required, for: .horizontal)

        let line = UIView()
        line.backgroundColor = DJDesignTokens.Color.divider.withAlphaComponent(0.42)

        indexLine.addArrangedSubview(indexLabel)
        indexLine.addArrangedSubview(line)

        let titleLine = UIStackView()
        titleLine.alignment = .lastBaseline
        titleLine.spacing = 10

        let titleLabel = UILabel()
        titleLabel.text = chapter.title
        titleLabel.font = DJDesignTokens.Font.title(23)
        titleLabel.textColor = DJDesignTokens.Color.textPrimary
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.82

        let subtitleLabel = UILabel()
        subtitleLabel.text = chapter.subtitle
        subtitleLabel.font = DJDesignTokens.Font.body(12)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary

        titleLine.addArrangedSubview(titleLabel)
        titleLine.addArrangedSubview(subtitleLabel)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        stack.addArrangedSubview(indexLine)
        stack.addArrangedSubview(titleLine)

        line.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            line.heightAnchor.constraint(equalToConstant: 1),
        ])

        return stack
    }

    private func makeChapterEmptyView(_ text: String) -> UIView {
        let container = UIView()
        container.backgroundColor = UIColor.white.withAlphaComponent(0.24)
        container.layer.cornerRadius = 18
        container.layer.borderWidth = 1
        container.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.26).cgColor

        let label = UILabel()
        label.text = text
        label.font = UIFont.italicSystemFont(ofSize: 14)
        label.textColor = DJDesignTokens.Color.textTertiary
        label.textAlignment = .center
        label.numberOfLines = 0

        container.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 92),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])

        return container
    }

    private func makeBookMemoryView(_ item: MemoryArchiveItem) -> UIView {
        switch item.kind {
        case .photo:
            return makePhotoMemoryView(item)
        case .audio:
            return makeAudioMemoryView(item)
        case .text, .timeLetter, .video:
            return makeTextualMemoryView(item)
        }
    }

    private func makePhotoMemoryView(_ item: MemoryArchiveItem) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10

        let imageContainer = UIView()
        imageContainer.backgroundColor = UIColor.white.withAlphaComponent(0.48)
        imageContainer.layer.cornerRadius = 8
        imageContainer.layer.borderWidth = 1
        imageContainer.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.24).cgColor
        imageContainer.clipsToBounds = true

        let image = item.resolvedLocalFilePath.flatMap { UIImage(contentsOfFile: $0) }
        if let image {
            let imageView = UIImageView(image: image)
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageContainer.addSubview(imageView)
            imageView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                imageView.topAnchor.constraint(equalTo: imageContainer.topAnchor),
                imageView.leadingAnchor.constraint(equalTo: imageContainer.leadingAnchor),
                imageView.trailingAnchor.constraint(equalTo: imageContainer.trailingAnchor),
                imageView.bottomAnchor.constraint(equalTo: imageContainer.bottomAnchor),
            ])
        } else {
            let iconView = UIImageView(image: UIImage(systemName: "photo"))
            iconView.tintColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.44)
            iconView.contentMode = .scaleAspectFit
            imageContainer.addSubview(iconView)
            iconView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                iconView.centerXAnchor.constraint(equalTo: imageContainer.centerXAnchor),
                iconView.centerYAnchor.constraint(equalTo: imageContainer.centerYAnchor),
                iconView.widthAnchor.constraint(equalToConstant: 36),
                iconView.heightAnchor.constraint(equalToConstant: 36),
            ])
        }

        let captionLabel = makeBookItemMetaLabel("\(Self.bookDateFormatter.string(from: item.createdAt)) · 照片")
        captionLabel.textAlignment = .right

        stack.addArrangedSubview(imageContainer)
        stack.addArrangedSubview(captionLabel)
        stack.addArrangedSubview(makeBookItemTitleLabel(autobiographyDisplayTitle(for: item)))
        stack.addArrangedSubview(makeBookItemBodyLabel(item.archivePresentation.note))

        imageContainer.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageContainer.heightAnchor.constraint(equalToConstant: AutobiographyBookLayout.photoHeight),
        ])

        return stack
    }

    private func makeAudioMemoryView(_ item: MemoryArchiveItem) -> UIView {
        let card = makeBookItemCard()
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.layoutMargins = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        stack.isLayoutMarginsRelativeArrangement = true

        let header = UIStackView()
        header.alignment = .center
        header.spacing = 8

        let iconView = UIImageView(image: UIImage(systemName: "waveform"))
        iconView.tintColor = DJDesignTokens.Color.accentDeep
        iconView.contentMode = .scaleAspectFit

        let metaLabel = makeBookItemMetaLabel("\(Self.bookDateFormatter.string(from: item.createdAt)) · 声音")
        header.addArrangedSubview(iconView)
        header.addArrangedSubview(metaLabel)
        header.addArrangedSubview(UIView())

        stack.addArrangedSubview(header)
        stack.addArrangedSubview(makeBookItemTitleLabel(autobiographyDisplayTitle(for: item)))
        stack.addArrangedSubview(makeBookItemBodyLabel(item.archivePresentation.note))
        stack.addArrangedSubview(makeBookWaveformView(durationText: item.metadata["durationText"] ?? "声音片段"))

        card.addSubview(stack)
        [stack, iconView].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),
        ])

        return card
    }

    private func makeTextualMemoryView(_ item: MemoryArchiveItem) -> UIView {
        let card = makeBookItemCard()
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 9
        stack.layoutMargins = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        stack.isLayoutMarginsRelativeArrangement = true

        let kindText: String
        switch item.kind {
        case .photo:
            kindText = "照片"
        case .audio:
            kindText = "声音"
        case .text:
            kindText = "文字"
        case .timeLetter:
            kindText = "信件"
        case .video:
            kindText = "视频"
        }

        stack.addArrangedSubview(makeBookItemMetaLabel("\(Self.bookDateFormatter.string(from: item.createdAt)) · \(kindText)"))
        stack.addArrangedSubview(makeBookItemTitleLabel(autobiographyDisplayTitle(for: item)))
        stack.addArrangedSubview(makeBookItemBodyLabel(item.archivePresentation.note))
        if let metadata = item.archivePresentation.metadataSummary {
            stack.addArrangedSubview(makeBookItemMetaLabel(metadata))
        }

        card.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        return card
    }

    private func makeBookItemCard() -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor.white.withAlphaComponent(0.25)
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 1
        card.layer.borderColor = DJDesignTokens.Color.divider.withAlphaComponent(0.20).cgColor
        return card
    }

    private func makeBookWaveformView(durationText: String) -> UIView {
        let container = UIView()
        container.backgroundColor = DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.52)
        container.layer.cornerRadius = 18

        let bars = UIStackView()
        bars.axis = .horizontal
        bars.alignment = .center
        bars.spacing = 4

        [10, 20, 14, 28, 18, 24, 12, 22, 16].forEach { height in
            let bar = UIView()
            bar.backgroundColor = DJDesignTokens.Color.accentDeep.withAlphaComponent(0.48)
            bar.layer.cornerRadius = 1.5
            bars.addArrangedSubview(bar)
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.widthAnchor.constraint(equalToConstant: 3).isActive = true
            bar.heightAnchor.constraint(equalToConstant: CGFloat(height)).isActive = true
        }

        let durationLabel = UILabel()
        durationLabel.text = durationText
        durationLabel.font = DJDesignTokens.Font.label(11)
        durationLabel.textColor = DJDesignTokens.Color.textTertiary
        durationLabel.textAlignment = .right

        container.addSubview(bars)
        container.addSubview(durationLabel)
        [bars, durationLabel].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(equalToConstant: 44),
            bars.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            bars.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            bars.heightAnchor.constraint(equalToConstant: 30),

            durationLabel.leadingAnchor.constraint(equalTo: bars.trailingAnchor, constant: 10),
            durationLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
            durationLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])

        return container
    }

    private func makeBookItemTitleLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.title(18)
        label.textColor = DJDesignTokens.Color.textPrimary
        label.numberOfLines = 0
        return label
    }

    private func makeBookItemBodyLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.body(15)
        label.textColor = DJDesignTokens.Color.textSecondary
        label.numberOfLines = 0
        return label
    }

    private func makeBookItemMetaLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = DJDesignTokens.Font.label(12)
        label.textColor = DJDesignTokens.Color.textTertiary
        label.numberOfLines = 0
        return label
    }

    private func makePageNumberLabel(_ number: Int) -> UILabel {
        let label = UILabel()
        label.text = "- \(String(format: "%02d", number)) -"
        label.font = DJDesignTokens.Font.label(12)
        label.textColor = DJDesignTokens.Color.textTertiary
        label.textAlignment = .center
        label.numberOfLines = 1
        return label
    }
}

extension MemoryArchiveViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        if let operation = ownerTruthMediaPickerOperation {
            clearOwnerTruthMediaPickerOperation()
            picker.dismiss(animated: true)
            guard operation.mediaKind == .image,
                  validateMediaOperation(
                    operation.accountLease,
                    archiveContext: operation.archiveContext,
                    at: .ui
                  ), let image = info[.originalImage] as? UIImage,
                  let content = image.jpegData(compressionQuality: 0.88) else {
                showToast("图片读取失败", type: .error)
                return
            }
            let originalName = (info[.imageURL] as? URL)?
                .deletingPathExtension()
                .lastPathComponent ?? ""
            let fileBaseName = originalName.isEmpty
                ? "memory-\(UUID().uuidString.lowercased())"
                : originalName
            enqueueOwnerTruthMediaImport(
                operation: operation,
                fileName: "\(fileBaseName).jpg",
                contentType: "image/jpeg",
                content: content
            )
            return
        }

        picker.dismiss(animated: true)
        defer { clearPhotoPickerOperation() }

        guard let accountLease = photoPickerAccountLease,
              let archiveContext = photoPickerArchiveContext,
              validatePhotoPickerOperation(accountLease, at: .ui) else {
            return
        }

        guard let image = info[.originalImage] as? UIImage else {
            showToast("照片读取失败", type: .error)
            return
        }

        do {
            let mediaMetadata = try saveImageToArchive(image, accountLease: accountLease)
            let item = MemoryArchiveItemFactory.makePhotoItem(
                localPath: mediaMetadata.relativePath,
                mediaMetadata: mediaMetadata,
                ownerUserId: accountLease.subjectId
            )
            savePhotoArchiveItem(
                item,
                image: image,
                successMessage: "照片已封存",
                accountLease: accountLease,
                archiveContext: archiveContext
            )
        } catch {
            if validateMediaAccountLease(accountLease, at: .ui) {
                showToast("照片保存失败", type: .error)
            }
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
        clearOwnerTruthMediaPickerOperation()
        clearPhotoPickerOperation()
    }
}

extension MemoryArchiveViewController: UIDocumentPickerDelegate {
    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        guard let operation = ownerTruthMediaPickerOperation,
              let fileURL = urls.first else {
            clearOwnerTruthMediaPickerOperation()
            return
        }
        clearOwnerTruthMediaPickerOperation()
        guard validateMediaOperation(
            operation.accountLease,
            archiveContext: operation.archiveContext,
            at: .ui
        ), let contentType = ownerTruthContentType(
            for: fileURL,
            mediaKind: operation.mediaKind
        ) else {
            showToast("当前文件格式暂不支持", type: .info)
            return
        }

        ownerTruthMediaImportQueue.async { [weak self] in
            let accessGranted = fileURL.startAccessingSecurityScopedResource()
            defer {
                if accessGranted {
                    fileURL.stopAccessingSecurityScopedResource()
                }
            }
            let result = Result { () -> Data in
                let maximumMB = OwnerTruthMediaCreationPolicy.maximumFileSizeMB(
                    for: operation.mediaKind
                )
                let maximumBytes = maximumMB * 1_024 * 1_024
                let resourceValues = try fileURL.resourceValues(forKeys: [.fileSizeKey])
                if let fileSize = resourceValues.fileSize, fileSize > maximumBytes {
                    throw OwnerTruthMediaCreationPolicyError.fileTooLarge(maximumMB: maximumMB)
                }
                let content = try Data(contentsOf: fileURL, options: .mappedIfSafe)
                guard content.count <= maximumBytes else {
                    throw OwnerTruthMediaCreationPolicyError.fileTooLarge(maximumMB: maximumMB)
                }
                return content
            }
            DispatchQueue.main.async {
                guard let self,
                      self.validateMediaOperation(
                        operation.accountLease,
                        archiveContext: operation.archiveContext,
                        at: .ui
                      ) else { return }
                switch result {
                case .failure(let error):
                    self.showToast(
                        (error as? LocalizedError)?.errorDescription ?? "文件读取失败，请重新选择",
                        type: .error
                    )
                case .success(let content):
                    self.enqueueOwnerTruthMediaImport(
                        operation: operation,
                        fileName: fileURL.lastPathComponent,
                        contentType: contentType,
                        content: content
                    )
                }
            }
        }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        clearOwnerTruthMediaPickerOperation()
    }
}

extension MemoryArchiveViewController: MemoryArchiveCreationSheetViewControllerDelegate {
    func memoryArchiveCreationSheet(
        _ viewController: MemoryArchiveCreationSheetViewController,
        didSelect option: MemoryArchiveCreationOption
    ) {
        guard option.isAvailable else {
            showToast("安全存储服务暂不可用，请稍后再试", type: .info)
            return
        }
        guard isSelfAutobiographyMode else {
            viewController.dismiss(animated: true) { [weak self] in
                self?.showReadOnlyArchiveToast()
            }
            return
        }

        if option.submitsOwnerTruthSource {
            presentOwnerTruthTextCaptureEntry()
            return
        }

        if let mediaKind = option.ownerTruthMediaKind {
            presentOwnerTruthMediaEntry(mediaKind)
            return
        }

        switch option.archiveKind {
        case .text:
            presentTextEntry(kind: .text)
        case .photo:
            presentPhotoEntry()
        case .audio:
            guard isArchiveAudioCreationEnabled else {
                showToast(MemoryArchiveMediaReleaseReadiness.unavailableCopy(for: .audio), type: .info)
                return
            }
            presentAudioEntry()
        case .timeLetter:
            guard isTimeLetterCreationEnabled else { return }
            presentTextEntry(kind: .timeLetter)
        case .video:
            guard isArchiveVideoCreationEnabled else {
                showToast(MemoryArchiveMediaReleaseReadiness.unavailableCopy(for: .video), type: .info)
                return
            }
            presentVideoEntry()
        }
    }
}

private enum ArchiveImageSaveError: LocalizedError {
    case jpegEncodingFailed
    case accountSessionChanged

    var errorDescription: String? {
        switch self {
        case .jpegEncodingFailed:
            return "照片编码失败"
        case .accountSessionChanged:
            return "账号状态已变化"
        }
    }
}

private enum ArchiveRemoteSyncStatus {
    case idle
    case syncing
    case synced
    case fallback
}

private extension UIStackView {
    func removeAllArrangedSubviews() {
        arrangedSubviews.forEach { subview in
            removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }
    }
}

private final class MemoryArchiveItemRowControl: UIControl {
    let item: MemoryArchiveItem

    init(item: MemoryArchiveItem) {
        self.item = item
        super.init(frame: .zero)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class PaddingLabel: UILabel {
    private let horizontalInset: CGFloat
    private let verticalInset: CGFloat

    init(horizontalInset: CGFloat, verticalInset: CGFloat) {
        self.horizontalInset = horizontalInset
        self.verticalInset = verticalInset
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func drawText(in rect: CGRect) {
        let insets = UIEdgeInsets(
            top: verticalInset,
            left: horizontalInset,
            bottom: verticalInset,
            right: horizontalInset
        )
        super.drawText(in: rect.inset(by: insets))
    }

    override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines numberOfLines: Int) -> CGRect {
        let insets = UIEdgeInsets(
            top: verticalInset,
            left: horizontalInset,
            bottom: verticalInset,
            right: horizontalInset
        )
        let insetBounds = bounds.inset(by: insets)
        let textRect = super.textRect(forBounds: insetBounds, limitedToNumberOfLines: numberOfLines)
        return textRect.inset(by: UIEdgeInsets(
            top: -verticalInset,
            left: -horizontalInset,
            bottom: -verticalInset,
            right: -horizontalInset
        ))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(
            width: size.width + horizontalInset * 2,
            height: size.height + verticalInset * 2
        )
    }
}

// MARK: - Default-off interview session state QA

#if UI_QA_SIMULATOR && targetEnvironment(simulator)

/// This controller has no product navigation entry. It exists only for the
/// UI-QA launch scenario and renders the value-minimized state returned by the
/// private interview session read contract.
final class OwnerTruthInterviewSessionStateViewController: UIViewController {
    private let useCase: OwnerTruthInterviewSessionStateUseCase
    private let stackView = UIStackView()
    private let subtitleLabel = UILabel()
    private let statusLabel = UILabel()
    private let detailLabel = UILabel()
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )

    private var renderedState: OwnerTruthInterviewSessionStateViewState = .idle
    var onViewStateRendered: ((OwnerTruthInterviewSessionStateViewState) -> Void)?

    init(
        accountLease: AccountLease,
        sessionID: OwnerTruthRecordID,
        client: OwnerTruthInterviewSessionStateClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        qaGateEnabled: @escaping () -> Bool = { OwnerTruthCandidateReviewQAGate.isEnabled }
    ) {
        self.useCase = OwnerTruthInterviewSessionStateUseCase(
            accountLease: accountLease,
            sessionID: sessionID,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "访谈会话状态（QA）"
        view.backgroundColor = DJDesignTokens.Color.background
        navigationItem.rightBarButtonItem = refreshButton
        refreshButton.accessibilityIdentifier = "owner-truth-interview-session-state-refresh"
        configureView()
        configureUseCase()
        render(useCase.viewState)
        useCase.send(.refresh)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
    }

    private func configureView() {
        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.spacing = 14
        stackView.isLayoutMarginsRelativeArrangement = true
        stackView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 24,
            leading: DJDesignTokens.Spacing.page,
            bottom: 24,
            trailing: DJDesignTokens.Spacing.page
        )

        subtitleLabel.text = "仅用于受控 QA 读取；不展示对话内容，也不会生成记忆、候选或审核回执。"
        subtitleLabel.font = DJDesignTokens.Font.body(14)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        statusLabel.font = DJDesignTokens.Font.title(20)
        statusLabel.textColor = DJDesignTokens.Color.textPrimary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-interview-session-state-status"

        detailLabel.font = DJDesignTokens.Font.body(15)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        detailLabel.accessibilityIdentifier = "owner-truth-interview-session-state-detail"

        [subtitleLabel, statusLabel, detailLabel].forEach(stackView.addArrangedSubview)
        view.addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func render(_ state: OwnerTruthInterviewSessionStateViewState) {
        renderedState = state
        refreshButton.isEnabled = state.phase != .loading
        statusLabel.text = statusText(for: state)
        detailLabel.text = detailText(for: state)
        onViewStateRendered?(state)
    }

    private func statusText(for state: OwnerTruthInterviewSessionStateViewState) -> String {
        switch state.phase {
        case .idle:
            return "准备读取会话状态"
        case .loading:
            return "正在读取会话状态"
        case .ready:
            return lifecycleText(state.session?.lifecycle)
        case .unavailable:
            return unavailableText(state.notice)
        case .failed:
            return "会话状态读取失败"
        }
    }

    private func detailText(for state: OwnerTruthInterviewSessionStateViewState) -> String {
        guard let session = state.session else {
            switch state.phase {
            case .failed:
                return "未保留旧状态，可在受控 QA 环境重新读取。"
            case .unavailable:
                return "此入口只在 QA 开关和当前账号租约有效时可用。"
            default:
                return ""
            }
        }
        return [
            "边界：\(boundaryText(session.boundary))",
            "疲劳：\(fatigueText(session.fatigue))",
            "轮次：\(session.ownerTurnCount) · 深入：\(session.deepeningTurnCount) · 候选批次：\(session.candidateBatchTurnCount)",
            "待确认审核：\(session.hasPendingReviewBatch ? "有" : "无")",
            "会话版本：\(session.rowVersion) · 线程版本：\(session.threadVersion) · 权威纪元：\(session.authorityEpoch)",
        ].joined(separator: "\n")
    }

    @objc private func refreshTapped() {
        useCase.send(.refresh)
    }

    private func lifecycleText(_ lifecycle: OwnerTruthInterviewSessionLifecycle?) -> String {
        switch lifecycle {
        case .active:
            return "会话进行中"
        case .paused:
            return "会话已暂停"
        case .ended:
            return "会话已结束"
        case nil:
            return "会话状态暂不可用"
        }
    }

    private func boundaryText(_ boundary: OwnerTruthInterviewSessionBoundary) -> String {
        switch boundary {
        case .open: return "可继续"
        case .skipOnce: return "本轮跳过"
        case .cooldown: return "冷却中"
        case .doNotAsk: return "不再追问"
        }
    }

    private func fatigueText(_ fatigue: OwnerTruthInterviewSessionFatigue) -> String {
        switch fatigue {
        case .normal: return "正常"
        case .guarded: return "谨慎"
        case .exhausted: return "疲劳"
        }
    }

    private func unavailableText(_ notice: OwnerTruthInterviewSessionStateNotice?) -> String {
        switch notice {
        case .qaOnlyDisabled:
            return "QA 开关未启用"
        case .invalidVault:
            return "当前档案空间不可用"
        case .accountUnavailable, .staleAccountLease:
            return "账号已变化，请重新进入"
        case .requestFailed, nil:
            return "会话状态暂不可用"
        }
    }
}

struct OwnerTruthInterviewSessionStateUIQASmokeResult: Codable {
    static let fileName = "owner-truth-interview-session-state-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let stateRendered: Bool
    let lifecycle: String?
    let boundary: String?
    let fatigue: String?
    let hasPendingReviewBatch: Bool
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthInterviewSessionStateUIQASmoke {
    static let sessionID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000266")!
    )

    static func makeViewController(
        accountLease: AccountLease
    ) -> OwnerTruthInterviewSessionStateViewController {
        let client = InterviewSessionStateUIQAClient(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            sessionID: sessionID
        )
        let controller = OwnerTruthInterviewSessionStateViewController(
            accountLease: accountLease,
            sessionID: sessionID,
            client: client,
            qaGateEnabled: { OwnerTruthCandidateReviewQAGate.isEnabled }
        )
        let scenario = InterviewSessionStateUIQAScenario()
        controller.onViewStateRendered = { state in
            scenario.consume(state)
        }
        return controller
    }

    static func writeFailure(_ reason: String) {
        let result = OwnerTruthInterviewSessionStateUIQASmokeResult(
            completed: false,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            stateRendered: false,
            lifecycle: nil,
            boundary: nil,
            fatigue: nil,
            hasPendingReviewBatch: false,
            launchArguments: [
                QALaunchScenario.ownerTruthInterviewSessionStateSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: reason
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewSessionStateSmoke failed result=\(resultURL.path) reason=\(reason)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewSessionStateSmoke failed reason=\(reason) write=\(error.localizedDescription)")
        }
    }
}

private final class InterviewSessionStateUIQAScenario {
    private var didWrite = false

    func consume(_ state: OwnerTruthInterviewSessionStateViewState) {
        guard !didWrite,
              case .ready = state.phase,
              let session = state.session else {
            return
        }
        didWrite = true
        let result = OwnerTruthInterviewSessionStateUIQASmokeResult(
            completed: OwnerTruthCandidateReviewQAGate.isEnabled
                && session.lifecycle == .active
                && session.boundary == .open
                && session.fatigue == .normal
                && !session.hasPendingReviewBatch,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            stateRendered: true,
            lifecycle: session.lifecycle.rawValue,
            boundary: session.boundary.rawValue,
            fatigue: session.fatigue.rawValue,
            hasPendingReviewBatch: session.hasPendingReviewBatch,
            launchArguments: [
                QALaunchScenario.ownerTruthInterviewSessionStateSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: nil
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewSessionStateSmoke completed result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewSessionStateSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }
}

private final class InterviewSessionStateUIQAClient: OwnerTruthInterviewSessionStateClient {
    private let vaultID: OwnerTruthVaultID?
    private let sessionID: OwnerTruthRecordID

    init(vaultID: OwnerTruthVaultID?, sessionID: OwnerTruthRecordID) {
        self.vaultID = vaultID
        self.sessionID = sessionID
    }

    func fetchOwnerTruthInterviewSessionState(
        vaultID: OwnerTruthVaultID,
        sessionID: OwnerTruthRecordID,
        completion: @escaping (Result<OwnerTruthInterviewSessionState, Error>) -> Void
    ) {
        guard self.vaultID == vaultID, self.sessionID == sessionID else {
            completion(.failure(InterviewSessionStateUIQAClientError.invalidRequest))
            return
        }
        do {
            let session = try OwnerTruthInterviewSessionState(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewSessionState.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "session": [
                        "state": OwnerTruthInterviewSessionLifecycle.active.rawValue,
                        "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                        "rowVersion": 1,
                        "threadVersion": 1,
                        "ownerTurnCount": 0,
                        "deepeningTurnCount": 0,
                        "candidateBatchTurnCount": 0,
                        "fatigue": OwnerTruthInterviewSessionFatigue.normal.rawValue,
                        "hasPendingReviewBatch": false,
                        "authorityEpoch": 0,
                    ],
                ],
                expectedVaultID: vaultID
            )
            completion(.success(session))
        } catch {
            completion(.failure(error))
        }
    }
}

private enum InterviewSessionStateUIQAClientError: Error {
    case invalidRequest
}

// MARK: - Default-off interview orchestration QA

/// This simulator-only page renders the bounded, value-free orchestration
/// decision. It intentionally has no navigation entry in the product UI.
final class OwnerTruthInterviewOrchestrationViewController: UIViewController {
    private let useCase: OwnerTruthInterviewOrchestrationUseCase
    private let stackView = UIStackView()
    private let subtitleLabel = UILabel()
    private let statusLabel = UILabel()
    private let detailLabel = UILabel()
    private lazy var refreshButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )

    private var renderedState: OwnerTruthInterviewOrchestrationViewState = .idle
    var onViewStateRendered: ((OwnerTruthInterviewOrchestrationViewState) -> Void)?

    init(
        accountLease: AccountLease,
        sessionID: OwnerTruthRecordID,
        client: OwnerTruthInterviewOrchestrationClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        qaGateEnabled: @escaping () -> Bool = { OwnerTruthCandidateReviewQAGate.isEnabled }
    ) {
        useCase = OwnerTruthInterviewOrchestrationUseCase(
            accountLease: accountLease,
            sessionID: sessionID,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "访谈编排（QA）"
        view.backgroundColor = DJDesignTokens.Color.background
        navigationItem.rightBarButtonItem = refreshButton
        refreshButton.accessibilityIdentifier = "owner-truth-interview-orchestration-refresh"
        configureView()
        configureUseCase()
        render(useCase.viewState)
        refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
    }

    private func configureView() {
        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.spacing = 14
        stackView.isLayoutMarginsRelativeArrangement = true
        stackView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 24,
            leading: DJDesignTokens.Spacing.page,
            bottom: 24,
            trailing: DJDesignTokens.Spacing.page
        )

        subtitleLabel.text = "仅用于受控 QA：只读取策略动作和计数，不展示主题、对话内容或记忆标识，也不会写入会话。"
        subtitleLabel.font = DJDesignTokens.Font.body(14)
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        statusLabel.font = DJDesignTokens.Font.title(20)
        statusLabel.textColor = DJDesignTokens.Color.textPrimary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-interview-orchestration-status"

        detailLabel.font = DJDesignTokens.Font.body(15)
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        detailLabel.accessibilityIdentifier = "owner-truth-interview-orchestration-detail"

        [subtitleLabel, statusLabel, detailLabel].forEach(stackView.addArrangedSubview)
        view.addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
    }

    private func refresh() {
        useCase.send(.refresh(OwnerTruthInterviewOrchestrationUIQASmoke.signals))
    }

    private func render(_ state: OwnerTruthInterviewOrchestrationViewState) {
        renderedState = state
        refreshButton.isEnabled = state.phase != .loading
        statusLabel.text = statusText(for: state)
        detailLabel.text = detailText(for: state)
        onViewStateRendered?(state)
    }

    private func statusText(for state: OwnerTruthInterviewOrchestrationViewState) -> String {
        switch state.phase {
        case .idle:
            return "准备读取引导策略"
        case .loading:
            return "正在读取引导策略"
        case .ready:
            return "策略动作：\(actionText(state.orchestration?.decision.action))"
        case .unavailable:
            return unavailableText(state.notice)
        case .failed:
            return "引导策略暂不可用"
        }
    }

    private func detailText(for state: OwnerTruthInterviewOrchestrationViewState) -> String {
        guard let read = state.orchestration else {
            switch state.phase {
            case .failed:
                return "未保留旧策略，可在受控 QA 环境重新读取。"
            case .unavailable:
                return "此入口只在 QA 开关和当前账号租约有效时可用。"
            default:
                return ""
            }
        }
        let decision = read.decision
        let session = read.persistedSession
        return [
            "原因：\(decision.reasonCode) · 后续追问余量：\(decision.maxFollowupsRemaining)",
            "下个会话建议：\(lifecycleText(decision.nextSessionState)) · 待审核：\(decision.reviewBatchDue ? "是" : "否")",
            "当前会话：\(lifecycleText(session.lifecycle)) · \(boundaryText(session.boundary)) · \(fatigueText(session.fatigue))",
            "轮次：\(session.ownerTurnCount) · 深入：\(session.deepeningTurnCount) · 候选批次：\(session.candidateBatchTurnCount)",
        ].joined(separator: "\n")
    }

    @objc private func refreshTapped() {
        refresh()
    }

    private func actionText(_ action: OwnerTruthInterviewOrchestrationAction?) -> String {
        switch action {
        case .listen: return "先聆听"
        case .deepen: return "继续深入"
        case .clarify: return "先澄清"
        case .broaden: return "换个角度"
        case .summarize: return "先总结"
        case .pause: return "暂停本话题"
        case nil: return "暂不可用"
        }
    }

    private func lifecycleText(_ lifecycle: OwnerTruthInterviewOrchestrationNextSessionState) -> String {
        switch lifecycle {
        case .active: return "进行中"
        case .paused: return "已暂停"
        case .ending: return "准备结束"
        case .ended: return "已结束"
        case .invalid: return "无效"
        }
    }

    private func lifecycleText(_ lifecycle: OwnerTruthInterviewSessionLifecycle) -> String {
        switch lifecycle {
        case .active: return "进行中"
        case .paused: return "已暂停"
        case .ended: return "已结束"
        }
    }

    private func boundaryText(_ boundary: OwnerTruthInterviewSessionBoundary) -> String {
        switch boundary {
        case .open: return "可继续"
        case .skipOnce: return "本轮跳过"
        case .cooldown: return "冷却中"
        case .doNotAsk: return "不再追问"
        }
    }

    private func fatigueText(_ fatigue: OwnerTruthInterviewSessionFatigue) -> String {
        switch fatigue {
        case .normal: return "正常"
        case .guarded: return "谨慎"
        case .exhausted: return "疲劳"
        }
    }

    private func unavailableText(_ notice: OwnerTruthInterviewOrchestrationNotice?) -> String {
        switch notice {
        case .qaOnlyDisabled:
            return "QA 开关未启用"
        case .invalidVault:
            return "当前档案空间不可用"
        case .accountUnavailable, .staleAccountLease:
            return "账号已变化，请重新进入"
        case .requestFailed, nil:
            return "引导策略暂不可用"
        }
    }
}

struct OwnerTruthInterviewOrchestrationUIQASmokeResult: Codable {
    static let fileName = "owner-truth-interview-orchestration-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let stateRendered: Bool
    let action: String?
    let reasonCode: String?
    let nextSessionState: String?
    let persistedLifecycle: String?
    let persistedBoundary: String?
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthInterviewOrchestrationUIQASmoke {
    static let sessionID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000267")!
    )
    static let signals = OwnerTruthInterviewOrchestrationSignals(userChangedTopic: true)

    static func makeViewController(
        accountLease: AccountLease
    ) -> OwnerTruthInterviewOrchestrationViewController {
        let client = InterviewOrchestrationUIQAClient(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            sessionID: sessionID
        )
        let controller = OwnerTruthInterviewOrchestrationViewController(
            accountLease: accountLease,
            sessionID: sessionID,
            client: client,
            qaGateEnabled: { OwnerTruthCandidateReviewQAGate.isEnabled }
        )
        let scenario = InterviewOrchestrationUIQAScenario()
        controller.onViewStateRendered = { state in
            scenario.consume(state)
        }
        return controller
    }

    static func writeFailure(_ reason: String) {
        write(
            OwnerTruthInterviewOrchestrationUIQASmokeResult(
                completed: false,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                stateRendered: false,
                action: nil,
                reasonCode: nil,
                nextSessionState: nil,
                persistedLifecycle: nil,
                persistedBoundary: nil,
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewOrchestrationSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: reason
            ),
            logPrefix: "failed"
        )
    }

    fileprivate static func writeCompleted(_ read: OwnerTruthInterviewOrchestrationRead) {
        let decision = read.decision
        let persisted = read.persistedSession
        let completed = OwnerTruthCandidateReviewQAGate.isEnabled
            && decision.action == .pause
            && decision.reasonCode == "topicChanged"
            && decision.nextSessionState == .paused
            && !decision.reviewBatchDue
            && persisted.lifecycle == .active
            && persisted.boundary == .open
            && persisted.ownerTurnCount == 1
        write(
            OwnerTruthInterviewOrchestrationUIQASmokeResult(
                completed: completed,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                stateRendered: true,
                action: decision.action.rawValue,
                reasonCode: decision.reasonCode,
                nextSessionState: decision.nextSessionState.rawValue,
                persistedLifecycle: persisted.lifecycle.rawValue,
                persistedBoundary: persisted.boundary.rawValue,
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewOrchestrationSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: completed ? nil : "unexpectedOrchestrationRead"
            ),
            logPrefix: completed ? "completed" : "failed"
        )
    }

    private static func write(_ result: OwnerTruthInterviewOrchestrationUIQASmokeResult, logPrefix: String) {
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewOrchestrationSmoke \(logPrefix) result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewOrchestrationSmoke \(logPrefix) write=\(error.localizedDescription)")
        }
    }
}

private final class InterviewOrchestrationUIQAScenario {
    private var didWrite = false

    func consume(_ state: OwnerTruthInterviewOrchestrationViewState) {
        guard !didWrite,
              case .ready = state.phase,
              let read = state.orchestration else {
            return
        }
        didWrite = true
        OwnerTruthInterviewOrchestrationUIQASmoke.writeCompleted(read)
    }
}

private final class InterviewOrchestrationUIQAClient: OwnerTruthInterviewOrchestrationClient {
    private let vaultID: OwnerTruthVaultID?
    private let sessionID: OwnerTruthRecordID

    init(vaultID: OwnerTruthVaultID?, sessionID: OwnerTruthRecordID) {
        self.vaultID = vaultID
        self.sessionID = sessionID
    }

    func fetchOwnerTruthInterviewOrchestration(
        vaultID: OwnerTruthVaultID,
        sessionID: OwnerTruthRecordID,
        signals: OwnerTruthInterviewOrchestrationSignals,
        completion: @escaping (Result<OwnerTruthInterviewOrchestrationRead, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              self.sessionID == sessionID,
              signals == OwnerTruthInterviewOrchestrationUIQASmoke.signals else {
            completion(.failure(InterviewOrchestrationUIQAClientError.invalidRequest))
            return
        }
        do {
            let read = try OwnerTruthInterviewOrchestrationRead(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewOrchestrationRead.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "orchestration": [
                        "schemaVersion": OwnerTruthInterviewOrchestrationRead.orchestrationSchemaVersion,
                        "policySchemaVersion": OwnerTruthInterviewOrchestrationRead.policySchemaVersion,
                        "decision": [
                            "schemaVersion": OwnerTruthInterviewOrchestrationRead.policySchemaVersion,
                            "action": OwnerTruthInterviewOrchestrationAction.pause.rawValue,
                            "reasonCode": "topicChanged",
                            "maxFollowupsRemaining": 0,
                            "reviewBatchDue": false,
                            "nextSessionState": OwnerTruthInterviewOrchestrationNextSessionState.paused.rawValue,
                            "consumesOneShotBoundary": false,
                        ],
                        "persistedSession": [
                            "state": OwnerTruthInterviewSessionLifecycle.active.rawValue,
                            "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                            "ownerTurnCount": 1,
                            "deepeningTurnCount": 0,
                            "candidateBatchTurnCount": 1,
                            "fatigue": OwnerTruthInterviewSessionFatigue.normal.rawValue,
                        ],
                        "transientSignals": OwnerTruthInterviewOrchestrationRead.transientSignalsDescriptor,
                    ],
                ],
                expectedVaultID: vaultID
            )
            completion(.success(read))
        } catch {
            completion(.failure(error))
        }
    }
}

private enum InterviewOrchestrationUIQAClientError: Error {
    case invalidRequest
}

#endif

// MARK: - Default-off interview natural-input QA

enum OwnerTruthInterviewNaturalInputPresentation: Equatable {
    case qa
    case product

    var navigationTitle: String {
        switch self {
        case .qa:
            return "自然输入（QA）"
        case .product:
            return "今天想聊点什么？"
        }
    }

    var subtitle: String {
        switch self {
        case .qa:
            return "仅用于受控 QA：提交内容不在回执中回显，不会生成记忆、候选或审核结果。"
        case .product:
            return "写下此刻想分享的故事。"
        }
    }

    var submitTitle: String {
        switch self {
        case .qa:
            return "提交受控输入"
        case .product:
            return "发送"
        }
    }
}

/// The QA presentation remains isolated behind its launch gate. The product
/// presentation is reached only through Echo's fresh release-policy gate.
final class OwnerTruthInterviewNaturalInputViewController: UIViewController {
    private let useCase: OwnerTruthInterviewNaturalInputUseCase
    private let guidedRecommendationUseCase: OwnerTruthGuidedRecommendationPresentationUseCase?
    private let presentation: OwnerTruthInterviewNaturalInputPresentation
    private let initialTopic: String?
    private let accountLease: AccountLease
    private let accountLeaseRuntime: AccountLeaseRuntimePort
    private let lifeMapClient: OwnerTruthLifeMapPresentationClient
    private let lifeMapPolicyAvailable: () -> Bool
    private let memorySearchClient: OwnerTruthMemorySearchPresentationClient
    private let memorySearchPolicyAvailable: () -> Bool
    private let interviewOutcomeClient: OwnerTruthInterviewOutcomePresentationClient
    private let interviewOutcomePolicyAvailable: () -> Bool
    private let reviewBatchInboxClient: OwnerTruthInterviewPendingReviewBatchInboxClient
    private let reviewBatchAcknowledgementClient: OwnerTruthInterviewReviewBatchAcknowledgementClient
    private let reviewBatchAcknowledgementPolicyAvailable: () -> Bool
    private let candidateProposalAdmissionClient: OwnerTruthInterviewCandidateProposalAdmissionClient
    private let candidateProposalAdmissionPolicyAvailable: () -> Bool
    private let candidateProposalStatusClient: OwnerTruthInterviewCandidateProposalStatusClient
    private let candidateProposalStatusPolicyAvailable: () -> Bool
    private let candidateProposalConfirmationInboxControllerProvider: (AccountLease, OwnerTruthRecordID) -> UIViewController
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let subtitleLabel = UILabel()
    private let memoryGapPromptLabel = UILabel()
    private let guidedRecommendationStack = UIStackView()
    private let guidedRecommendationTitleLabel = UILabel()
    private let guidedRecommendationPromptStack = UIStackView()
    private let guidedRecommendationActivePromptLabel = UILabel()
    private let lifeMapButton = UIButton(type: .system)
    private let memorySearchButton = UIButton(type: .system)
    private let interviewOutcomeButton = UIButton(type: .system)
    private let reviewBatchAcknowledgementEntryButton = UIButton(type: .system)
    private let candidateProposalAdmissionEntryButton = UIButton(type: .system)
    private let candidateProposalStatusEntryButton = UIButton(type: .system)
    private let statusLabel = UILabel()
    private let detailLabel = UILabel()
    private let inputTextView = UITextView()
    private let submitButton = UIButton(type: .system)
    private let endSessionButton = UIButton(type: .system)
    private let boundaryActionsStack = UIStackView()
    private let productBoundaryActionsRow = UIStackView()
    private let skipOnceButton = UIButton(type: .system)
    private let cooldownButton = UIButton(type: .system)
    private let doNotAskButton = UIButton(type: .system)
    private let topicSwitchButton = UIButton(type: .system)
    private let deepeningCompletedButton = UIButton(type: .system)
    private let summaryCompletedButton = UIButton(type: .system)
    private let restoreDoNotAskButton = UIButton(type: .system)
    private let restoreCooldownButton = UIButton(type: .system)

    private var renderedState: OwnerTruthInterviewNaturalInputViewState = .idle
    private var guidedRecommendationPrompts: [OwnerTruthGuidedRecommendationPrompt] = []
    private var isSubmittingGuidedRecommendationFeedback = false
    private var lastGuidedRecommendationFeedbackNotice: OwnerTruthGuidedRecommendationPresentationNotice?
    private var isActivatingGuidedRecommendation = false
    private var lastGuidedRecommendationActivationNotice: OwnerTruthGuidedRecommendationPresentationNotice?
    private var reviewBatchAcknowledgementUseCase: OwnerTruthInterviewReviewBatchAcknowledgementUseCase?
    private var reviewBatchAcknowledgementThreadID: OwnerTruthRecordID?
    private var reviewBatchAcknowledgementSessionID: OwnerTruthRecordID?
    private var reviewBatchAcknowledgementState: OwnerTruthInterviewReviewBatchAcknowledgementViewState = .idle
    private var candidateProposalAdmissionUseCase: OwnerTruthInterviewCandidateProposalAdmissionUseCase?
    private var candidateProposalAdmissionReviewBatchID: OwnerTruthRecordID?
    private var candidateProposalAdmissionState: OwnerTruthInterviewCandidateProposalAdmissionViewState = .idle
    private var candidateProposalStatusUseCase: OwnerTruthInterviewCandidateProposalStatusUseCase?
    private var candidateProposalStatusReviewBatchID: OwnerTruthRecordID?
    private var candidateProposalStatusState: OwnerTruthInterviewCandidateProposalStatusViewState = .idle
    private var memoryGapBaselineCaptured = false
    private var memoryGapBaselineMessageSequence = 0
    var onViewStateRendered: ((OwnerTruthInterviewNaturalInputViewState) -> Void)?

    var isTranscriptClearForQA: Bool {
        inputTextView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var renderedStatusTextForUIQA: String {
        statusLabel.text ?? ""
    }

    var renderedDetailTextForUIQA: String {
        detailLabel.text ?? ""
    }

    var renderedStateForUIQA: OwnerTruthInterviewNaturalInputViewState {
        renderedState
    }

    var reviewBatchAcknowledgementStateForUIQA: OwnerTruthInterviewReviewBatchAcknowledgementViewState {
        reviewBatchAcknowledgementState
    }

    var candidateProposalAdmissionStateForUIQA: OwnerTruthInterviewCandidateProposalAdmissionViewState {
        candidateProposalAdmissionState
    }

    var candidateProposalStatusStateForUIQA: OwnerTruthInterviewCandidateProposalStatusViewState {
        candidateProposalStatusState
    }

    var areBoundaryActionsVisibleForQA: Bool {
        presentation == .qa
            && boundaryActionsStack.superview != nil
            && !boundaryActionsStack.isHidden
    }

    var areProductBoundaryActionsVisibleForUIQA: Bool {
        presentation == .product
            && boundaryActionsStack.superview != nil
            && !boundaryActionsStack.isHidden
            && [skipOnceButton, cooldownButton, doNotAskButton].allSatisfy {
                $0.superview != nil && !$0.isHidden && $0.isEnabled
            }
    }

    var areProductBoundaryActionsReachableForUIQA: Bool {
        guard presentation == .product,
              boundaryActionsStack.superview != nil,
              !boundaryActionsStack.isHidden else {
            return false
        }
        layoutProductBoundaryActionsForUIQA()
        let boundaryRect = boundaryActionsStack.convert(boundaryActionsStack.bounds, to: scrollView)
        let insets = scrollView.adjustedContentInset
        let visibleBounds = CGRect(
            x: scrollView.contentOffset.x + insets.left,
            y: scrollView.contentOffset.y + insets.top,
            width: scrollView.bounds.width - insets.left - insets.right,
            height: scrollView.bounds.height - insets.top - insets.bottom
        ).insetBy(dx: 0, dy: 4)
        return visibleBounds.contains(boundaryRect)
    }

    var areQAOnlyBoundaryActionsHiddenForProductUIQA: Bool {
        presentation == .product
            && [
                topicSwitchButton,
                deepeningCompletedButton,
                summaryCompletedButton,
                restoreCooldownButton,
            ].allSatisfy { $0.superview == nil || $0.isHidden }
    }

    var isReviewBatchAcknowledgementEntryVisibleForUIQA: Bool {
        presentation == .product
            && reviewBatchAcknowledgementEntryButton.superview != nil
            && !reviewBatchAcknowledgementEntryButton.isHidden
            && reviewBatchAcknowledgementEntryButton.isEnabled
    }

    var isCandidateProposalAdmissionEntryVisibleForUIQA: Bool {
        presentation == .product
            && candidateProposalAdmissionEntryButton.superview != nil
            && !candidateProposalAdmissionEntryButton.isHidden
            && candidateProposalAdmissionEntryButton.isEnabled
    }

    var isCandidateProposalStatusEntryVisibleForUIQA: Bool {
        presentation == .product
            && candidateProposalStatusEntryButton.superview != nil
            && !candidateProposalStatusEntryButton.isHidden
            && candidateProposalStatusEntryButton.isEnabled
    }

    var candidateProposalStatusEntryTitleForUIQA: String {
        candidateProposalStatusEntryButton.configuration?.title
            ?? candidateProposalStatusEntryButton.currentTitle
            ?? ""
    }

    var isEndSessionActionVisibleForUIQA: Bool {
        presentation == .product
            && endSessionButton.superview != nil
            && !endSessionButton.isHidden
            && endSessionButton.isEnabled
    }

    var isDoNotAskRestoreActionVisibleForQA: Bool {
        presentation == .qa
            && restoreDoNotAskButton.superview != nil
            && !restoreDoNotAskButton.isHidden
    }

    var isCooldownRestoreActionVisibleForQA: Bool {
        presentation == .qa
            && restoreCooldownButton.superview != nil
            && !restoreCooldownButton.isHidden
    }

    var isTopicSwitchActionVisibleForQA: Bool {
        presentation == .qa
            && topicSwitchButton.superview != nil
            && !topicSwitchButton.isHidden
            && topicSwitchButton.isEnabled
    }

    var arePacingActionsVisibleForQA: Bool {
        presentation == .qa
            && deepeningCompletedButton.superview != nil
            && summaryCompletedButton.superview != nil
            && !deepeningCompletedButton.isHidden
            && !summaryCompletedButton.isHidden
            && deepeningCompletedButton.isEnabled
            && summaryCompletedButton.isEnabled
    }

    init(
        accountLease: AccountLease,
        client: OwnerTruthInterviewNaturalInputClient = DreamJourneyBackendClient.shared,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        presentation: OwnerTruthInterviewNaturalInputPresentation = .qa,
        initialTopic: String? = nil,
        guidedRecommendationClient: OwnerTruthGuidedRecommendationPresentationClient = DreamJourneyBackendClient.shared,
        guidedRecommendationPolicyAvailable: @escaping () -> Bool = {
            return FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .echoGuidedRecommendations)
                .allowed
        },
        lifeMapClient: OwnerTruthLifeMapPresentationClient = DreamJourneyBackendClient.shared,
        lifeMapPolicyAvailable: @escaping () -> Bool = {
            return FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthLifeMap)
                .allowed
        },
        memorySearchClient: OwnerTruthMemorySearchPresentationClient = DreamJourneyBackendClient.shared,
        memorySearchPolicyAvailable: @escaping () -> Bool = {
            return FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthMemorySearch)
                .allowed
        },
        interviewOutcomeClient: OwnerTruthInterviewOutcomePresentationClient = DreamJourneyBackendClient.shared,
        interviewOutcomePolicyAvailable: @escaping () -> Bool = {
            return FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthInterviewOutcome)
                .allowed
        },
        reviewBatchInboxClient: OwnerTruthInterviewPendingReviewBatchInboxClient = DreamJourneyBackendClient.shared,
        reviewBatchAcknowledgementClient: OwnerTruthInterviewReviewBatchAcknowledgementClient = DreamJourneyBackendClient.shared,
        reviewBatchAcknowledgementPolicyAvailable: @escaping () -> Bool = {
            FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .echoTextInput)
                .allowed
        },
        candidateProposalAdmissionClient: OwnerTruthInterviewCandidateProposalAdmissionClient = DreamJourneyBackendClient.shared,
        candidateProposalAdmissionPolicyAvailable: @escaping () -> Bool = {
            return FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthCandidateReview)
                .allowed
        },
        candidateProposalStatusClient: OwnerTruthInterviewCandidateProposalStatusClient = DreamJourneyBackendClient.shared,
        candidateProposalStatusPolicyAvailable: @escaping () -> Bool = {
            return FeatureGateService.shared
                .requestServerPolicyManagedDecision(for: .ownerTruthCandidateReview)
                .allowed
        },
        candidateProposalConfirmationInboxControllerProvider: @escaping (AccountLease, OwnerTruthRecordID) -> UIViewController = {
            accountLease,
            reviewBatchID in
            OwnerTruthInterviewCandidateConfirmationInboxViewController(
                accountLease: accountLease,
                focusedReviewBatchID: reviewBatchID
            )
        },
        qaGateEnabled: @escaping () -> Bool = { OwnerTruthCandidateReviewQAGate.isEnabled }
    ) {
        self.presentation = presentation
        self.initialTopic = initialTopic.map {
            String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
        }.flatMap { $0.isEmpty ? nil : $0 }
        self.accountLease = accountLease
        self.accountLeaseRuntime = accountLeaseRuntime
        self.lifeMapClient = lifeMapClient
        self.lifeMapPolicyAvailable = lifeMapPolicyAvailable
        self.memorySearchClient = memorySearchClient
        self.memorySearchPolicyAvailable = memorySearchPolicyAvailable
        self.interviewOutcomeClient = interviewOutcomeClient
        self.interviewOutcomePolicyAvailable = interviewOutcomePolicyAvailable
        self.reviewBatchInboxClient = reviewBatchInboxClient
        self.reviewBatchAcknowledgementClient = reviewBatchAcknowledgementClient
        self.reviewBatchAcknowledgementPolicyAvailable = reviewBatchAcknowledgementPolicyAvailable
        self.candidateProposalAdmissionClient = candidateProposalAdmissionClient
        self.candidateProposalAdmissionPolicyAvailable = candidateProposalAdmissionPolicyAvailable
        self.candidateProposalStatusClient = candidateProposalStatusClient
        self.candidateProposalStatusPolicyAvailable = candidateProposalStatusPolicyAvailable
        self.candidateProposalConfirmationInboxControllerProvider = candidateProposalConfirmationInboxControllerProvider
        self.useCase = OwnerTruthInterviewNaturalInputUseCase(
            accountLease: accountLease,
            client: client,
            accountLeaseRuntime: accountLeaseRuntime,
            qaGateEnabled: qaGateEnabled
        )
        self.guidedRecommendationUseCase = presentation == .product
            ? OwnerTruthGuidedRecommendationPresentationUseCase(
                accountLease: accountLease,
                client: guidedRecommendationClient,
                accountLeaseRuntime: accountLeaseRuntime,
                releasePolicyAvailable: guidedRecommendationPolicyAvailable
            )
            : nil
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = presentation.navigationTitle
        view.backgroundColor = DJDesignTokens.Color.background
        configureView()
        configureUseCase()
        render(useCase.viewState)
        useCase.send(.start)
        guidedRecommendationUseCase?.refresh()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = DJDesignTokens.Color.textPrimary
        navigationController?.navigationBar.titleTextAttributes = [
            .foregroundColor: DJDesignTokens.Color.textPrimary,
            .font: DJDesignTokens.Font.title(18),
        ]
    }

    func submitQAFixture(_ text: String) {
        inputTextView.text = text
        submitInput()
    }

    func endQAFixture() {
        guard isEndSessionActionVisibleForUIQA else { return }
        endSessionTapped()
    }

    func revealProductBoundaryActionsForUIQA() {
        guard presentation == .product else { return }
        layoutProductBoundaryActionsForUIQA()
        let boundaryRect = boundaryActionsStack.convert(boundaryActionsStack.bounds, to: scrollView)
        let insets = scrollView.adjustedContentInset
        let minimumOffsetY = -insets.top
        let maximumOffsetY = max(
            minimumOffsetY,
            scrollView.contentSize.height - scrollView.bounds.height + insets.bottom
        )
        let targetOffsetY = min(
            maximumOffsetY,
            max(
                minimumOffsetY,
                boundaryRect.maxY - scrollView.bounds.height + insets.bottom + 16
            )
        )
        scrollView.setContentOffset(
            CGPoint(x: scrollView.contentOffset.x, y: targetOffsetY),
            animated: false
        )
        layoutProductBoundaryActionsForUIQA()
    }

    private func layoutProductBoundaryActionsForUIQA() {
        view.window?.layoutIfNeeded()
        view.superview?.layoutIfNeeded()
        view.layoutIfNeeded()
        scrollView.layoutIfNeeded()
    }

    private func configureView() {
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = true
        scrollView.keyboardDismissMode = .interactive
        scrollView.accessibilityIdentifier = "owner-truth-interview-natural-input-scroll"

        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.spacing = 14
        stackView.isLayoutMarginsRelativeArrangement = true
        stackView.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 24,
            leading: DJDesignTokens.Spacing.page,
            bottom: 24,
            trailing: DJDesignTokens.Spacing.page
        )

        subtitleLabel.text = presentation.subtitle
        applyDynamicType(
            to: subtitleLabel,
            baseFont: DJDesignTokens.Font.body(14),
            textStyle: .subheadline
        )
        subtitleLabel.textColor = DJDesignTokens.Color.textTertiary
        subtitleLabel.numberOfLines = 0

        applyDynamicType(
            to: memoryGapPromptLabel,
            baseFont: DJDesignTokens.Font.body(16),
            textStyle: .body
        )
        memoryGapPromptLabel.textColor = DJDesignTokens.Color.textPrimary
        memoryGapPromptLabel.numberOfLines = 0
        memoryGapPromptLabel.accessibilityIdentifier = "owner-truth-interview-memory-gap-prompt"
        memoryGapPromptLabel.isHidden = initialTopic == nil
        updateMemoryGapPrompt(submittedMessageCount: 0, lifecycle: nil)

        configureGuidedRecommendations()
        configureLifeMapEntry()
        configureMemorySearchEntry()
        configureInterviewOutcomeEntry()
        configureReviewBatchAcknowledgementEntry()
        configureCandidateProposalAdmissionEntry()
        configureCandidateProposalStatusEntry()

        applyDynamicType(
            to: statusLabel,
            baseFont: DJDesignTokens.Font.title(20),
            textStyle: .title2
        )
        statusLabel.textColor = DJDesignTokens.Color.textPrimary
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "owner-truth-interview-natural-input-status"

        applyDynamicType(
            to: detailLabel,
            baseFont: DJDesignTokens.Font.body(15),
            textStyle: .body
        )
        detailLabel.textColor = DJDesignTokens.Color.textSecondary
        detailLabel.numberOfLines = 0
        detailLabel.accessibilityIdentifier = "owner-truth-interview-natural-input-detail"

        inputTextView.font = dynamicFont(DJDesignTokens.Font.body(16), textStyle: .body)
        inputTextView.adjustsFontForContentSizeCategory = true
        inputTextView.textColor = DJDesignTokens.Color.textPrimary
        inputTextView.backgroundColor = DJDesignTokens.Color.surface
        inputTextView.layer.cornerRadius = 12
        inputTextView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        inputTextView.accessibilityIdentifier = "owner-truth-interview-natural-input-text"
        inputTextView.heightAnchor.constraint(greaterThanOrEqualToConstant: 108).isActive = true

        submitButton.setTitle(presentation.submitTitle, for: .normal)
        applyDynamicType(
            to: submitButton,
            baseFont: DJDesignTokens.Font.body(16),
            textStyle: .body
        )
        submitButton.setTitleColor(.white, for: .normal)
        submitButton.backgroundColor = DJDesignTokens.Color.accent
        submitButton.layer.cornerRadius = 10
        submitButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 46).isActive = true
        submitButton.addTarget(self, action: #selector(submitTapped), for: .touchUpInside)
        submitButton.accessibilityIdentifier = "owner-truth-interview-natural-input-submit"

        endSessionButton.setTitle("结束这次分享", for: .normal)
        applyDynamicType(
            to: endSessionButton,
            baseFont: DJDesignTokens.Font.body(14),
            textStyle: .subheadline
        )
        endSessionButton.setTitleColor(DJDesignTokens.Color.textSecondary, for: .normal)
        endSessionButton.backgroundColor = .clear
        endSessionButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true
        endSessionButton.addTarget(self, action: #selector(endSessionTapped), for: .touchUpInside)
        endSessionButton.accessibilityIdentifier = "owner-truth-interview-natural-input-end"
        endSessionButton.isHidden = true

        configureBoundaryControls()
        stackView.addArrangedSubview(subtitleLabel)
        if initialTopic != nil {
            stackView.addArrangedSubview(memoryGapPromptLabel)
        }
        if presentation == .product {
            stackView.addArrangedSubview(guidedRecommendationStack)
            stackView.addArrangedSubview(lifeMapButton)
            stackView.addArrangedSubview(memorySearchButton)
            stackView.addArrangedSubview(interviewOutcomeButton)
            stackView.addArrangedSubview(reviewBatchAcknowledgementEntryButton)
            stackView.addArrangedSubview(candidateProposalAdmissionEntryButton)
            stackView.addArrangedSubview(candidateProposalStatusEntryButton)
        }
        [statusLabel, detailLabel, inputTextView, submitButton].forEach(stackView.addArrangedSubview)
        if presentation == .product {
            stackView.addArrangedSubview(endSessionButton)
        }
        if presentation == .qa || presentation == .product {
            stackView.addArrangedSubview(boundaryActionsStack)
        }
        view.addSubview(scrollView)
        scrollView.addSubview(stackView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    private func configureUseCase() {
        useCase.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                render(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.render(state)
                }
            }
        }
        guidedRecommendationUseCase?.onViewStateChange = { [weak self] state in
            guard let self else { return }
            if Thread.isMainThread {
                renderGuidedRecommendations(state)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.renderGuidedRecommendations(state)
                }
            }
        }
        if let guidedRecommendationUseCase {
            renderGuidedRecommendations(guidedRecommendationUseCase.viewState)
        }
    }

    private func configureGuidedRecommendations() {
        guidedRecommendationStack.axis = .vertical
        guidedRecommendationStack.alignment = .fill
        guidedRecommendationStack.spacing = 8
        guidedRecommendationStack.isHidden = true
        guidedRecommendationStack.accessibilityIdentifier = "owner-truth-guided-recommendations"

        guidedRecommendationTitleLabel.text = "可以从这里开始"
        applyDynamicType(
            to: guidedRecommendationTitleLabel,
            baseFont: DJDesignTokens.Font.label(13),
            textStyle: .caption1
        )
        guidedRecommendationTitleLabel.textColor = DJDesignTokens.Color.textTertiary

        guidedRecommendationPromptStack.axis = .vertical
        guidedRecommendationPromptStack.alignment = .fill
        guidedRecommendationPromptStack.spacing = 8

        applyDynamicType(
            to: guidedRecommendationActivePromptLabel,
            baseFont: DJDesignTokens.Font.body(16),
            textStyle: .body
        )
        guidedRecommendationActivePromptLabel.textColor = DJDesignTokens.Color.textPrimary
        guidedRecommendationActivePromptLabel.numberOfLines = 0
        guidedRecommendationActivePromptLabel.accessibilityIdentifier =
            "owner-truth-guided-recommendation-active-prompt"
        guidedRecommendationActivePromptLabel.isHidden = true

        guidedRecommendationStack.addArrangedSubview(guidedRecommendationTitleLabel)
        guidedRecommendationStack.addArrangedSubview(guidedRecommendationPromptStack)
        guidedRecommendationStack.addArrangedSubview(guidedRecommendationActivePromptLabel)
    }

    private func configureLifeMapEntry() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "人生地图"
        configuration.image = UIImage(systemName: "map")
        configuration.imagePadding = 8
        configuration.baseForegroundColor = DJDesignTokens.Color.textPrimary
        configuration.baseBackgroundColor = DJDesignTokens.Color.surface
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        lifeMapButton.configuration = configuration
        lifeMapButton.contentHorizontalAlignment = .leading
        lifeMapButton.layer.cornerRadius = 10
        lifeMapButton.accessibilityIdentifier = "owner-truth-life-map-entry"
        lifeMapButton.accessibilityLabel = "查看人生地图"
        lifeMapButton.addTarget(self, action: #selector(lifeMapTapped), for: .touchUpInside)
        lifeMapButton.isHidden = presentation != .product || !lifeMapPolicyAvailable()
    }

    private func configureMemorySearchEntry() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "回顾检索"
        configuration.image = UIImage(systemName: "magnifyingglass")
        configuration.imagePadding = 8
        configuration.baseForegroundColor = DJDesignTokens.Color.textPrimary
        configuration.baseBackgroundColor = DJDesignTokens.Color.surface
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        memorySearchButton.configuration = configuration
        memorySearchButton.contentHorizontalAlignment = .leading
        memorySearchButton.layer.cornerRadius = 10
        memorySearchButton.accessibilityIdentifier = "owner-truth-memory-search-entry"
        memorySearchButton.accessibilityLabel = "回顾已确认的记忆"
        memorySearchButton.addTarget(self, action: #selector(memorySearchTapped), for: .touchUpInside)
        memorySearchButton.isHidden = presentation != .product || !memorySearchPolicyAvailable()
    }

    private func configureInterviewOutcomeEntry() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "本次回顾"
        configuration.image = UIImage(systemName: "text.badge.checkmark")
        configuration.imagePadding = 8
        configuration.baseForegroundColor = DJDesignTokens.Color.textPrimary
        configuration.baseBackgroundColor = DJDesignTokens.Color.surface
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        interviewOutcomeButton.configuration = configuration
        interviewOutcomeButton.contentHorizontalAlignment = .leading
        interviewOutcomeButton.layer.cornerRadius = 10
        interviewOutcomeButton.accessibilityIdentifier = "owner-truth-interview-outcome-entry"
        interviewOutcomeButton.accessibilityLabel = "查看本次回顾"
        interviewOutcomeButton.addTarget(
            self,
            action: #selector(interviewOutcomeTapped),
            for: .touchUpInside
        )
        interviewOutcomeButton.isHidden = presentation != .product || !interviewOutcomePolicyAvailable()
        interviewOutcomeButton.isEnabled = false
        interviewOutcomeButton.alpha = 0.45
    }

    private func configureReviewBatchAcknowledgementEntry() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "确认进入整理"
        configuration.image = UIImage(systemName: "tray.and.arrow.down")
        configuration.imagePadding = 8
        configuration.baseForegroundColor = DJDesignTokens.Color.textPrimary
        configuration.baseBackgroundColor = DJDesignTokens.Color.surface
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        reviewBatchAcknowledgementEntryButton.configuration = configuration
        reviewBatchAcknowledgementEntryButton.contentHorizontalAlignment = .leading
        reviewBatchAcknowledgementEntryButton.layer.cornerRadius = 10
        reviewBatchAcknowledgementEntryButton.accessibilityIdentifier =
            "owner-truth-interview-review-batch-acknowledgement-entry"
        reviewBatchAcknowledgementEntryButton.accessibilityLabel = "确认进入整理"
        reviewBatchAcknowledgementEntryButton.isHidden = true
        reviewBatchAcknowledgementEntryButton.addTarget(
            self,
            action: #selector(reviewBatchAcknowledgementEntryTapped),
            for: .touchUpInside
        )
    }

    private func configureCandidateProposalAdmissionEntry() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "开始整理"
        configuration.image = UIImage(systemName: "sparkles")
        configuration.imagePadding = 8
        configuration.baseForegroundColor = DJDesignTokens.Color.textPrimary
        configuration.baseBackgroundColor = DJDesignTokens.Color.surface
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        candidateProposalAdmissionEntryButton.configuration = configuration
        candidateProposalAdmissionEntryButton.contentHorizontalAlignment = .leading
        candidateProposalAdmissionEntryButton.layer.cornerRadius = 10
        candidateProposalAdmissionEntryButton.accessibilityIdentifier =
            "owner-truth-interview-candidate-proposal-admission-entry"
        candidateProposalAdmissionEntryButton.accessibilityLabel = "开始整理"
        candidateProposalAdmissionEntryButton.isHidden = true
        candidateProposalAdmissionEntryButton.addTarget(
            self,
            action: #selector(candidateProposalAdmissionEntryTapped),
            for: .touchUpInside
        )
    }

    private func configureCandidateProposalStatusEntry() {
        var configuration = UIButton.Configuration.tinted()
        configuration.title = "查看整理进度"
        configuration.image = UIImage(systemName: "clock.arrow.circlepath")
        configuration.imagePadding = 8
        configuration.baseForegroundColor = DJDesignTokens.Color.textPrimary
        configuration.baseBackgroundColor = DJDesignTokens.Color.surface
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 12,
            leading: 14,
            bottom: 12,
            trailing: 14
        )
        candidateProposalStatusEntryButton.configuration = configuration
        candidateProposalStatusEntryButton.contentHorizontalAlignment = .leading
        candidateProposalStatusEntryButton.layer.cornerRadius = 10
        candidateProposalStatusEntryButton.accessibilityIdentifier =
            "owner-truth-interview-candidate-proposal-status-entry"
        candidateProposalStatusEntryButton.accessibilityLabel = "查看整理进度"
        candidateProposalStatusEntryButton.isHidden = true
        candidateProposalStatusEntryButton.addTarget(
            self,
            action: #selector(candidateProposalStatusEntryTapped),
            for: .touchUpInside
        )
    }

    private func renderGuidedRecommendations(
        _ state: OwnerTruthGuidedRecommendationPresentationViewState
    ) {
        renderGuidedRecommendationFeedbackNoticeIfNeeded(state)
        renderGuidedRecommendationActivationNoticeIfNeeded(state)
        guard presentation == .product else {
            guidedRecommendationPrompts = []
            clearGuidedRecommendationPromptButtons()
            guidedRecommendationActivePromptLabel.isHidden = true
            guidedRecommendationStack.isHidden = true
            return
        }
        if let activePrompt = state.activePrompt {
            guidedRecommendationPrompts = []
            clearGuidedRecommendationPromptButtons()
            guidedRecommendationTitleLabel.text = "想听你说说"
            guidedRecommendationActivePromptLabel.text = activePrompt.question
            guidedRecommendationActivePromptLabel.isHidden = false
            guidedRecommendationStack.isHidden = false
            return
        }
        guard presentation == .product,
              state.phase == .ready,
              !state.prompts.isEmpty else {
            guidedRecommendationPrompts = []
            clearGuidedRecommendationPromptButtons()
            guidedRecommendationActivePromptLabel.isHidden = true
            guidedRecommendationStack.isHidden = true
            return
        }

        guidedRecommendationPrompts = state.prompts
        clearGuidedRecommendationPromptButtons()
        guidedRecommendationTitleLabel.text = "可以从这里开始"
        guidedRecommendationActivePromptLabel.isHidden = true
        for (index, prompt) in state.prompts.enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 8

            let button = UIButton(type: .system)
            button.tag = index
            button.contentHorizontalAlignment = .leading
            button.contentVerticalAlignment = .center
            applyDynamicType(
                to: button,
                baseFont: DJDesignTokens.Font.body(15),
                textStyle: .body
            )
            button.titleLabel?.numberOfLines = 0
            button.titleLabel?.lineBreakMode = .byWordWrapping
            button.titleLabel?.textAlignment = .left
            button.setTitle("\(prompt.label)\n\(prompt.question)", for: .normal)
            button.setTitleColor(DJDesignTokens.Color.textPrimary, for: .normal)
            button.backgroundColor = DJDesignTokens.Color.surfaceContainer.withAlphaComponent(0.72)
            button.layer.cornerRadius = 10
            button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
            button.addTarget(
                self,
                action: #selector(guidedRecommendationTapped(_:)),
                for: .touchUpInside
            )
            button.accessibilityIdentifier = "owner-truth-guided-recommendation-\(prompt.slot.rawValue)"
            row.addArrangedSubview(button)

            let actionsButton = UIButton(type: .system)
            actionsButton.tag = index
            var configuration = UIButton.Configuration.plain()
            configuration.image = UIImage(systemName: "ellipsis")
            configuration.baseForegroundColor = DJDesignTokens.Color.textSecondary
            configuration.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
            actionsButton.configuration = configuration
            actionsButton.widthAnchor.constraint(equalToConstant: 40).isActive = true
            actionsButton.heightAnchor.constraint(equalToConstant: 40).isActive = true
            actionsButton.accessibilityLabel = "调整引导问题"
            actionsButton.accessibilityIdentifier = "owner-truth-guided-recommendation-actions-\(prompt.slot.rawValue)"
            actionsButton.addTarget(
                self,
                action: #selector(guidedRecommendationActionsTapped(_:)),
                for: .touchUpInside
            )
            row.addArrangedSubview(actionsButton)
            guidedRecommendationPromptStack.addArrangedSubview(row)
        }
        guidedRecommendationStack.isHidden = false
    }

    private func renderGuidedRecommendationFeedbackNoticeIfNeeded(
        _ state: OwnerTruthGuidedRecommendationPresentationViewState
    ) {
        guard isSubmittingGuidedRecommendationFeedback else { return }

        guard let notice = state.notice else {
            if state.phase == .ready {
                isSubmittingGuidedRecommendationFeedback = false
                lastGuidedRecommendationFeedbackNotice = nil
            }
            return
        }
        guard notice == .feedbackRequestFailed || notice == .contractMismatch,
              notice != lastGuidedRecommendationFeedbackNotice else {
            return
        }

        isSubmittingGuidedRecommendationFeedback = false
        lastGuidedRecommendationFeedbackNotice = notice
        let message: String
        switch notice {
        case .contractMismatch:
            message = "这些引导问题已经更新，请重新选择。"
        case .feedbackRequestFailed:
            message = "暂时无法更新问题，请稍后重试。"
        default:
            return
        }
        let alert = UIAlertController(
            title: "暂时无法调整问题",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private func renderGuidedRecommendationActivationNoticeIfNeeded(
        _ state: OwnerTruthGuidedRecommendationPresentationViewState
    ) {
        guard isActivatingGuidedRecommendation else { return }

        guard let notice = state.notice else {
            if state.phase == .ready, state.activePrompt != nil {
                isActivatingGuidedRecommendation = false
                lastGuidedRecommendationActivationNotice = nil
            }
            return
        }
        guard notice == .activationRequestFailed || notice == .contractMismatch,
              notice != lastGuidedRecommendationActivationNotice else {
            return
        }

        isActivatingGuidedRecommendation = false
        lastGuidedRecommendationActivationNotice = notice
        let message: String
        switch notice {
        case .contractMismatch:
            message = "这个引导已经更新，请重新选择。"
        case .activationRequestFailed:
            message = "暂时无法开始这个引导，请稍后重试。"
        default:
            return
        }
        let alert = UIAlertController(
            title: "暂时无法开始",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private func clearGuidedRecommendationPromptButtons() {
        guidedRecommendationPromptStack.arrangedSubviews.forEach { view in
            guidedRecommendationPromptStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
    }

    private func render(_ state: OwnerTruthInterviewNaturalInputViewState) {
        renderedState = state
        let canContinue = state.continuation?.canContinue ?? true
        let canSubmit = state.phase == .ready && canContinue
        let canSetBoundary = (presentation == .qa || presentation == .product)
            && state.phase == .ready
            && state.latestReceipt?.boundary == .open
            && canContinue
        let canRestoreDoNotAsk = (presentation == .qa || presentation == .product)
            && state.phase == .ready
            && state.latestReceipt?.boundary == .doNotAsk
        let canRestoreCooldown = presentation == .qa
            && state.phase == .ready
            && state.latestReceipt?.boundary == .cooldown
        let canSwitchTopic = presentation == .qa
            && state.phase == .ready
            && state.latestReceipt?.lifecycle == .active
            && canContinue
        let canRecordPacing = presentation == .qa
            && state.phase == .ready
            && state.latestReceipt?.lifecycle == .active
            && state.latestReceipt?.boundary == .open
            && canContinue
        let canEnd = presentation == .product
            && state.phase == .ready
            && state.latestReceipt?.lifecycle == .active
            && state.latestReceipt?.boundary == .open
            && state.latestReceipt?.messageSequence != nil
            && canContinue
        inputTextView.isEditable = canSubmit
        submitButton.isEnabled = canSubmit
        submitButton.alpha = canSubmit ? 1 : 0.45
        endSessionButton.isHidden = !canEnd
        endSessionButton.isEnabled = canEnd
        endSessionButton.alpha = canEnd ? 1 : 0
        [skipOnceButton, cooldownButton, doNotAskButton].forEach { button in
            button.isEnabled = canSetBoundary
            button.alpha = canSetBoundary ? 1 : 0.45
        }
        topicSwitchButton.isEnabled = canSwitchTopic
        topicSwitchButton.alpha = canSwitchTopic ? 1 : 0.45
        [deepeningCompletedButton, summaryCompletedButton].forEach { button in
            button.isEnabled = canRecordPacing
            button.alpha = canRecordPacing ? 1 : 0.45
        }
        restoreDoNotAskButton.isHidden = !canRestoreDoNotAsk
        restoreDoNotAskButton.isEnabled = canRestoreDoNotAsk
        restoreDoNotAskButton.alpha = canRestoreDoNotAsk ? 1 : 0.45
        restoreCooldownButton.isHidden = !canRestoreCooldown
        restoreCooldownButton.isEnabled = canRestoreCooldown
        restoreCooldownButton.alpha = canRestoreCooldown ? 1 : 0.45
        let canReadInterviewOutcome = presentation == .product
            && interviewOutcomePolicyAvailable()
            && state.latestReceipt != nil
        interviewOutcomeButton.isHidden = presentation != .product || !interviewOutcomePolicyAvailable()
        interviewOutcomeButton.isEnabled = canReadInterviewOutcome
        interviewOutcomeButton.alpha = canReadInterviewOutcome ? 1 : 0.45
        resetReviewBatchAcknowledgementIfNeeded(for: state)
        updateReviewBatchAcknowledgementEntry(for: state)
        resetCandidateProposalAdmissionIfNeeded()
        updateCandidateProposalAdmissionEntry(for: state)
        resetCandidateProposalStatusIfNeeded()
        updateCandidateProposalStatusEntry(for: state)
        statusLabel.text = statusText(for: state)
        detailLabel.text = detailText(for: state)
        if initialTopic != nil,
           !memoryGapBaselineCaptured,
           state.phase == .ready,
           let receipt = state.latestReceipt {
            memoryGapBaselineCaptured = true
            memoryGapBaselineMessageSequence = receipt.messageSequence ?? 0
        }
        let currentMessageSequence = state.latestReceipt?.messageSequence ?? 0
        updateMemoryGapPrompt(
            submittedMessageCount: max(0, currentMessageSequence - memoryGapBaselineMessageSequence),
            lifecycle: state.latestReceipt?.lifecycle
        )
        onViewStateRendered?(state)
    }

    private func updateMemoryGapPrompt(
        submittedMessageCount: Int,
        lifecycle: OwnerTruthInterviewSessionLifecycle?
    ) {
        guard let initialTopic else { return }
        if lifecycle == .ended {
            memoryGapPromptLabel.text = "这次分享已进入整理流程。系统会生成候选记忆，确认后才会进入正式记忆。"
        } else if submittedMessageCount > 1 {
            memoryGapPromptLabel.text = "还有什么细节是你希望以后也能被记住的？说完后可点「结束这次分享」进入归纳与确认。"
        } else if submittedMessageCount == 1 {
            memoryGapPromptLabel.text = "谢谢你告诉我这些。还有哪些人物、地点或感受，能让这段经历更完整？"
        } else {
            memoryGapPromptLabel.text = "关于「\(initialTopic)」，这段记忆还没有被收录。你愿意先说说自己记得的部分吗？"
        }
    }

    @objc private func submitTapped() {
        submitInput()
    }

    @objc private func endSessionTapped() {
        guard presentation == .product,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.lifecycle == .active,
              renderedState.latestReceipt?.boundary == .open,
              renderedState.latestReceipt?.messageSequence != nil,
              renderedState.continuation?.canContinue ?? true else {
            return
        }
        useCase.send(.end)
    }

    @objc private func guidedRecommendationTapped(_ sender: UIButton) {
        guard guidedRecommendationPrompts.indices.contains(sender.tag) else { return }
        let prompt = guidedRecommendationPrompts[sender.tag]
        isActivatingGuidedRecommendation = true
        lastGuidedRecommendationActivationNotice = nil
        guidedRecommendationUseCase?.activate(slot: prompt.slot)
    }

    @objc private func guidedRecommendationActionsTapped(_ sender: UIButton) {
        guard guidedRecommendationPrompts.indices.contains(sender.tag) else { return }
        let prompt = guidedRecommendationPrompts[sender.tag]
        let alert = UIAlertController(
            title: "调整引导",
            message: "可换一个问题、调整方向，或稍后再聊。",
            preferredStyle: .actionSheet
        )
        alert.addAction(UIAlertAction(title: "换一个问题", style: .default) { [weak self] _ in
            self?.submitGuidedRecommendationFeedback(
                slot: prompt.slot,
                action: .replace,
                reason: .questionWording
            )
        })
        alert.addAction(UIAlertAction(title: "不想聊这个方向", style: .default) { [weak self] _ in
            self?.submitGuidedRecommendationFeedback(
                slot: prompt.slot,
                action: .notInterested,
                reason: .topicPreference
            )
        })
        alert.addAction(UIAlertAction(title: "以后再聊", style: .default) { [weak self] _ in
            self?.submitGuidedRecommendationFeedback(
                slot: prompt.slot,
                action: .defer,
                reason: .timing
            )
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let popover = alert.popoverPresentationController {
            popover.sourceView = sender
            popover.sourceRect = sender.bounds
        }
        present(alert, animated: true)
    }

    private func submitGuidedRecommendationFeedback(
        slot: OwnerTruthKnowledgeRecommendationSlot,
        action: OwnerTruthGuidedRecommendationFeedbackAction,
        reason: OwnerTruthGuidedRecommendationFeedbackReason
    ) {
        guard let guidedRecommendationUseCase else { return }
        isSubmittingGuidedRecommendationFeedback = true
        lastGuidedRecommendationFeedbackNotice = nil
        guidedRecommendationUseCase.submitFeedback(
            slot: slot,
            action: action,
            reason: reason
        )
    }

    private func submitInput() {
        let text = inputTextView.text ?? ""
        let normalizedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let isBoundedInput = !normalizedText.isEmpty
            && normalizedText.count <= OwnerTruthInterviewNaturalInputAppendCommand.maximumCharacterCount

        // Clear an accepted private input before issuing the command so a
        // synchronous fake client cannot race the UI back to `.ready` first.
        if isBoundedInput {
            inputTextView.text = ""
        }
        useCase.send(.submit(text: text))
    }

    @objc private func lifeMapTapped() {
        guard presentation == .product, lifeMapPolicyAvailable() else {
            lifeMapButton.isHidden = true
            return
        }
        let controller = OwnerTruthLifeMapViewController(
            accountLease: accountLease,
            client: lifeMapClient,
            releasePolicyAvailable: lifeMapPolicyAvailable
        )
        navigationController?.pushViewController(controller, animated: true)
    }

    @objc private func memorySearchTapped() {
        guard presentation == .product, memorySearchPolicyAvailable() else {
            memorySearchButton.isHidden = true
            return
        }
        let controller = OwnerTruthMemorySearchViewController(
            accountLease: accountLease,
            client: memorySearchClient,
            releasePolicyAvailable: memorySearchPolicyAvailable
        )
        navigationController?.pushViewController(controller, animated: true)
    }

    @objc private func interviewOutcomeTapped() {
        guard presentation == .product,
              interviewOutcomePolicyAvailable(),
              let sessionID = renderedState.latestReceipt?.sessionID else {
            interviewOutcomeButton.isHidden = true
            return
        }
        let controller = OwnerTruthInterviewOutcomeViewController(
            accountLease: accountLease,
            sessionID: sessionID,
            client: interviewOutcomeClient,
            releasePolicyAvailable: interviewOutcomePolicyAvailable
        )
        navigationController?.pushViewController(controller, animated: true)
    }

    private func resetReviewBatchAcknowledgementIfNeeded(
        for state: OwnerTruthInterviewNaturalInputViewState
    ) {
        guard state.continuation?.state == .reviewPending,
              let receipt = state.latestReceipt else {
            reviewBatchAcknowledgementUseCase = nil
            reviewBatchAcknowledgementThreadID = nil
            reviewBatchAcknowledgementSessionID = nil
            reviewBatchAcknowledgementState = .idle
            return
        }

        guard let acknowledgedThreadID = reviewBatchAcknowledgementThreadID,
              let acknowledgedSessionID = reviewBatchAcknowledgementSessionID,
              acknowledgedThreadID != receipt.threadID
                || acknowledgedSessionID != receipt.sessionID else {
            return
        }
        reviewBatchAcknowledgementUseCase = nil
        reviewBatchAcknowledgementThreadID = nil
        reviewBatchAcknowledgementSessionID = nil
        reviewBatchAcknowledgementState = .idle
    }

    private func resetCandidateProposalAdmissionIfNeeded() {
        guard reviewBatchAcknowledgementState.phase == .acknowledged,
              let acknowledgementReceipt = reviewBatchAcknowledgementState.receipt else {
            candidateProposalAdmissionUseCase = nil
            candidateProposalAdmissionReviewBatchID = nil
            candidateProposalAdmissionState = .idle
            resetCandidateProposalStatus()
            return
        }

        guard let admittedReviewBatchID = candidateProposalAdmissionReviewBatchID,
              admittedReviewBatchID != acknowledgementReceipt.reviewBatchID else {
            return
        }
        candidateProposalAdmissionUseCase = nil
        candidateProposalAdmissionReviewBatchID = nil
        candidateProposalAdmissionState = .idle
        resetCandidateProposalStatus()
    }

    private func resetCandidateProposalStatusIfNeeded() {
        guard candidateProposalAdmissionState.phase == .admitted,
              let reviewBatchID = candidateProposalAdmissionState.receipt?.reviewBatchID else {
            resetCandidateProposalStatus()
            return
        }
        guard let observedReviewBatchID = candidateProposalStatusReviewBatchID,
              observedReviewBatchID != reviewBatchID else {
            return
        }
        resetCandidateProposalStatus()
    }

    private func resetCandidateProposalStatus() {
        candidateProposalStatusUseCase = nil
        candidateProposalStatusReviewBatchID = nil
        candidateProposalStatusState = .idle
    }

    private func updateReviewBatchAcknowledgementEntry(
        for state: OwnerTruthInterviewNaturalInputViewState
    ) {
        let canOffer = canOfferReviewBatchAcknowledgement(for: state)
        let isInFlight = reviewBatchAcknowledgementState.phase == .discovering
            || reviewBatchAcknowledgementState.phase == .acknowledging
        let isAcknowledged = reviewBatchAcknowledgementState.phase == .acknowledged
        let isVisible = canOffer && !isAcknowledged
        reviewBatchAcknowledgementEntryButton.isHidden = !isVisible
        reviewBatchAcknowledgementEntryButton.isEnabled = isVisible && !isInFlight
        reviewBatchAcknowledgementEntryButton.alpha = isVisible ? (isInFlight ? 0.45 : 1) : 0
        var configuration = reviewBatchAcknowledgementEntryButton.configuration
        configuration?.title = reviewBatchAcknowledgementState.phase == .failed
            ? "重新确认整理"
            : "确认进入整理"
        reviewBatchAcknowledgementEntryButton.configuration = configuration
    }

    private func canOfferReviewBatchAcknowledgement(
        for state: OwnerTruthInterviewNaturalInputViewState
    ) -> Bool {
        presentation == .product
            && state.phase == .ready
            && state.continuation?.state == .reviewPending
            && state.latestReceipt?.lifecycle == .ended
            && reviewBatchAcknowledgementPolicyAvailable()
            && accountLeaseRuntime.validate(accountLease, at: .ui).allowed
    }

    private func updateCandidateProposalAdmissionEntry(
        for state: OwnerTruthInterviewNaturalInputViewState
    ) {
        let canOffer = canOfferCandidateProposalAdmission(for: state)
        let isInFlight = candidateProposalAdmissionState.phase == .admitting
        let isAdmitted = candidateProposalAdmissionState.phase == .admitted
        let isVisible = canOffer && !isAdmitted
        candidateProposalAdmissionEntryButton.isHidden = !isVisible
        candidateProposalAdmissionEntryButton.isEnabled = isVisible && !isInFlight
        candidateProposalAdmissionEntryButton.alpha = isVisible ? (isInFlight ? 0.45 : 1) : 0
        var configuration = candidateProposalAdmissionEntryButton.configuration
        configuration?.title = candidateProposalAdmissionState.phase == .failed
            ? "重新开始整理"
            : "开始整理"
        candidateProposalAdmissionEntryButton.configuration = configuration
    }

    private func canOfferCandidateProposalAdmission(
        for state: OwnerTruthInterviewNaturalInputViewState
    ) -> Bool {
        presentation == .product
            && state.phase == .ready
            && state.continuation?.state == .reviewPending
            && state.latestReceipt?.lifecycle == .ended
            && reviewBatchAcknowledgementState.phase == .acknowledged
            && reviewBatchAcknowledgementState.receipt != nil
            && candidateProposalAdmissionPolicyAvailable()
            && accountLeaseRuntime.validate(accountLease, at: .ui).allowed
    }

    private func canOfferCandidateProposalStatus(
        for state: OwnerTruthInterviewNaturalInputViewState
    ) -> Bool {
        presentation == .product
            && state.phase == .ready
            && state.continuation?.state == .reviewPending
            && state.latestReceipt?.lifecycle == .ended
            && candidateProposalAdmissionState.phase == .admitted
            && candidateProposalAdmissionState.receipt != nil
            && candidateProposalStatusPolicyAvailable()
            && accountLeaseRuntime.validate(accountLease, at: .ui).allowed
            && !isCandidateProposalStatusContentUnavailable
    }

    private var isCandidateProposalStatusContentUnavailable: Bool {
        candidateProposalStatusState.phase == .unavailable
            && candidateProposalStatusState.notice == .contentUnavailable
    }

    private func updateCandidateProposalStatusEntry(
        for state: OwnerTruthInterviewNaturalInputViewState
    ) {
        let canOffer = canOfferCandidateProposalStatus(for: state)
        let isLoading = candidateProposalStatusState.phase == .loading
        let isReviewReady = candidateProposalStatusState.status?.candidateReviewState == .reviewReady
            && candidateProposalStatusState.status?.isBound(to: accountLease) == true
        candidateProposalStatusEntryButton.isHidden = !canOffer
        candidateProposalStatusEntryButton.isEnabled = canOffer && !isLoading
        candidateProposalStatusEntryButton.alpha = canOffer ? (isLoading ? 0.45 : 1) : 0
        var configuration = candidateProposalStatusEntryButton.configuration
        if isReviewReady {
            configuration?.title = "查看待确认内容"
            candidateProposalStatusEntryButton.accessibilityLabel = "查看待确认内容"
        } else if candidateProposalStatusState.phase == .failed
                    || (candidateProposalStatusState.phase == .unavailable
                        && candidateProposalStatusState.notice == .contextChanged) {
            configuration?.title = "重新查看整理状态"
            candidateProposalStatusEntryButton.accessibilityLabel = "重新查看整理状态"
        } else {
            configuration?.title = "查看整理进度"
            candidateProposalStatusEntryButton.accessibilityLabel = "查看整理进度"
        }
        candidateProposalStatusEntryButton.configuration = configuration
    }

    @objc private func reviewBatchAcknowledgementEntryTapped() {
        guard canOfferReviewBatchAcknowledgement(for: renderedState),
              reviewBatchAcknowledgementState.phase != .discovering,
              reviewBatchAcknowledgementState.phase != .acknowledging,
              reviewBatchAcknowledgementState.phase != .acknowledged else {
            return
        }
        let alert = UIAlertController(
            title: "确认本次分享",
            message: "确认后，本次分享会保留为待整理边界。之后可再选择是否开始整理。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "暂不整理", style: .cancel))
        alert.addAction(UIAlertAction(title: "确认进入整理", style: .default) { [weak self] _ in
            self?.acknowledgeCurrentReviewBatch()
        })
        present(alert, animated: true)
    }

    @objc private func candidateProposalAdmissionEntryTapped() {
        guard canOfferCandidateProposalAdmission(for: renderedState),
              candidateProposalAdmissionState.phase != .admitting,
              candidateProposalAdmissionState.phase != .admitted else {
            return
        }
        let alert = UIAlertController(
            title: "开始整理本次分享",
            message: "系统会依据这次已确认的分享生成待你确认的记忆建议，不会直接保存为正式记忆。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "暂不整理", style: .cancel))
        alert.addAction(UIAlertAction(title: "开始整理", style: .default) { [weak self] _ in
            self?.startCandidateProposalAdmission()
        })
        present(alert, animated: true)
    }

    @objc private func candidateProposalStatusEntryTapped() {
        guard canOfferCandidateProposalStatus(for: renderedState),
              let reviewBatchID = candidateProposalAdmissionState.receipt?.reviewBatchID else {
            return
        }
        if candidateProposalStatusState.phase == .ready,
           candidateProposalStatusState.status?.candidateReviewState == .reviewReady,
           candidateProposalStatusState.status?.reviewBatchID == reviewBatchID,
           candidateProposalStatusState.status?.isBound(to: accountLease) == true {
            navigationController?.pushViewController(
                candidateProposalConfirmationInboxControllerProvider(accountLease, reviewBatchID),
                animated: true
            )
            return
        }
        refreshCandidateProposalStatus()
    }

    private func acknowledgeCurrentReviewBatch() {
        guard canOfferReviewBatchAcknowledgement(for: renderedState),
              let receipt = renderedState.latestReceipt else {
            return
        }

        let useCase: OwnerTruthInterviewReviewBatchAcknowledgementUseCase
        if let existingUseCase = reviewBatchAcknowledgementUseCase,
           reviewBatchAcknowledgementThreadID == receipt.threadID,
           reviewBatchAcknowledgementSessionID == receipt.sessionID {
            useCase = existingUseCase
        } else {
            let createdUseCase = OwnerTruthInterviewReviewBatchAcknowledgementUseCase(
                accountLease: accountLease,
                threadID: receipt.threadID,
                sessionID: receipt.sessionID,
                inboxClient: reviewBatchInboxClient,
                acknowledgementClient: reviewBatchAcknowledgementClient,
                accountLeaseRuntime: accountLeaseRuntime,
                releasePolicyAvailable: reviewBatchAcknowledgementPolicyAvailable
            )
            createdUseCase.onViewStateChange = { [weak self] acknowledgementState in
                if Thread.isMainThread {
                    self?.renderReviewBatchAcknowledgement(acknowledgementState)
                } else {
                    DispatchQueue.main.async { [weak self] in
                        self?.renderReviewBatchAcknowledgement(acknowledgementState)
                    }
                }
            }
            reviewBatchAcknowledgementUseCase = createdUseCase
            reviewBatchAcknowledgementThreadID = receipt.threadID
            reviewBatchAcknowledgementSessionID = receipt.sessionID
            useCase = createdUseCase
        }
        useCase.send(.acknowledge)
    }

    private func startCandidateProposalAdmission() {
        guard canOfferCandidateProposalAdmission(for: renderedState),
              let acknowledgementReceipt = reviewBatchAcknowledgementState.receipt else {
            return
        }

        let useCase: OwnerTruthInterviewCandidateProposalAdmissionUseCase
        if let existingUseCase = candidateProposalAdmissionUseCase,
           candidateProposalAdmissionReviewBatchID == acknowledgementReceipt.reviewBatchID {
            useCase = existingUseCase
        } else {
            let createdUseCase = OwnerTruthInterviewCandidateProposalAdmissionUseCase(
                accountLease: accountLease,
                acknowledgementReceipt: acknowledgementReceipt,
                client: candidateProposalAdmissionClient,
                accountLeaseRuntime: accountLeaseRuntime,
                releasePolicyAvailable: candidateProposalAdmissionPolicyAvailable
            )
            createdUseCase.onViewStateChange = { [weak self] admissionState in
                if Thread.isMainThread {
                    self?.renderCandidateProposalAdmission(admissionState)
                } else {
                    DispatchQueue.main.async { [weak self] in
                        self?.renderCandidateProposalAdmission(admissionState)
                    }
                }
            }
            candidateProposalAdmissionUseCase = createdUseCase
            candidateProposalAdmissionReviewBatchID = acknowledgementReceipt.reviewBatchID
            useCase = createdUseCase
        }
        useCase.send(.admit)
    }

    private func refreshCandidateProposalStatus() {
        guard canOfferCandidateProposalStatus(for: renderedState),
              let reviewBatchID = candidateProposalAdmissionState.receipt?.reviewBatchID else {
            return
        }

        let useCase: OwnerTruthInterviewCandidateProposalStatusUseCase
        if let existingUseCase = candidateProposalStatusUseCase,
           candidateProposalStatusReviewBatchID == reviewBatchID {
            useCase = existingUseCase
        } else {
            let createdUseCase = OwnerTruthInterviewCandidateProposalStatusUseCase(
                accountLease: accountLease,
                reviewBatchID: reviewBatchID,
                client: candidateProposalStatusClient,
                accountLeaseRuntime: accountLeaseRuntime,
                releasePolicyAvailable: candidateProposalStatusPolicyAvailable
            )
            createdUseCase.onViewStateChange = { [weak self] statusState in
                if Thread.isMainThread {
                    self?.renderCandidateProposalStatus(statusState)
                } else {
                    DispatchQueue.main.async { [weak self] in
                        self?.renderCandidateProposalStatus(statusState)
                    }
                }
            }
            candidateProposalStatusUseCase = createdUseCase
            candidateProposalStatusReviewBatchID = reviewBatchID
            useCase = createdUseCase
        }
        useCase.send(.refresh)
    }

    private func renderReviewBatchAcknowledgement(
        _ state: OwnerTruthInterviewReviewBatchAcknowledgementViewState
    ) {
        reviewBatchAcknowledgementState = state
        render(renderedState)
    }

    private func renderCandidateProposalAdmission(
        _ state: OwnerTruthInterviewCandidateProposalAdmissionViewState
    ) {
        candidateProposalAdmissionState = state
        if state.phase == .admitted {
            refreshCandidateProposalStatus()
        }
        render(renderedState)
    }

    private func renderCandidateProposalStatus(
        _ state: OwnerTruthInterviewCandidateProposalStatusViewState
    ) {
        candidateProposalStatusState = state
        render(renderedState)
    }

    private func configureBoundaryControls() {
        boundaryActionsStack.axis = .vertical
        boundaryActionsStack.alignment = .fill
        boundaryActionsStack.spacing = 8
        boundaryActionsStack.distribution = .fill

        configureBoundaryButton(
            skipOnceButton,
            title: presentation == .product ? "这次先跳过" : "本轮跳过",
            accessibilityIdentifier: "owner-truth-interview-boundary-skip-once",
            action: #selector(skipOnceTapped)
        )
        configureBoundaryButton(
            cooldownButton,
            title: "以后再聊",
            accessibilityIdentifier: "owner-truth-interview-boundary-cooldown",
            action: #selector(cooldownTapped)
        )
        configureBoundaryButton(
            doNotAskButton,
            title: "不再问",
            accessibilityIdentifier: "owner-truth-interview-boundary-do-not-ask",
            action: #selector(doNotAskTapped)
        )

        switch presentation {
        case .product:
            productBoundaryActionsRow.axis = .horizontal
            productBoundaryActionsRow.alignment = .fill
            productBoundaryActionsRow.spacing = 8
            productBoundaryActionsRow.distribution = .fillEqually
            [skipOnceButton, cooldownButton, doNotAskButton].forEach(
                productBoundaryActionsRow.addArrangedSubview
            )
            boundaryActionsStack.addArrangedSubview(productBoundaryActionsRow)
            configureBoundaryButton(
                restoreDoNotAskButton,
                title: "重新开启这个话题",
                accessibilityIdentifier: "owner-truth-interview-boundary-restore-do-not-ask",
                action: #selector(restoreDoNotAskTapped)
            )
            boundaryActionsStack.addArrangedSubview(restoreDoNotAskButton)
        case .qa:
            #if DEBUG || UI_QA_SIMULATOR
        [skipOnceButton, cooldownButton, doNotAskButton].forEach(
            boundaryActionsStack.addArrangedSubview
        )
        configureBoundaryButton(
            topicSwitchButton,
            title: "切换话题（暂停当前）",
            accessibilityIdentifier: "owner-truth-interview-topic-switch",
            action: #selector(topicSwitchTapped)
        )
        configureBoundaryButton(
            deepeningCompletedButton,
            title: "记录一次追问完成",
            accessibilityIdentifier: "owner-truth-interview-pacing-deepening-completed",
            action: #selector(deepeningCompletedTapped)
        )
        configureBoundaryButton(
            summaryCompletedButton,
            title: "记录本轮总结完成",
            accessibilityIdentifier: "owner-truth-interview-pacing-summary-completed",
            action: #selector(summaryCompletedTapped)
        )
        configureBoundaryButton(
            restoreDoNotAskButton,
            title: "重新聊这个话题",
            accessibilityIdentifier: "owner-truth-interview-boundary-restore-do-not-ask",
            action: #selector(restoreDoNotAskTapped)
        )
        configureBoundaryButton(
            restoreCooldownButton,
            title: "继续待续话题",
            accessibilityIdentifier: "owner-truth-interview-boundary-restore-cooldown",
            action: #selector(restoreCooldownTapped)
        )
        [
            topicSwitchButton,
            deepeningCompletedButton,
            summaryCompletedButton,
            restoreDoNotAskButton,
            restoreCooldownButton,
        ].forEach(boundaryActionsStack.addArrangedSubview)
            #else
            boundaryActionsStack.isHidden = true
            #endif
        }
    }

    private func configureBoundaryButton(
        _ button: UIButton,
        title: String,
        accessibilityIdentifier: String,
        action: Selector
    ) {
        button.setTitle(title, for: .normal)
        applyDynamicType(
            to: button,
            baseFont: DJDesignTokens.Font.body(presentation == .product ? 13 : 15),
            textStyle: .body
        )
        button.titleLabel?.numberOfLines = presentation == .product ? 2 : 1
        button.titleLabel?.lineBreakMode = .byWordWrapping
        button.titleLabel?.textAlignment = .center
        button.setTitleColor(DJDesignTokens.Color.textPrimary, for: .normal)
        button.backgroundColor = DJDesignTokens.Color.surface
        button.layer.cornerRadius = 10
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: presentation == .product ? 40 : 42).isActive = true
        button.addTarget(self, action: action, for: .touchUpInside)
        button.accessibilityIdentifier = accessibilityIdentifier
    }

    private func dynamicFont(_ baseFont: UIFont, textStyle: UIFont.TextStyle) -> UIFont {
        UIFontMetrics(forTextStyle: textStyle).scaledFont(for: baseFont)
    }

    private func applyDynamicType(
        to label: UILabel,
        baseFont: UIFont,
        textStyle: UIFont.TextStyle
    ) {
        label.font = dynamicFont(baseFont, textStyle: textStyle)
        label.adjustsFontForContentSizeCategory = true
    }

    private func applyDynamicType(
        to button: UIButton,
        baseFont: UIFont,
        textStyle: UIFont.TextStyle
    ) {
        button.titleLabel?.font = dynamicFont(baseFont, textStyle: textStyle)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
    }

    @objc private func skipOnceTapped() {
        submitBoundary(.skipOnce)
    }

    @objc private func cooldownTapped() {
        submitBoundary(.cooldown)
    }

    @objc private func doNotAskTapped() {
        submitBoundary(.doNotAsk)
    }

    @objc private func topicSwitchTapped() {
        guard presentation == .qa,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.lifecycle == .active,
              renderedState.continuation?.canContinue ?? true else {
            return
        }
        useCase.send(.pauseForTopicSwitch)
    }

    @objc private func deepeningCompletedTapped() {
        submitPacing(.deepeningCompleted)
    }

    @objc private func summaryCompletedTapped() {
        submitPacing(.summaryCompleted)
    }

    @objc private func restoreDoNotAskTapped() {
        guard presentation == .qa || presentation == .product,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.boundary == .doNotAsk else {
            return
        }
        let alert = UIAlertController(
            title: "恢复这个话题？",
            message: "恢复后，后续访谈可以再次围绕这个话题提问。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "暂不恢复", style: .cancel))
        alert.addAction(UIAlertAction(title: "确认恢复", style: .default) { [weak self] _ in
            self?.useCase.send(.restoreDoNotAsk)
        })
        present(alert, animated: true)
    }

    @objc private func restoreCooldownTapped() {
        guard presentation == .qa,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.boundary == .cooldown else {
            return
        }
        useCase.send(.restoreCooldown)
    }

    private func submitBoundary(_ boundary: OwnerTruthInterviewSessionBoundary) {
        guard presentation == .qa || presentation == .product,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.boundary == .open else {
            return
        }
        useCase.send(.setBoundary(boundary))
    }

    private func submitPacing(_ event: OwnerTruthInterviewPacingEvent) {
        guard presentation == .qa,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.lifecycle == .active,
              renderedState.latestReceipt?.boundary == .open else {
            return
        }
        useCase.send(.recordPacing(event))
    }

    func triggerBoundaryButtonForQA(_ boundary: OwnerTruthInterviewSessionBoundary) {
        guard presentation == .qa else { return }
        switch boundary {
        case .skipOnce:
            skipOnceButton.sendActions(for: .touchUpInside)
        case .cooldown:
            cooldownButton.sendActions(for: .touchUpInside)
        case .doNotAsk:
            doNotAskButton.sendActions(for: .touchUpInside)
        case .open:
            return
        }
    }

    func triggerTopicSwitchForQA() {
        guard presentation == .qa else { return }
        topicSwitchButton.sendActions(for: .touchUpInside)
    }

    func triggerPacingForQA(_ event: OwnerTruthInterviewPacingEvent) {
        guard presentation == .qa else { return }
        switch event {
        case .deepeningCompleted:
            deepeningCompletedButton.sendActions(for: .touchUpInside)
        case .summaryCompleted:
            summaryCompletedButton.sendActions(for: .touchUpInside)
        }
    }

    func triggerDoNotAskRestoreForQA() {
        guard presentation == .qa,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.boundary == .doNotAsk else {
            return
        }
        useCase.send(.restoreDoNotAsk)
    }

    func triggerCooldownRestoreForQA() {
        guard presentation == .qa,
              renderedState.phase == .ready,
              renderedState.latestReceipt?.boundary == .cooldown else {
            return
        }
        useCase.send(.restoreCooldown)
    }

    func acknowledgeReviewBatchForUIQA() {
        guard presentation == .product else { return }
        acknowledgeCurrentReviewBatch()
    }

    func startCandidateProposalAdmissionForUIQA() {
        guard presentation == .product else { return }
        startCandidateProposalAdmission()
    }

    func checkCandidateProposalStatusForUIQA() {
        guard presentation == .product,
              candidateProposalStatusEntryButton.isEnabled else {
            return
        }
        candidateProposalStatusEntryButton.sendActions(for: .touchUpInside)
    }

    private func statusText(for state: OwnerTruthInterviewNaturalInputViewState) -> String {
        switch state.phase {
        case .idle:
            return presentation == .qa ? "准备创建访谈会话" : "准备开始"
        case .starting:
            return presentation == .qa ? "正在创建受控会话" : "正在准备"
        case .ready:
            if presentation == .qa {
                if let boundary = state.latestReceipt?.boundary, boundary != .open {
                    return "边界已更新：\(boundaryText(boundary))"
                }
                return state.latestReceipt?.messageSequence == nil
                    ? "可以提交一条自然输入"
                    : "自然输入已受控记录"
            }
            if let continuation = state.continuation {
                return productStatusText(for: continuation)
            }
            return state.latestReceipt?.messageSequence == nil
                ? "可以开始写下"
                : "已记录，可以继续写下新的内容"
        case .submitting:
            return presentation == .qa ? "正在记录自然输入" : "正在保存"
        case .unavailable:
            return unavailableText(state.notice)
        case .failed:
            return "自然输入暂不可用"
        }
    }

    private func detailText(for state: OwnerTruthInterviewNaturalInputViewState) -> String {
        guard let receipt = state.latestReceipt else {
            switch state.notice {
            case .invalidInput:
                return "请输入不超过 20000 字的内容。"
            case .contractMismatch:
                return presentation == .qa ? "会话回执不匹配，未保留输入内容。" : "保存失败，请稍后重试。"
            case .requestFailed:
                return presentation == .qa ? "请求失败，未保留输入内容。" : "保存失败，请稍后重试。"
            default:
                return ""
            }
        }
        guard presentation == .qa else {
            if let continuation = state.continuation {
                return productDetailText(for: continuation)
            }
            return receipt.messageSequence == nil
                ? "准备好后，写下你想讲的内容。"
                : "已保存，可以继续写下新的内容。"
        }
        var lines = [
            "会话：\(lifecycleText(receipt.lifecycle)) · \(boundaryText(receipt.boundary))",
            "线程版本：\(receipt.threadVersion) · 会话版本：\(receipt.sessionVersion)",
            "回执状态：\(receipt.outcome.rawValue)",
        ]
        if let messageSequence = receipt.messageSequence {
            lines.append("已记录输入：第 \(messageSequence) 条（文本不回显）")
        } else {
            lines.append("会话已创建，尚未提交输入。")
        }
        return lines.joined(separator: "\n")
    }

    private func productStatusText(
        for continuation: OwnerTruthInterviewNaturalInputContinuation
    ) -> String {
        switch continuation.state {
        case .readyForNarrative:
            return "可以开始写下"
        case .narrativeRecorded:
            return "这段分享已经留好"
        case .reviewPending:
            return reviewBatchAcknowledgementStatusText()
        case .paused:
            return "这次先到这里"
        case .ended:
            return "这段分享已留好"
        }
    }

    private func productDetailText(
        for continuation: OwnerTruthInterviewNaturalInputContinuation
    ) -> String {
        switch continuation.state {
        case .readyForNarrative:
            return "准备好后，写下你想讲的内容。"
        case .narrativeRecorded:
            return "这段分享已经留好。想起来时，可以继续补充。"
        case .reviewPending:
            return reviewBatchAcknowledgementDetailText()
        case .paused:
            return continuation.canContinueLater
                ? "想继续时，可以再回来。"
                : "已按你的选择，暂不再追问。"
        case .ended:
            return continuation.canContinueLater
                ? "以后还可以开启新的故事。"
                : "这段分享已留好。"
        }
    }

    private func reviewBatchAcknowledgementStatusText() -> String {
        switch candidateProposalAdmissionState.phase {
        case .waitingForPolicy, .admitting:
            return "正在开始整理"
        case .admitted:
            return candidateProposalStatusText()
        case .outcomeUnknown:
            return "正在核实是否开始整理"
        case .failed, .unavailable:
            return "暂时无法开始整理"
        case .idle:
            break
        }
        switch reviewBatchAcknowledgementState.phase {
        case .discovering, .acknowledging:
            return "正在确认本次分享"
        case .acknowledged:
            return "这段分享已确认"
        case .failed, .unavailable:
            return "暂时无法确认整理"
        case .idle:
            return "这段分享等待整理"
        }
    }

    private func reviewBatchAcknowledgementDetailText() -> String {
        switch candidateProposalAdmissionState.phase {
        case .waitingForPolicy, .admitting:
            return "正在建立本次分享的整理边界。"
        case .admitted:
            return candidateProposalStatusDetailText()
        case .outcomeUnknown:
            return "开始整理的结果尚未确认；系统只会核实原请求，不会重复提交。"
        case .failed, .unavailable:
            return candidateProposalAdmissionFailureDetailText()
        case .idle:
            break
        }
        switch reviewBatchAcknowledgementState.phase {
        case .discovering:
            return "正在确认本次分享的整理边界。"
        case .acknowledging:
            return "正在确认本次分享。"
        case .acknowledged:
            return "你可以开始整理本次内容；整理完成后，仍由你确认是否保存为记忆。"
        case .failed, .unavailable:
            return reviewBatchAcknowledgementFailureDetailText()
        case .idle:
            return reviewBatchAcknowledgementPolicyAvailable()
                ? "确认本次分享后，你可以选择是否开始整理。"
                : "这段分享已经留好。"
        }
    }

    private func candidateProposalAdmissionFailureDetailText() -> String {
        switch candidateProposalAdmissionState.notice {
        case .contractMismatch:
            return "本次分享的状态已更新，请重新进入查看。"
        case .accountUnavailable, .staleAccountLease:
            return "账号已变化，请重新进入。"
        case .releasePolicyDisabled, .policyRefreshTimedOut:
            return "当前暂不能开始整理，请稍后再试。"
        case .storageFailed:
            return "本次整理请求未能安全保存，尚未发送。"
        case .requestNotSent:
            return "本次整理请求尚未发送，可稍后重新进入。"
        case .outcomeUnknown:
            return "开始整理的结果尚未确认；系统只会核实原请求。"
        case .serverRejected:
            return "服务端已拒绝本次整理请求，请重新进入查看。"
        case .invalidVault, .requestFailed, nil:
            return "暂时无法开始整理，请稍后重试。"
        }
    }

    private func candidateProposalStatusText() -> String {
        switch candidateProposalStatusState.phase {
        case .idle, .loading:
            return "正在查看整理进度"
        case .unavailable:
            switch candidateProposalStatusState.notice {
            case .contentUnavailable:
                return "本次整理内容已失效"
            case .contextChanged:
                return "本次整理状态已更新"
            case .releasePolicyDisabled, .invalidVault, .accountUnavailable, .staleAccountLease,
                 .requestFailed, nil:
                return "暂时无法查看整理进度"
            }
        case .failed:
            return "暂时无法查看整理进度"
        case .ready:
            switch candidateProposalStatusState.status?.candidateReviewState {
            case .notReady:
                return "这段分享正在整理"
            case .reviewReady:
                return "整理完成，等待你确认"
            case .noCandidates:
                return "本次暂未形成记忆建议"
            case .extractionFailed:
                return "整理暂未完成"
            case .extractionQuarantined:
                return "本次整理需要进一步核验"
            case nil:
                return "正在查看整理进度"
            }
        }
    }

    private func candidateProposalStatusDetailText() -> String {
        switch candidateProposalStatusState.phase {
        case .idle:
            return "后续整理结果仍会等待你确认是否保存为记忆。"
        case .loading:
            return "正在确认本次分享的整理进度。"
        case .unavailable:
            switch candidateProposalStatusState.notice {
            case .contentUnavailable:
                return "当前没有写入任何正式记忆。请返回后重新进入本次分享。"
            case .contextChanged:
                return "本次分享的状态已更新，请重新查看整理进度。"
            case .releasePolicyDisabled, .invalidVault, .accountUnavailable, .staleAccountLease,
                 .requestFailed, nil:
                return "当前没有写入任何正式记忆，可稍后再次查看。"
            }
        case .failed:
            return "当前没有写入任何正式记忆，可稍后再次查看。"
        case .ready:
            switch candidateProposalStatusState.status?.candidateReviewState {
            case .notReady:
                return "整理完成后，仍会等待你确认是否保存为记忆。"
            case .reviewReady:
                return "候选记忆仍需由你逐项确认，未确认不会写入正式记忆。"
            case .noCandidates:
                return "本次分享仍已保留；你可以继续补充新的内容。"
            case .extractionFailed:
                return "当前没有写入任何正式记忆，可稍后再次查看。"
            case .extractionQuarantined:
                return "当前没有写入任何正式记忆，待进一步核验后再决定。"
            case nil:
                return "后续整理结果仍会等待你确认是否保存为记忆。"
            }
        }
    }

    private func reviewBatchAcknowledgementFailureDetailText() -> String {
        switch reviewBatchAcknowledgementState.notice {
        case .matchingBatchUnavailable:
            return "暂时未找到本次待整理内容，请稍后再试。"
        case .contractMismatch:
            return "本次分享的状态已更新，请重新进入查看。"
        case .accountUnavailable, .staleAccountLease:
            return "账号已变化，请重新进入。"
        case .releasePolicyDisabled:
            return "当前暂不能开始整理，请稍后再试。"
        case .storageFailed:
            return "本次确认未能安全保存，尚未发送。"
        case .requestNotSent:
            return "本次确认尚未发送，可稍后重试。"
        case .outcomeUnknown:
            return "本次确认结果尚未确定；系统只会核实原请求。"
        case .serverRejected:
            return "服务端已拒绝本次确认，请重新进入查看。"
        case .invalidVault, .requestFailed, nil:
            return "暂时无法确认整理，请稍后重试。"
        }
    }

    private func lifecycleText(_ lifecycle: OwnerTruthInterviewSessionLifecycle) -> String {
        switch lifecycle {
        case .active: return "进行中"
        case .paused: return "已暂停"
        case .ended: return "已结束"
        }
    }

    private func boundaryText(_ boundary: OwnerTruthInterviewSessionBoundary) -> String {
        switch boundary {
        case .open: return "可继续"
        case .skipOnce: return "本轮跳过"
        case .cooldown: return "冷却中"
        case .doNotAsk: return "不再追问"
        }
    }

    private func unavailableText(_ notice: OwnerTruthInterviewNaturalInputNotice?) -> String {
        switch notice {
        case .qaOnlyDisabled:
            return presentation == .qa ? "QA 开关未启用" : "当前暂不可用，请稍后再试。"
        case .invalidVault:
            return "当前档案空间不可用"
        case .accountUnavailable, .staleAccountLease:
            return "账号已变化，请重新进入"
        case .storageFailed:
            return "结束请求未能安全保存，尚未发送"
        case .requestNotSent:
            return "结束请求尚未发送"
        case .outcomeUnknown:
            return "结束结果尚未确认，将只读核实"
        case .serverRejected:
            return "服务端已拒绝本次结束请求"
        case .authenticationRejectedBeforeApplication:
            return "登录凭据已过期，本次请求尚未处理"
        case .invalidInput, .contractMismatch, .requestFailed, nil:
            return "自然输入暂不可用"
        }
    }
}

#if UI_QA_SIMULATOR && targetEnvironment(simulator)

private struct OwnerTruthInterviewCandidateConfirmationFailClosedUIQAState {
    let phase: String
    let candidateCount: Int
    let batchSubmitHidden: Bool
    let batchSubmitEnabled: Bool
    let listInteractionEnabled: Bool
    let refreshEnabled: Bool
    let statusText: String
    let emptyStateText: String?
}

private extension OwnerTruthInterviewCandidateConfirmationViewController {
    func failClosedUIQAState() -> OwnerTruthInterviewCandidateConfirmationFailClosedUIQAState {
        let phase: String
        switch renderedState.phase {
        case .idle: phase = "idle"
        case .loading: phase = "loading"
        case .ready: phase = "ready"
        case .empty: phase = "empty"
        case .unavailable: phase = "unavailable"
        case .failed: phase = "failed"
        }
        let candidateCount = (renderedState.confirmation?.batchCandidates.count ?? 0)
            + (renderedState.confirmation?.singleCandidates.count ?? 0)
        return OwnerTruthInterviewCandidateConfirmationFailClosedUIQAState(
            phase: phase,
            candidateCount: candidateCount,
            batchSubmitHidden: confirmSelectionButton.isHidden,
            batchSubmitEnabled: confirmSelectionButton.isEnabled,
            listInteractionEnabled: tableView.isUserInteractionEnabled,
            refreshEnabled: refreshButton.isEnabled,
            statusText: statusLabel.text ?? "",
            emptyStateText: emptyStateLabel.text
        )
    }
}

private enum OwnerTruthInterviewCandidateConfirmationFailClosedUIQAMode: String {
    case responseMismatch
    case sourceInactive

    var reloadStatusText: String {
        switch self {
        case .responseMismatch:
            return "确认结果尚未核对完成，请重新载入。"
        case .sourceInactive:
            return "本次待确认内容已失效，正在重新读取。"
        }
    }
}

/// A simulator-only interaction check for the action failure boundary. The
/// fixture returns a typed-but-mismatched batch receipt, so the product detail
/// must clear old Candidate content before its fresh read completes.
enum OwnerTruthInterviewCandidateConfirmationFailClosedUIQASmoke {
    static func start(
        accountLease: AccountLease,
        navigationController: UINavigationController,
        completion: @escaping ([String: Any]) -> Void
    ) {
        OwnerTruthInterviewCandidateConfirmationActionFailClosedUIQASmoke.start(
            mode: .responseMismatch,
            accountLease: accountLease,
            navigationController: navigationController,
            completion: completion
        )
    }
}

enum OwnerTruthInterviewCandidateConfirmationSourceInactiveUIQASmoke {
    static func start(
        accountLease: AccountLease,
        navigationController: UINavigationController,
        completion: @escaping ([String: Any]) -> Void
    ) {
        OwnerTruthInterviewCandidateConfirmationActionFailClosedUIQASmoke.start(
            mode: .sourceInactive,
            accountLease: accountLease,
            navigationController: navigationController,
            completion: completion
        )
    }
}

private enum OwnerTruthInterviewCandidateConfirmationActionFailClosedUIQASmoke {
    private static var activeScenario: OwnerTruthInterviewCandidateConfirmationActionFailClosedUIQAScenario?

    static func start(
        mode: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAMode,
        accountLease: AccountLease,
        navigationController: UINavigationController,
        completion: @escaping ([String: Any]) -> Void
    ) {
        let scenario = OwnerTruthInterviewCandidateConfirmationActionFailClosedUIQAScenario(
            mode: mode,
            accountLease: accountLease
        )
        activeScenario = scenario
        scenario.start(in: navigationController) { result in
            completion(result)
            activeScenario = nil
        }
    }
}

private final class OwnerTruthInterviewCandidateConfirmationActionFailClosedUIQAScenario {
    private let mode: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAMode
    private let accountLease: AccountLease
    private let fixture: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAFixture
    private weak var confirmationController: OwnerTruthInterviewCandidateConfirmationViewController?
    private var initialState: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAState?
    private var reloadState: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAState?
    private var didFinish = false

    init(
        mode: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAMode,
        accountLease: AccountLease
    ) {
        self.mode = mode
        self.accountLease = accountLease
        fixture = OwnerTruthInterviewCandidateConfirmationFailClosedUIQAFixture(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            mode: mode
        )
    }

    func start(
        in navigationController: UINavigationController,
        completion: @escaping ([String: Any]) -> Void
    ) {
        let controller = OwnerTruthInterviewCandidateConfirmationViewController(
            accountLease: accountLease,
            reviewBatchID: fixture.reviewBatchID,
            confirmationClient: fixture,
            batchActionClient: fixture,
            singleActionClient: fixture,
            releasePolicyAvailable: { true }
        )
        confirmationController = controller
        navigationController.setViewControllers([controller], animated: false)
        controller.loadViewIfNeeded()

        fixture.onReloadReadStarted = { [weak self] in
            self?.captureReloadState()
        }
        fixture.onReloadReadFinished = { [weak self] in
            DispatchQueue.main.async {
                self?.finish(completion: completion, failureReason: nil)
            }
        }

        DispatchQueue.main.async { [weak self] in
            self?.submitFixtureBatch(completion: completion)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            self?.finish(completion: completion, failureReason: "timeout")
        }
    }

    private func submitFixtureBatch(completion: @escaping ([String: Any]) -> Void) {
        guard let confirmationController else {
            finish(completion: completion, failureReason: "confirmationDetailUnavailable")
            return
        }
        let state = confirmationController.failClosedUIQAState()
        initialState = state
        guard state.phase == "ready", state.candidateCount == 1 else {
            finish(completion: completion, failureReason: "initialConfirmationUnavailable")
            return
        }
        confirmationController.submitBatchConfirmation(candidateIDs: [fixture.initialCandidateID])
    }

    private func captureReloadState() {
        reloadState = confirmationController?.failClosedUIQAState()
    }

    private func finish(
        completion: @escaping ([String: Any]) -> Void,
        failureReason: String?
    ) {
        guard !didFinish else { return }
        didFinish = true

        let finalState = confirmationController?.failClosedUIQAState()
        let initialState = initialState
        let reloadState = reloadState
        let finalListInteractionEnabled = finalState?.listInteractionEnabled ?? false
        let finalRefreshEnabled = finalState?.refreshEnabled ?? false
        let finalStatusText = finalState?.statusText ?? ""
        let finalEmptyStateText = finalState?.emptyStateText ?? ""
        let finalStateMatches: Bool
        switch mode {
        case .responseMismatch:
            finalStateMatches = finalState?.phase == "empty"
                && finalState?.candidateCount == 0
        case .sourceInactive:
            finalStateMatches = finalState?.phase == "unavailable"
                && finalState?.candidateCount == 0
                && finalState?.listInteractionEnabled == false
                && finalState?.refreshEnabled == false
                && finalState?.statusText == "本次待确认内容已失效，无法继续确认。"
                && finalState?.emptyStateText == "本次待确认内容已失效，旧线索已清除。"
        }
        let completed = failureReason == nil
            && initialState?.phase == "ready"
            && initialState?.candidateCount == 1
            && fixture.actionRequestCount == 1
            && fixture.confirmationReadCount == 2
            && reloadState?.phase == "loading"
            && reloadState?.candidateCount == 0
            && reloadState?.batchSubmitHidden == true
            && reloadState?.listInteractionEnabled == false
            && reloadState?.refreshEnabled == false
            && reloadState?.statusText == mode.reloadStatusText
            && finalStateMatches

        completion([
            "completed": completed,
            "inMemoryFixture": true,
            "candidateRouteNetworkRequests": 0,
            "persistentCandidateWrites": 0,
            "failureDisposition": mode.rawValue,
            "initialCandidateVisible": initialState?.candidateCount == 1,
            "actionRequestCount": fixture.actionRequestCount,
            "confirmationReadCount": fixture.confirmationReadCount,
            "reloadStarted": reloadState != nil,
            "oldCandidateClearedDuringReload": reloadState?.candidateCount == 0,
            "batchSubmitHiddenDuringReload": reloadState?.batchSubmitHidden == true,
            "batchSubmitDisabledDuringReload": reloadState?.batchSubmitEnabled == false,
            "listInteractionDisabledDuringReload": reloadState?.listInteractionEnabled == false,
            "refreshDisabledDuringReload": reloadState?.refreshEnabled == false,
            "staleActionStatusVisibleDuringReload": reloadState?.statusText == mode.reloadStatusText,
            "finalPhase": finalState?.phase ?? "unavailable",
            "finalCandidateCount": finalState?.candidateCount ?? -1,
            "finalListInteractionEnabled": finalListInteractionEnabled,
            "finalRefreshEnabled": finalRefreshEnabled,
            "finalStatusText": finalStatusText,
            "finalEmptyStateText": finalEmptyStateText,
            "terminalSourceInactiveState": mode == .sourceInactive && finalStateMatches,
            "launchArguments": [
                mode == .responseMismatch
                    ? QALaunchScenario.ownerTruthInterviewCandidateConfirmationFailClosedSmoke.rawValue
                    : QALaunchScenario.ownerTruthInterviewCandidateConfirmationSourceInactiveSmoke.rawValue,
            ],
            "failureReason": failureReason as Any,
        ])
    }
}

private final class OwnerTruthInterviewCandidateConfirmationFailClosedUIQAFixture:
    OwnerTruthInterviewCandidateConfirmationClient,
    OwnerTruthInterviewCandidateConfirmationActionClient,
    OwnerTruthInterviewCandidateConfirmationSingleActionClient {
    private let mode: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAMode
    private let vaultID: OwnerTruthVaultID?
    let reviewBatchID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-0000000000c1")!
    )
    let initialCandidateID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-0000000000c2")!
    )
    private let mismatchedCandidateID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-0000000000c3")!
    )
    private(set) var confirmationReadCount = 0
    private(set) var actionRequestCount = 0
    var onReloadReadStarted: (() -> Void)?
    var onReloadReadFinished: (() -> Void)?

    init(
        vaultID: OwnerTruthVaultID?,
        mode: OwnerTruthInterviewCandidateConfirmationFailClosedUIQAMode
    ) {
        self.vaultID = vaultID
        self.mode = mode
    }

    func fetchOwnerTruthInterviewCandidateConfirmation(
        vaultID: OwnerTruthVaultID,
        reviewBatchID: OwnerTruthRecordID,
        completion: @escaping (Result<OwnerTruthInterviewCandidateConfirmation, Error>) -> Void
    ) {
        guard vaultID == self.vaultID, reviewBatchID == self.reviewBatchID else {
            completion(.failure(OwnerTruthInterviewCandidateConfirmationFailClosedUIQAError.invalidRequest))
            return
        }
        confirmationReadCount += 1
        do {
            switch confirmationReadCount {
            case 1:
                completion(.success(try makeInitialConfirmation(vaultID: vaultID)))
            case 2:
                onReloadReadStarted?()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                    guard let self else { return }
                    switch self.mode {
                    case .responseMismatch:
                        do {
                            completion(.success(try self.makeEmptyConfirmation(vaultID: vaultID)))
                        } catch {
                            completion(.failure(error))
                        }
                    case .sourceInactive:
                        completion(.failure(self.makeSourceInactiveError()))
                    }
                    self.onReloadReadFinished?()
                }
            default:
                completion(.failure(OwnerTruthInterviewCandidateConfirmationFailClosedUIQAError.unexpectedRead))
            }
        } catch {
            completion(.failure(error))
        }
    }

    func confirmOwnerTruthInterviewCandidateBatch(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewCandidateConfirmationBatchCommand,
        completion: @escaping (Result<OwnerTruthInterviewCandidateConfirmationBatchResult, Error>) -> Void
    ) {
        guard vaultID == self.vaultID,
              command.reviewBatchID == reviewBatchID else {
            completion(.failure(OwnerTruthInterviewCandidateConfirmationFailClosedUIQAError.invalidRequest))
            return
        }
        actionRequestCount += 1
        switch mode {
        case .responseMismatch:
            do {
                let mismatchedCommand = try OwnerTruthInterviewCandidateConfirmationBatchCommand(
                    commandID: "uiqa-mismatched-candidate-confirmation",
                    reviewBatchID: reviewBatchID,
                    selections: [
                        try OwnerTruthInterviewCandidateBatchSelection(
                            candidateID: mismatchedCandidateID,
                            expectedCandidateVersion: 1
                        ),
                    ]
                )
                completion(.success(try OwnerTruthInterviewCandidateConfirmationBatchResult(
                    backendJSONObject: [
                        "schemaVersion": OwnerTruthInterviewCandidateConfirmationBatchResult.schemaVersion,
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "batchDecisionId": "00000000-0000-0000-0000-0000000000c4",
                        "reviewBatchId": reviewBatchID.rawValue.uuidString,
                        "acceptedCandidateCount": 1,
                        "acceptedCandidateIds": [mismatchedCandidateID.rawValue.uuidString],
                        "memoryActivation": [
                            "status": OwnerTruthMemoryActivationOutcome.notApplicable.rawValue,
                            "memoryVersionCreated": false,
                        ],
                    ],
                    expectedCommand: mismatchedCommand
                )))
            } catch {
                completion(.failure(error))
            }
        case .sourceInactive:
            completion(.failure(makeSourceInactiveError()))
        }
    }

    func confirmOwnerTruthInterviewCandidateSingle(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewCandidateConfirmationSingleCommand,
        completion: @escaping (Result<OwnerTruthInterviewCandidateConfirmationSingleResult, Error>) -> Void
    ) {
        completion(.failure(OwnerTruthInterviewCandidateConfirmationFailClosedUIQAError.unexpectedSingleAction))
    }

    private func makeInitialConfirmation(
        vaultID: OwnerTruthVaultID
    ) throws -> OwnerTruthInterviewCandidateConfirmation {
        try makeConfirmation(
            vaultID: vaultID,
            batchCandidates: [[
                "candidateId": initialCandidateID.rawValue.uuidString,
                "sourceId": "00000000-0000-0000-0000-0000000000c5",
                "memoryKind": OwnerTruthMemoryKind.experience.rawValue,
                "perspectiveType": OwnerTruthPerspectiveType.firstPerson.rawValue,
                "epistemicStatus": OwnerTruthEpistemicStatus.recalled.rawValue,
                "sensitivity": OwnerTruthSensitivityLevel.standard.rawValue,
                "contentSchemaVersion": "owner-truth-candidate-content-v1",
                "content": ["summary": "UIQA 确认详情候选"],
                "contentHash": "uiqa-candidate-confirmation-hash",
                "sourceRefs": [["sourceId": "00000000-0000-0000-0000-0000000000c5", "sourceVersion": 1]],
                "reviewMode": "batch",
                "candidateVersion": 1,
                "extractionId": "00000000-0000-0000-0000-0000000000c6",
                "reviewPath": OwnerTruthInterviewCandidateReviewPath.batch.rawValue,
            ]],
            singleCandidates: []
        )
    }

    private func makeEmptyConfirmation(
        vaultID: OwnerTruthVaultID
    ) throws -> OwnerTruthInterviewCandidateConfirmation {
        try makeConfirmation(
            vaultID: vaultID,
            readiness: .noCandidates,
            batchCandidates: [],
            singleCandidates: []
        )
    }

    private func makeSourceInactiveError() -> DreamJourneyBackendClient.ClientError {
        .backendError(
            statusCode: 409,
            context: .init(
                code: "ownerTruthCandidateSourceInactive",
                detail: "uiqa fixture source inactive"
            )
        )
    }

    private func makeConfirmation(
        vaultID: OwnerTruthVaultID,
        readiness: OwnerTruthInterviewCandidateReviewReadiness = .reviewReady,
        batchCandidates: [[String: Any]],
        singleCandidates: [[String: Any]]
    ) throws -> OwnerTruthInterviewCandidateConfirmation {
        try OwnerTruthInterviewCandidateConfirmation(
            backendJSONObject: [
                "schemaVersion": OwnerTruthInterviewCandidateConfirmation.schemaVersion,
                "vaultId": vaultID.rawValue,
                "confirmation": [
                    "schemaVersion": OwnerTruthInterviewCandidateConfirmation.compositionSchemaVersion,
                    "reviewBatchId": reviewBatchID.rawValue.uuidString,
                    "admissionId": "00000000-0000-0000-0000-0000000000c7",
                    "sourceId": "00000000-0000-0000-0000-0000000000c5",
                    "sourceVersion": 1,
                    "authorityEpoch": 0,
                    "readiness": readiness.rawValue,
                    "latestExtractionStatus": "succeeded",
                    "selectedExtractionId": "00000000-0000-0000-0000-0000000000c6",
                    "batchCandidateCount": batchCandidates.count,
                    "singleCandidateCount": singleCandidates.count,
                ],
                "batchCandidates": batchCandidates,
                "singleCandidates": singleCandidates,
            ],
            expectedVaultID: vaultID,
            expectedReviewBatchID: reviewBatchID
        )
    }
}

private enum OwnerTruthInterviewCandidateConfirmationFailClosedUIQAError: Error {
    case invalidRequest
    case unexpectedRead
    case unexpectedSingleAction
}

struct OwnerTruthInterviewNaturalInputUIQASmokeResult: Codable {
    static let fileName = "owner-truth-interview-natural-input-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let sessionCreated: Bool
    let sessionResumed: Bool
    let startRequestCount: Int
    let inputRecorded: Bool
    let messageSequence: Int?
    let transcriptCleared: Bool
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthInterviewNaturalInputUIQASmoke {
    static let fixtureText = "这是 UIQA 专用的访谈自然输入。"

    /// Creates an in-memory preview surface for an Echo UIQA route check. It
    /// intentionally does not attach the auto-submit scenario, so opening the
    /// sheet proves layout and presentation without making a backend request.
    static func makePreviewViewController(
        accountLease: AccountLease,
        presentation: OwnerTruthInterviewNaturalInputPresentation = .qa,
        client: OwnerTruthInterviewNaturalInputClient? = nil,
        postNarrativeContinuationState: OwnerTruthInterviewNaturalInputContinuationState = .narrativeRecorded,
        reviewBatchInboxClient: OwnerTruthInterviewPendingReviewBatchInboxClient? = nil,
        reviewBatchAcknowledgementClient: OwnerTruthInterviewReviewBatchAcknowledgementClient? = nil,
        reviewBatchAcknowledgementPolicyAvailable: @escaping () -> Bool = { false },
        candidateProposalAdmissionClient: OwnerTruthInterviewCandidateProposalAdmissionClient? = nil,
        candidateProposalAdmissionPolicyAvailable: @escaping () -> Bool = { false },
        candidateProposalStatusClient: OwnerTruthInterviewCandidateProposalStatusClient? = nil,
        candidateProposalStatusPolicyAvailable: @escaping () -> Bool = { false },
        candidateProposalConfirmationInboxControllerProvider: @escaping (AccountLease, OwnerTruthRecordID) -> UIViewController = {
            accountLease,
            reviewBatchID in
            OwnerTruthInterviewCandidateConfirmationInboxViewController(
                accountLease: accountLease,
                focusedReviewBatchID: reviewBatchID
            )
        }
    ) -> OwnerTruthInterviewNaturalInputViewController {
        let client = client ?? InterviewNaturalInputUIQAClient(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            postNarrativeContinuationState: postNarrativeContinuationState
        )
        let previewGateEnabled: () -> Bool
        switch presentation {
        case .qa:
            previewGateEnabled = { OwnerTruthCandidateReviewQAGate.isEnabled }
        case .product:
            // This preview is reachable only from the UIQA simulator harness.
            // Production still receives its gate from Echo's fresh policy decision.
            previewGateEnabled = { true }
        }
        let resolvedReviewBatchInboxClient = reviewBatchInboxClient
            ?? (client as? OwnerTruthInterviewPendingReviewBatchInboxClient)
            ?? DreamJourneyBackendClient.shared
        let resolvedReviewBatchAcknowledgementClient = reviewBatchAcknowledgementClient
            ?? (client as? OwnerTruthInterviewReviewBatchAcknowledgementClient)
            ?? DreamJourneyBackendClient.shared
        let resolvedCandidateProposalAdmissionClient = candidateProposalAdmissionClient
            ?? (client as? OwnerTruthInterviewCandidateProposalAdmissionClient)
            ?? DreamJourneyBackendClient.shared
        let resolvedCandidateProposalStatusClient = candidateProposalStatusClient
            ?? (client as? OwnerTruthInterviewCandidateProposalStatusClient)
            ?? DreamJourneyBackendClient.shared
        return OwnerTruthInterviewNaturalInputViewController(
            accountLease: accountLease,
            client: client,
            presentation: presentation,
            reviewBatchInboxClient: resolvedReviewBatchInboxClient,
            reviewBatchAcknowledgementClient: resolvedReviewBatchAcknowledgementClient,
            reviewBatchAcknowledgementPolicyAvailable: reviewBatchAcknowledgementPolicyAvailable,
            candidateProposalAdmissionClient: resolvedCandidateProposalAdmissionClient,
            candidateProposalAdmissionPolicyAvailable: candidateProposalAdmissionPolicyAvailable,
            candidateProposalStatusClient: resolvedCandidateProposalStatusClient,
            candidateProposalStatusPolicyAvailable: candidateProposalStatusPolicyAvailable,
            candidateProposalConfirmationInboxControllerProvider: candidateProposalConfirmationInboxControllerProvider,
            qaGateEnabled: previewGateEnabled
        )
    }

    static func makeViewController(
        accountLease: AccountLease
    ) -> OwnerTruthInterviewNaturalInputViewController {
        let client = InterviewNaturalInputUIQAClient(vaultID: OwnerTruthVaultID(accountLease.vaultId))
        let controller = makePreviewViewController(accountLease: accountLease, client: client)
        let scenario = InterviewNaturalInputUIQAScenario(accountLease: accountLease, client: client)
        controller.onViewStateRendered = { state in
            scenario.consume(state, controller: controller)
        }
        return controller
    }

    static func writeFailure(_ reason: String) {
        let result = OwnerTruthInterviewNaturalInputUIQASmokeResult(
            completed: false,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            sessionCreated: false,
            sessionResumed: false,
            startRequestCount: 0,
            inputRecorded: false,
            messageSequence: nil,
            transcriptCleared: false,
            launchArguments: [
                QALaunchScenario.ownerTruthInterviewNaturalInputSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: reason
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewNaturalInputSmoke failed result=\(resultURL.path) reason=\(reason)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewNaturalInputSmoke failed reason=\(reason) write=\(error.localizedDescription)")
        }
    }
}

/// Keeps the review-ready simulator fixture inside the Archive module where the
/// private in-memory client lives. Echo receives only opaque batch observations.
struct OwnerTruthInterviewCandidateProposalReviewReadyUIQAObservation {
    let confirmationInboxPresented: Bool
    let focusedReviewBatchMatches: Bool
    let focusedInboxVisibleItemCount: Int
    let otherReviewBatchHidden: Bool
    let confirmationDetailPresented: Bool
}

final class OwnerTruthInterviewCandidateProposalReviewReadyUIQAScenario {
    private let accountLease: AccountLease
    private let naturalInputClient: InterviewNaturalInputUIQAClient
    private let confirmationInboxClient: InterviewNaturalInputUIQAClient.CandidateConfirmationInboxFixture
    private var requestedReviewBatchID: OwnerTruthRecordID?
    private weak var confirmationInboxController: OwnerTruthInterviewCandidateConfirmationInboxViewController?

    init(accountLease: AccountLease) {
        self.accountLease = accountLease
        naturalInputClient = InterviewNaturalInputUIQAClient(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            postNarrativeContinuationState: .reviewPending,
            candidateProposalReviewState: .reviewReady
        )
        confirmationInboxClient = InterviewNaturalInputUIQAClient.CandidateConfirmationInboxFixture(
            vaultID: OwnerTruthVaultID(accountLease.vaultId),
            focusedReviewBatchID: naturalInputClient.reviewBatchIDForUIQA
        )
    }

    var candidateProposalStatusRequestCount: Int {
        naturalInputClient.candidateProposalStatusRequestCount
    }

    var confirmationInboxReadCount: Int {
        confirmationInboxClient.requestCount
    }

    func makePreviewViewController() -> OwnerTruthInterviewNaturalInputViewController {
        OwnerTruthInterviewNaturalInputUIQASmoke.makePreviewViewController(
            accountLease: accountLease,
            presentation: .product,
            client: naturalInputClient,
            postNarrativeContinuationState: .reviewPending,
            reviewBatchAcknowledgementPolicyAvailable: { true },
            candidateProposalAdmissionPolicyAvailable: { true },
            candidateProposalStatusPolicyAvailable: { true },
            candidateProposalConfirmationInboxControllerProvider: { [weak self] lease, reviewBatchID in
                guard let self else {
                    preconditionFailure("Review-ready UIQA scenario was released before confirmation handoff")
                }
                requestedReviewBatchID = reviewBatchID
                let inbox = OwnerTruthInterviewCandidateConfirmationInboxViewController(
                    accountLease: lease,
                    focusedReviewBatchID: reviewBatchID,
                    client: confirmationInboxClient,
                    releasePolicyAvailable: { true }
                )
                confirmationInboxController = inbox
                return inbox
            }
        )
    }

    func observeHandoff(
        in navigationController: UINavigationController
    ) -> OwnerTruthInterviewCandidateProposalReviewReadyUIQAObservation {
        let visibleReviewBatchIDs = confirmationInboxController?.visibleReviewBatchIDsForUIQA ?? []
        let expectedReviewBatchID = naturalInputClient.reviewBatchIDForUIQA
        return OwnerTruthInterviewCandidateProposalReviewReadyUIQAObservation(
            confirmationInboxPresented: navigationController.topViewController === confirmationInboxController,
            focusedReviewBatchMatches: requestedReviewBatchID == expectedReviewBatchID
                && confirmationInboxController?.focusedReviewBatchIDForUIQA == expectedReviewBatchID,
            focusedInboxVisibleItemCount: visibleReviewBatchIDs.count,
            otherReviewBatchHidden: !visibleReviewBatchIDs.contains(
                confirmationInboxClient.otherReviewBatchIDForUIQA
            ),
            confirmationDetailPresented: navigationController.topViewController
                is OwnerTruthInterviewCandidateConfirmationViewController
        )
    }
}

private final class InterviewNaturalInputUIQAScenario {
    private let accountLease: AccountLease
    private let client: InterviewNaturalInputUIQAClient
    private var didSubmit = false
    private var didWrite = false
    private var didFinish = false
    private var resumeUseCase: OwnerTruthInterviewNaturalInputUseCase?

    init(accountLease: AccountLease, client: InterviewNaturalInputUIQAClient) {
        self.accountLease = accountLease
        self.client = client
    }

    func consume(
        _ state: OwnerTruthInterviewNaturalInputViewState,
        controller: OwnerTruthInterviewNaturalInputViewController
    ) {
        guard !didWrite, !didFinish, state.phase == .ready, let receipt = state.latestReceipt else { return }
        guard receipt.messageSequence != nil else {
            guard !didSubmit else { return }
            didSubmit = true
            DispatchQueue.main.async {
                controller.submitQAFixture(OwnerTruthInterviewNaturalInputUIQASmoke.fixtureText)
            }
            return
        }
        didWrite = true
        startResumeCheck(after: receipt, controller: controller)
    }

    private func startResumeCheck(
        after receipt: OwnerTruthInterviewNaturalInputReceipt,
        controller: OwnerTruthInterviewNaturalInputViewController
    ) {
        let transcriptCleared = controller.isTranscriptClearForQA
        let resumeUseCase = OwnerTruthInterviewNaturalInputUseCase(
            accountLease: accountLease,
            client: client
        )
        self.resumeUseCase = resumeUseCase
        resumeUseCase.onViewStateChange = { [weak self] resumedState in
            guard let self,
                  !self.didFinish,
                  resumedState.phase == .ready,
                  let resumedReceipt = resumedState.latestReceipt else {
                return
            }
            guard resumedReceipt.outcome == .resumed,
                  resumedReceipt.threadID == receipt.threadID,
                  resumedReceipt.sessionID == receipt.sessionID,
                  resumedReceipt.threadVersion == receipt.threadVersion,
                  resumedReceipt.sessionVersion == receipt.sessionVersion,
                  resumedReceipt.lifecycle == .active,
                  resumedReceipt.boundary == .open,
                  resumedReceipt.messageID == nil,
                  resumedReceipt.messageSequence == nil else {
                self.finish(
                    receipt: receipt,
                    transcriptCleared: transcriptCleared,
                    sessionResumed: false,
                    failureReason: "resumeReceiptMismatch"
                )
                return
            }
            self.finish(
                receipt: receipt,
                transcriptCleared: transcriptCleared,
                sessionResumed: self.client.startRequestCount == 1,
                failureReason: self.client.startRequestCount == 1 ? nil : "unexpectedSecondStart"
            )
        }
        resumeUseCase.send(.start)
    }

    private func finish(
        receipt: OwnerTruthInterviewNaturalInputReceipt,
        transcriptCleared: Bool,
        sessionResumed: Bool,
        failureReason: String?
    ) {
        guard !didFinish else { return }
        didFinish = true
        let result = OwnerTruthInterviewNaturalInputUIQASmokeResult(
            completed: OwnerTruthCandidateReviewQAGate.isEnabled
                && receipt.lifecycle == .active
                && receipt.boundary == .open
                && receipt.messageSequence == 1
                && transcriptCleared
                && sessionResumed,
            qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
            sessionCreated: true,
            sessionResumed: sessionResumed,
            startRequestCount: client.startRequestCount,
            inputRecorded: true,
            messageSequence: receipt.messageSequence,
            transcriptCleared: transcriptCleared,
            launchArguments: [
                QALaunchScenario.ownerTruthInterviewNaturalInputSmoke.rawValue,
                OwnerTruthCandidateReviewQAGate.launchArgument,
            ],
            failureReason: failureReason
        )
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewNaturalInputSmoke completed result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewNaturalInputSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }
}

struct OwnerTruthInterviewTopicSwitchUIQASmokeResult: Codable {
    static let fileName = "owner-truth-interview-topic-switch-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let topicSwitchButtonVisible: Bool
    let oldSessionPaused: Bool
    let newSessionStarted: Bool
    let oldAndNewSessionsDiffer: Bool
    let startRequestCount: Int
    let newSessionLifecycle: String?
    let newSessionBoundary: String?
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthInterviewTopicSwitchUIQASmoke {
    private static var activeScenario: InterviewNaturalInputTopicSwitchUIQAScenario?

    static func start(
        accountLease: AccountLease,
        navigationController: UINavigationController
    ) {
        let scenario = InterviewNaturalInputTopicSwitchUIQAScenario(
            accountLease: accountLease,
            navigationController: navigationController
        )
        activeScenario = scenario
        scenario.start()
    }

    static func writeFailure(_ reason: String) {
        write(
            OwnerTruthInterviewTopicSwitchUIQASmokeResult(
                completed: false,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                topicSwitchButtonVisible: false,
                oldSessionPaused: false,
                newSessionStarted: false,
                oldAndNewSessionsDiffer: false,
                startRequestCount: 0,
                newSessionLifecycle: nil,
                newSessionBoundary: nil,
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewTopicSwitchSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: reason
            ),
            logPrefix: "failed"
        )
    }

    fileprivate static func writeCompleted(
        topicSwitchButtonVisible: Bool,
        oldSessionPaused: Bool,
        newReceipt: OwnerTruthInterviewNaturalInputReceipt,
        oldAndNewSessionsDiffer: Bool,
        startRequestCount: Int
    ) {
        let newSessionStarted = newReceipt.lifecycle == .active
            && newReceipt.boundary == .open
            && newReceipt.messageID == nil
            && newReceipt.messageSequence == nil
        let completed = OwnerTruthCandidateReviewQAGate.isEnabled
            && topicSwitchButtonVisible
            && oldSessionPaused
            && newSessionStarted
            && oldAndNewSessionsDiffer
            && startRequestCount == 2
        write(
            OwnerTruthInterviewTopicSwitchUIQASmokeResult(
                completed: completed,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                topicSwitchButtonVisible: topicSwitchButtonVisible,
                oldSessionPaused: oldSessionPaused,
                newSessionStarted: newSessionStarted,
                oldAndNewSessionsDiffer: oldAndNewSessionsDiffer,
                startRequestCount: startRequestCount,
                newSessionLifecycle: newReceipt.lifecycle.rawValue,
                newSessionBoundary: newReceipt.boundary.rawValue,
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewTopicSwitchSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: completed ? nil : "topicSwitchInvariantMismatch"
            ),
            logPrefix: completed ? "completed" : "failed"
        )
        activeScenario = nil
    }

    fileprivate static func writeScenarioFailure(_ reason: String) {
        activeScenario = nil
        writeFailure(reason)
    }

    private static func write(_ result: OwnerTruthInterviewTopicSwitchUIQASmokeResult, logPrefix: String) {
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewTopicSwitchSmoke \(logPrefix) result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewTopicSwitchSmoke \(logPrefix) write=\(error.localizedDescription)")
        }
    }
}

private final class InterviewNaturalInputTopicSwitchUIQAScenario {
    private let accountLease: AccountLease
    private weak var navigationController: UINavigationController?
    private let client: InterviewNaturalInputUIQAClient
    private var didTrigger = false
    private var didFinish = false

    init(accountLease: AccountLease, navigationController: UINavigationController) {
        self.accountLease = accountLease
        self.navigationController = navigationController
        client = InterviewNaturalInputUIQAClient(vaultID: OwnerTruthVaultID(accountLease.vaultId))
    }

    func start() {
        guard let navigationController else {
            fail("navigationControllerUnavailable")
            return
        }
        let controller = OwnerTruthInterviewNaturalInputUIQASmoke.makePreviewViewController(
            accountLease: accountLease,
            client: client
        )
        controller.onViewStateRendered = { [weak self, weak controller] state in
            guard let self, let controller else { return }
            self.consume(state, controller: controller)
        }
        navigationController.setViewControllers([controller], animated: false)
        controller.loadViewIfNeeded()
    }

    private func consume(
        _ state: OwnerTruthInterviewNaturalInputViewState,
        controller: OwnerTruthInterviewNaturalInputViewController
    ) {
        guard !didFinish, state.phase == .ready, let receipt = state.latestReceipt else { return }
        if !didTrigger {
            guard receipt.lifecycle == .active,
                  receipt.boundary == .open,
                  client.startRequestCount == 1,
                  controller.isTopicSwitchActionVisibleForQA else {
                fail("topicSwitchControlUnavailable")
                return
            }
            didTrigger = true
            DispatchQueue.main.async {
                controller.triggerTopicSwitchForQA()
            }
            return
        }
        guard let pausedReceipt = client.lastTopicSwitchPauseReceipt,
              client.startRequestCount == 2 else {
            return
        }
        let oldSessionPaused = pausedReceipt.lifecycle == .paused
            && pausedReceipt.boundary == .open
        let oldAndNewSessionsDiffer = pausedReceipt.threadID != receipt.threadID
            && pausedReceipt.sessionID != receipt.sessionID
        OwnerTruthInterviewTopicSwitchUIQASmoke.writeCompleted(
            topicSwitchButtonVisible: controller.isTopicSwitchActionVisibleForQA,
            oldSessionPaused: oldSessionPaused,
            newReceipt: receipt,
            oldAndNewSessionsDiffer: oldAndNewSessionsDiffer,
            startRequestCount: client.startRequestCount
        )
        didFinish = true
    }

    private func fail(_ reason: String) {
        guard !didFinish else { return }
        didFinish = true
        OwnerTruthInterviewTopicSwitchUIQASmoke.writeScenarioFailure(reason)
    }
}

struct OwnerTruthInterviewPacingUIQASmokeResult: Codable {
    static let fileName = "owner-truth-interview-pacing-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let pacingActionsVisible: Bool
    let deepeningCompletedCount: Int
    let summaryCompletedCount: Int
    let summaryResetObserved: Bool
    let finalDeepeningTurnCount: Int
    let finalSessionVersion: Int?
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthInterviewPacingUIQASmoke {
    private static var activeScenario: InterviewNaturalInputPacingUIQAScenario?

    static func start(
        accountLease: AccountLease,
        navigationController: UINavigationController
    ) {
        let scenario = InterviewNaturalInputPacingUIQAScenario(
            accountLease: accountLease,
            navigationController: navigationController
        )
        activeScenario = scenario
        scenario.start()
    }

    static func writeFailure(_ reason: String) {
        write(
            OwnerTruthInterviewPacingUIQASmokeResult(
                completed: false,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                pacingActionsVisible: false,
                deepeningCompletedCount: 0,
                summaryCompletedCount: 0,
                summaryResetObserved: false,
                finalDeepeningTurnCount: 0,
                finalSessionVersion: nil,
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewPacingSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: reason
            ),
            logPrefix: "failed"
        )
    }

    fileprivate static func writeCompleted(
        pacingActionsVisible: Bool,
        events: [OwnerTruthInterviewPacingEvent],
        summaryResetObserved: Bool,
        finalDeepeningTurnCount: Int,
        finalReceipt: OwnerTruthInterviewNaturalInputReceipt
    ) {
        let deepeningCompletedCount = events.filter { $0 == .deepeningCompleted }.count
        let summaryCompletedCount = events.filter { $0 == .summaryCompleted }.count
        let finalReceiptIsActive = finalReceipt.lifecycle == .active
            && finalReceipt.boundary == .open
            && finalReceipt.messageID == nil
            && finalReceipt.messageSequence == nil
        let completed = OwnerTruthCandidateReviewQAGate.isEnabled
            && pacingActionsVisible
            && deepeningCompletedCount == 5
            && summaryCompletedCount == 1
            && summaryResetObserved
            && finalDeepeningTurnCount == 1
            && finalReceiptIsActive
        write(
            OwnerTruthInterviewPacingUIQASmokeResult(
                completed: completed,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                pacingActionsVisible: pacingActionsVisible,
                deepeningCompletedCount: deepeningCompletedCount,
                summaryCompletedCount: summaryCompletedCount,
                summaryResetObserved: summaryResetObserved,
                finalDeepeningTurnCount: finalDeepeningTurnCount,
                finalSessionVersion: finalReceipt.sessionVersion,
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewPacingSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: completed ? nil : "pacingInvariantMismatch"
            ),
            logPrefix: completed ? "completed" : "failed"
        )
        activeScenario = nil
    }

    fileprivate static func writeScenarioFailure(_ reason: String) {
        activeScenario = nil
        writeFailure(reason)
    }

    private static func write(_ result: OwnerTruthInterviewPacingUIQASmokeResult, logPrefix: String) {
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewPacingSmoke \(logPrefix) result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewPacingSmoke \(logPrefix) write=\(error.localizedDescription)")
        }
    }
}

private final class InterviewNaturalInputPacingUIQAScenario {
    private let accountLease: AccountLease
    private weak var navigationController: UINavigationController?
    private let client: InterviewNaturalInputUIQAClient
    private let plannedEvents: [OwnerTruthInterviewPacingEvent] = [
        .deepeningCompleted,
        .deepeningCompleted,
        .deepeningCompleted,
        .deepeningCompleted,
        .summaryCompleted,
        .deepeningCompleted,
    ]
    private var nextEventIndex = 0
    private var awaitingRecordedEvent = false
    private var summaryResetObserved = false
    private var didFinish = false

    init(accountLease: AccountLease, navigationController: UINavigationController) {
        self.accountLease = accountLease
        self.navigationController = navigationController
        client = InterviewNaturalInputUIQAClient(vaultID: OwnerTruthVaultID(accountLease.vaultId))
    }

    func start() {
        guard let navigationController else {
            fail("navigationControllerUnavailable")
            return
        }
        let controller = OwnerTruthInterviewNaturalInputUIQASmoke.makePreviewViewController(
            accountLease: accountLease,
            client: client
        )
        controller.onViewStateRendered = { [weak self, weak controller] state in
            guard let self, let controller else { return }
            self.consume(state, controller: controller)
        }
        navigationController.setViewControllers([controller], animated: false)
        controller.loadViewIfNeeded()
    }

    private func consume(
        _ state: OwnerTruthInterviewNaturalInputViewState,
        controller: OwnerTruthInterviewNaturalInputViewController
    ) {
        guard !didFinish,
              state.phase == .ready,
              let receipt = state.latestReceipt else {
            return
        }
        guard controller.arePacingActionsVisibleForQA else {
            fail("pacingControlsUnavailable")
            return
        }

        let recordedCount = client.pacingEvents.count
        guard recordedCount <= nextEventIndex else {
            fail("pacingEventCountOutOfOrder")
            return
        }
        if awaitingRecordedEvent {
            guard recordedCount == nextEventIndex else { return }
            awaitingRecordedEvent = false
        }
        if recordedCount >= 5,
           client.pacingEvents[4] == .summaryCompleted,
           client.pacingDeepeningTurnCount == 0 {
            summaryResetObserved = true
        }
        guard nextEventIndex < plannedEvents.count else {
            didFinish = true
            OwnerTruthInterviewPacingUIQASmoke.writeCompleted(
                pacingActionsVisible: controller.arePacingActionsVisibleForQA,
                events: client.pacingEvents,
                summaryResetObserved: summaryResetObserved,
                finalDeepeningTurnCount: client.pacingDeepeningTurnCount,
                finalReceipt: receipt
            )
            return
        }

        let nextEvent = plannedEvents[nextEventIndex]
        nextEventIndex += 1
        awaitingRecordedEvent = true
        DispatchQueue.main.async {
            controller.triggerPacingForQA(nextEvent)
        }
    }

    private func fail(_ reason: String) {
        guard !didFinish else { return }
        didFinish = true
        OwnerTruthInterviewPacingUIQASmoke.writeScenarioFailure(reason)
    }
}

struct OwnerTruthInterviewBoundaryUIQASmokeResult: Codable {
    struct ActionResult: Codable {
        let boundary: String
        let lifecycle: String
        let continuationState: String
        let canContinue: Bool
        let canContinueLater: Bool
    }

    static let fileName = "owner-truth-interview-boundary-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let boundaryButtonsVisible: Bool
    let doNotAskRestoreCompleted: Bool
    let cooldownRestoreCompleted: Bool
    let actionResults: [ActionResult]
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

enum OwnerTruthInterviewBoundaryUIQASmoke {
    private static var activeScenario: InterviewNaturalInputBoundaryUIQAScenario?

    static func start(
        accountLease: AccountLease,
        navigationController: UINavigationController
    ) {
        let scenario = InterviewNaturalInputBoundaryUIQAScenario(
            accountLease: accountLease,
            navigationController: navigationController
        )
        activeScenario = scenario
        scenario.start()
    }

    static func writeFailure(_ reason: String) {
        write(
            OwnerTruthInterviewBoundaryUIQASmokeResult(
                completed: false,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                boundaryButtonsVisible: false,
                doNotAskRestoreCompleted: false,
                cooldownRestoreCompleted: false,
                actionResults: [],
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewBoundarySmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: reason
            ),
            logPrefix: "failed"
        )
    }

    fileprivate static func writeCompleted(
        boundaryButtonsVisible: Bool,
        actionResults: [OwnerTruthInterviewBoundaryUIQASmokeResult.ActionResult],
        doNotAskRestoreCompleted: Bool,
        cooldownRestoreCompleted: Bool
    ) {
        let expectedBoundaries = [
            OwnerTruthInterviewSessionBoundary.skipOnce.rawValue,
            OwnerTruthInterviewSessionBoundary.cooldown.rawValue,
            OwnerTruthInterviewSessionBoundary.doNotAsk.rawValue,
        ]
        let completed = OwnerTruthCandidateReviewQAGate.isEnabled
            && boundaryButtonsVisible
            && actionResults.map(\.boundary) == expectedBoundaries
            && doNotAskRestoreCompleted
            && cooldownRestoreCompleted
            && actionResults[0].lifecycle == OwnerTruthInterviewSessionLifecycle.active.rawValue
            && actionResults[0].canContinue
            && actionResults[1].lifecycle == OwnerTruthInterviewSessionLifecycle.paused.rawValue
            && !actionResults[1].canContinue
            && actionResults[1].canContinueLater
            && actionResults[2].lifecycle == OwnerTruthInterviewSessionLifecycle.paused.rawValue
            && !actionResults[2].canContinue
            && !actionResults[2].canContinueLater
        write(
            OwnerTruthInterviewBoundaryUIQASmokeResult(
                completed: completed,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                boundaryButtonsVisible: boundaryButtonsVisible,
                doNotAskRestoreCompleted: doNotAskRestoreCompleted,
                cooldownRestoreCompleted: cooldownRestoreCompleted,
                actionResults: actionResults,
                launchArguments: [
                    QALaunchScenario.ownerTruthInterviewBoundarySmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: completed ? nil : "unexpectedBoundaryResult"
            ),
            logPrefix: completed ? "completed" : "failed"
        )
        activeScenario = nil
    }

    fileprivate static func writeScenarioFailure(_ reason: String) {
        activeScenario = nil
        writeFailure(reason)
    }

    private static func write(_ result: OwnerTruthInterviewBoundaryUIQASmokeResult, logPrefix: String) {
        do {
            let resultURL = try result.writeToDocuments()
            print("[UI_QA] OwnerTruthInterviewBoundarySmoke \(logPrefix) result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthInterviewBoundarySmoke \(logPrefix) write=\(error.localizedDescription)")
        }
    }
}

private final class InterviewNaturalInputBoundaryUIQAScenario {
    private let accountLease: AccountLease
    private weak var navigationController: UINavigationController?
    private let boundaries: [OwnerTruthInterviewSessionBoundary] = [.skipOnce, .cooldown, .doNotAsk]
    private var currentIndex = 0
    private var didTriggerCurrentBoundary = false
    private var awaitingDoNotAskRestore = false
    private var awaitingCooldownRestore = false
    private var actionResults: [OwnerTruthInterviewBoundaryUIQASmokeResult.ActionResult] = []
    private var didFinish = false

    init(accountLease: AccountLease, navigationController: UINavigationController) {
        self.accountLease = accountLease
        self.navigationController = navigationController
    }

    func start() {
        showNextBoundary()
    }

    private func showNextBoundary() {
        guard !didFinish else { return }
        guard currentIndex < boundaries.count else {
            didFinish = true
            OwnerTruthInterviewBoundaryUIQASmoke.writeCompleted(
                boundaryButtonsVisible: true,
                actionResults: actionResults,
                doNotAskRestoreCompleted: false,
                cooldownRestoreCompleted: false
            )
            return
        }
        guard let navigationController else {
            fail("navigationControllerUnavailable")
            return
        }
        let boundary = boundaries[currentIndex]
        let controller = OwnerTruthInterviewNaturalInputUIQASmoke.makePreviewViewController(
            accountLease: accountLease
        )
        controller.onViewStateRendered = { [weak self, weak controller] state in
            guard let self, let controller else { return }
            self.consume(state, controller: controller, boundary: boundary)
        }
        navigationController.setViewControllers([controller], animated: false)
        controller.loadViewIfNeeded()
    }

    private func consume(
        _ state: OwnerTruthInterviewNaturalInputViewState,
        controller: OwnerTruthInterviewNaturalInputViewController,
        boundary: OwnerTruthInterviewSessionBoundary
    ) {
        guard !didFinish, state.phase == .ready, let receipt = state.latestReceipt else { return }
        if awaitingCooldownRestore {
            guard receipt.boundary == .open,
                  receipt.lifecycle == .active,
                  let continuation = state.continuation,
                  continuation.canContinue,
                  controller.areBoundaryActionsVisibleForQA else {
                if state.continuation != nil {
                    fail("cooldownRestoreFailed")
                }
                return
            }
            awaitingCooldownRestore = false
            currentIndex += 1
            didTriggerCurrentBoundary = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                self?.showNextBoundary()
            }
            return
        }
        if awaitingDoNotAskRestore {
            guard receipt.boundary == .open,
                  receipt.lifecycle == .active,
                  let continuation = state.continuation,
                  continuation.canContinue,
                  controller.areBoundaryActionsVisibleForQA else {
                if state.continuation != nil {
                    fail("doNotAskRestoreFailed")
                }
                return
            }
            didFinish = true
            OwnerTruthInterviewBoundaryUIQASmoke.writeCompleted(
                boundaryButtonsVisible: true,
                actionResults: actionResults,
                doNotAskRestoreCompleted: true,
                cooldownRestoreCompleted: true
            )
            return
        }
        if !didTriggerCurrentBoundary {
            guard receipt.boundary == .open, controller.areBoundaryActionsVisibleForQA else {
                fail("boundaryControlsUnavailable")
                return
            }
            didTriggerCurrentBoundary = true
            DispatchQueue.main.async {
                controller.triggerBoundaryButtonForQA(boundary)
            }
            return
        }
        guard receipt.boundary == boundary, let continuation = state.continuation else { return }
        guard validates(receipt: receipt, continuation: continuation, for: boundary) else {
            fail("unexpectedBoundaryContinuation")
            return
        }
        actionResults.append(
            OwnerTruthInterviewBoundaryUIQASmokeResult.ActionResult(
                boundary: boundary.rawValue,
                lifecycle: receipt.lifecycle.rawValue,
                continuationState: continuation.state.rawValue,
                canContinue: continuation.canContinue,
                canContinueLater: continuation.canContinueLater
            )
        )
        if boundary == .doNotAsk {
            guard controller.isDoNotAskRestoreActionVisibleForQA else {
                fail("doNotAskRestoreUnavailable")
                return
            }
            awaitingDoNotAskRestore = true
            DispatchQueue.main.async {
                controller.triggerDoNotAskRestoreForQA()
            }
            return
        }
        if boundary == .cooldown {
            guard controller.isCooldownRestoreActionVisibleForQA else {
                fail("cooldownRestoreUnavailable")
                return
            }
            awaitingCooldownRestore = true
            DispatchQueue.main.async {
                controller.triggerCooldownRestoreForQA()
            }
            return
        }
        currentIndex += 1
        didTriggerCurrentBoundary = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.showNextBoundary()
        }
    }

    private func validates(
        receipt: OwnerTruthInterviewNaturalInputReceipt,
        continuation: OwnerTruthInterviewNaturalInputContinuation,
        for boundary: OwnerTruthInterviewSessionBoundary
    ) -> Bool {
        switch boundary {
        case .skipOnce:
            return receipt.lifecycle == .active
                && continuation.state == .readyForNarrative
                && continuation.canContinue
                && continuation.canContinueLater
        case .cooldown:
            return receipt.lifecycle == .paused
                && continuation.state == .paused
                && !continuation.canContinue
                && continuation.canContinueLater
        case .doNotAsk:
            return receipt.lifecycle == .paused
                && continuation.state == .paused
                && !continuation.canContinue
                && !continuation.canContinueLater
        case .open:
            return false
        }
    }

    private func fail(_ reason: String) {
        guard !didFinish else { return }
        didFinish = true
        OwnerTruthInterviewBoundaryUIQASmoke.writeScenarioFailure(reason)
    }
}

final class InterviewNaturalInputUIQAClient: OwnerTruthInterviewNaturalInputClient,
    OwnerTruthInterviewPendingReviewBatchInboxClient,
    OwnerTruthInterviewReviewBatchAcknowledgementClient,
    OwnerTruthInterviewCandidateProposalAdmissionClient,
    OwnerTruthInterviewCandidateProposalStatusClient {
    private let vaultID: OwnerTruthVaultID?
    private let featureGateService: FeatureGateService
    private let postNarrativeContinuationState: OwnerTruthInterviewNaturalInputContinuationState
    private let candidateProposalReviewState: OwnerTruthInterviewCandidateProposalReviewState
    private var sessionsWithNarrative = Set<UUID>()
    private var endedSessions = Set<UUID>()
    private var boundariesBySessionID: [UUID: OwnerTruthInterviewSessionBoundary] = [:]
    private var currentSessionReceipt: OwnerTruthInterviewNaturalInputReceipt?
    private(set) var startRequestCount = 0
    private(set) var lastTopicSwitchPauseReceipt: OwnerTruthInterviewNaturalInputReceipt?
    private(set) var pacingEvents: [OwnerTruthInterviewPacingEvent] = []
    private(set) var pacingDeepeningTurnCount = 0
    private(set) var lastEndedReceipt: OwnerTruthInterviewNaturalInputReceipt?
    private let reviewBatchID = OwnerTruthRecordID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-0000000000b7")!
    )
    private var acknowledgedReviewBatch = false
    private var candidateProposalAdmitted = false
    private(set) var candidateProposalStatusRequestCount = 0
    private(set) var appendRequestCount = 0
    private(set) var endRequestCount = 0
    private(set) var acknowledgementRequestCount = 0
    private(set) var admissionRequestCount = 0

    var reviewBatchIDForUIQA: OwnerTruthRecordID { reviewBatchID }

    func freshOwnerTruthInterviewNaturalInputDecision() -> FeatureDecision? {
        featureGateService.requestServerPolicyManagedDecision(for: .echoTextInput)
    }

    func freshOwnerTruthInterviewCandidateProposalAdmissionDecision() -> FeatureDecision? {
        featureGateService.requestServerPolicyManagedDecision(
            for: .ownerTruthCandidateReview
        )
    }

    init(
        vaultID: OwnerTruthVaultID?,
        postNarrativeContinuationState: OwnerTruthInterviewNaturalInputContinuationState = .narrativeRecorded,
        candidateProposalReviewState: OwnerTruthInterviewCandidateProposalReviewState = .notReady,
        featureGateService: FeatureGateService = .shared
    ) {
        self.vaultID = vaultID
        self.postNarrativeContinuationState = postNarrativeContinuationState
        self.candidateProposalReviewState = candidateProposalReviewState
        self.featureGateService = featureGateService
    }

    func fetchOwnerTruthInterviewNaturalInputCurrentSession(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputCurrentSession, Error>) -> Void
    ) {
        guard self.vaultID == vaultID else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            let currentSession: Any
            if let receipt = currentSessionReceipt {
                currentSession = [
                    "status": OwnerTruthInterviewNaturalInputReceiptOutcome.resumed.rawValue,
                    "threadId": receipt.threadID.rawValue.uuidString,
                    "sessionId": receipt.sessionID.rawValue.uuidString,
                    "threadVersion": receipt.threadVersion,
                    "sessionVersion": receipt.sessionVersion,
                    "state": receipt.lifecycle.rawValue,
                    "boundary": receipt.boundary.rawValue,
                ]
            } else {
                currentSession = NSNull()
            }
            completion(.success(try OwnerTruthInterviewNaturalInputCurrentSession(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputCurrentSession.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "currentSession": currentSession,
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func startOwnerTruthInterviewNaturalInput(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewNaturalInputStartCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            startRequestCount += 1
            let receipt = try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": 1,
                        "sessionVersion": 1,
                        "state": OwnerTruthInterviewSessionLifecycle.active.rawValue,
                        "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )
            currentSessionReceipt = receipt
            completion(.success(receipt))
        } catch {
            completion(.failure(error))
        }
    }

    func appendOwnerTruthInterviewNaturalInput(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewNaturalInputAppendCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              let clientSequenceNumber = command.clientSequenceNumber else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        appendRequestCount += 1
        sessionsWithNarrative.insert(command.sessionID.rawValue)
        do {
            let receipt = try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": command.expectedThreadVersion + 1,
                        "sessionVersion": command.expectedSessionVersion + 1,
                        "state": OwnerTruthInterviewSessionLifecycle.active.rawValue,
                        "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                        "messageId": command.messageID.rawValue.uuidString,
                        "messageSequence": 1,
                        "clientSequenceNumber": clientSequenceNumber,
                        "continuousClientSequence": clientSequenceNumber,
                        "deliveryState": OwnerTruthInterviewNaturalInputDeliveryState.contiguous.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )
            currentSessionReceipt = receipt
            completion(.success(receipt))
        } catch {
            completion(.failure(error))
        }
    }

    func endOwnerTruthInterviewNaturalInput(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewEndCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              let current = currentSessionReceipt,
              current.threadID == command.threadID,
              current.sessionID == command.sessionID,
              current.lifecycle == .active,
              current.boundary == .open,
              current.threadVersion == command.expectedThreadVersion,
              current.sessionVersion == command.expectedSessionVersion,
              let lastClientSequenceNumber = command.lastClientSequenceNumber,
              sessionsWithNarrative.contains(command.sessionID.rawValue) else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            endRequestCount += 1
            let receipt = try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": command.expectedThreadVersion + 1,
                        "sessionVersion": command.expectedSessionVersion + 2,
                        "state": OwnerTruthInterviewSessionLifecycle.ended.rawValue,
                        "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                        "continuousClientSequence": lastClientSequenceNumber,
                        "deliveryState": OwnerTruthInterviewNaturalInputDeliveryState.closedAfterContiguousDelivery.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )
            endedSessions.insert(command.sessionID.rawValue)
            lastEndedReceipt = receipt
            currentSessionReceipt = nil
            completion(.success(receipt))
        } catch {
            completion(.failure(error))
        }
    }

    func fetchOwnerTruthInterviewPendingReviewBatchInbox(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthInterviewPendingReviewBatchInbox, Error>) -> Void
    ) {
        guard self.vaultID == vaultID, let receipt = lastEndedReceipt else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            completion(.success(try OwnerTruthInterviewPendingReviewBatchInbox(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewPendingReviewBatchInbox.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "reviewBatches": acknowledgedReviewBatch ? [] : [[
                        "reviewBatchId": reviewBatchID.rawValue.uuidString,
                        "threadId": receipt.threadID.rawValue.uuidString,
                        "sessionId": receipt.sessionID.rawValue.uuidString,
                        "reviewBatchVersion": 1,
                        "sessionVersion": receipt.sessionVersion,
                        "trigger": OwnerTruthInterviewReviewBatchTrigger.sessionExit.rawValue,
                        "capturedCandidateBatchTurnCount": 1,
                    ]],
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func fetchOwnerTruthInterviewPendingReviewBatchInbox(
        authority: OwnerTruthInterviewNaturalInputRequestAuthority,
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthInterviewPendingReviewBatchInbox, Error>) -> Void
    ) {
        guard authority.featureDecision.feature == .echoTextInput,
              authority.featureDecision.allowed,
              authority.accountLease.vaultId == vaultID.rawValue else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        fetchOwnerTruthInterviewPendingReviewBatchInbox(
            vaultID: vaultID,
            completion: completion
        )
    }

    func acknowledgeOwnerTruthInterviewReviewBatch(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewReviewBatchAcknowledgementCommand,
        completion: @escaping (Result<OwnerTruthInterviewReviewBatchAcknowledgementReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              let receipt = lastEndedReceipt,
              command.reviewBatchID == reviewBatchID,
              command.threadID == receipt.threadID,
              command.sessionID == receipt.sessionID,
              command.expectedSessionVersion == receipt.sessionVersion,
              command.expectedReviewBatchVersion == 1 else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            acknowledgementRequestCount += 1
            let outcome: OwnerTruthInterviewReviewBatchAcknowledgementOutcome = acknowledgedReviewBatch
                ? .deduplicated
                : .acknowledged
            acknowledgedReviewBatch = true
            completion(.success(try OwnerTruthInterviewReviewBatchAcknowledgementReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewReviewBatchAcknowledgementReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "status": outcome.rawValue,
                    "session": [
                        "threadId": receipt.threadID.rawValue.uuidString,
                        "sessionId": receipt.sessionID.rawValue.uuidString,
                        "sessionVersion": receipt.sessionVersion + 1,
                    ],
                    "reviewBatch": [
                        "reviewBatchId": reviewBatchID.rawValue.uuidString,
                        "trigger": OwnerTruthInterviewReviewBatchTrigger.sessionExit.rawValue,
                        "state": "acknowledged",
                        "capturedCandidateBatchTurnCount": 1,
                        "rowVersion": 2,
                    ],
                    "candidateProposal": ["status": "notStarted"],
                    "memoryActivation": ["status": "notApplicable"],
                ],
                expectedVaultID: vaultID,
                expectedReviewBatchID: reviewBatchID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func acknowledgeOwnerTruthInterviewReviewBatchWrite(
        authority: OwnerTruthInterviewNaturalInputRequestAuthority,
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewReviewBatchAcknowledgementCommand,
        diagnosticTraceID: String,
        completion: @escaping (
            OwnerTruthInterviewWriteTransportOutcome<OwnerTruthInterviewReviewBatchAcknowledgementReceipt>
        ) -> Void
    ) {
        guard authority.featureDecision.feature == .echoTextInput,
              authority.featureDecision.allowed,
              authority.accountLease.vaultId == vaultID.rawValue,
              !diagnosticTraceID.isEmpty else {
            completion(.notSent(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        acknowledgeOwnerTruthInterviewReviewBatch(
            vaultID: vaultID,
            command: command
        ) { result in
            completion(.classify(result, exposure: .unknown))
        }
    }

    func admitOwnerTruthInterviewCandidateProposal(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewCandidateProposalAdmissionCommand,
        completion: @escaping (Result<OwnerTruthInterviewCandidateProposalAdmissionReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              acknowledgedReviewBatch,
              command.reviewBatchID == reviewBatchID,
              command.expectedReviewBatchVersion == 2 else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            admissionRequestCount += 1
            let outcome: OwnerTruthCommandOutcome = candidateProposalAdmitted ? .deduplicated : .created
            candidateProposalAdmitted = true
            completion(.success(try OwnerTruthInterviewCandidateProposalAdmissionReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewCandidateProposalAdmissionReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "status": outcome.rawValue,
                    "reviewBatch": [
                        "reviewBatchId": reviewBatchID.rawValue.uuidString,
                    ],
                    "source": [
                        "status": "admitted",
                        "kind": "conversation",
                        "version": 1,
                    ],
                    "candidateExtraction": [
                        "status": "requested",
                        "ownerMessageCount": 1,
                    ],
                    "candidate": ["status": "notCreated"],
                    "memoryActivation": ["status": "notApplicable"],
                ],
                expectedVaultID: vaultID,
                expectedReviewBatchID: reviewBatchID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func fetchOwnerTruthInterviewCandidateProposalStatus(
        vaultID: OwnerTruthVaultID,
        reviewBatchID: OwnerTruthRecordID,
        completion: @escaping (Result<OwnerTruthInterviewCandidateProposalStatus, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              candidateProposalAdmitted,
              reviewBatchID == self.reviewBatchID else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            candidateProposalStatusRequestCount += 1
            let extractionState: OwnerTruthInterviewCandidateProposalExtractionState
            switch candidateProposalReviewState {
            case .notReady:
                extractionState = .requested
            case .reviewReady, .noCandidates:
                extractionState = .succeeded
            case .extractionFailed:
                extractionState = .failed
            case .extractionQuarantined:
                extractionState = .quarantined
            }
            let extractionJobState: OwnerTruthInterviewCandidateProposalExtractionJobState
            switch extractionState {
            case .requested:
                extractionJobState = .pending
            case .succeeded:
                extractionJobState = .succeeded
            case .failed, .quarantined:
                extractionJobState = .failed
            case .notRequested, .blocked:
                extractionJobState = .notCreated
            }
            completion(.success(try OwnerTruthInterviewCandidateProposalStatus(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewCandidateProposalStatus.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "reviewBatch": [
                        "reviewBatchId": reviewBatchID.rawValue.uuidString,
                        "state": OwnerTruthInterviewCandidateProposalReviewBatchState.acknowledged.rawValue,
                    ],
                    "candidateProposal": [
                        "status": OwnerTruthInterviewCandidateProposalAdmissionState.admitted.rawValue,
                    ],
                    "source": [
                        "status": OwnerTruthInterviewCandidateProposalSourceState.admitted.rawValue,
                    ],
                    "candidateExtraction": [
                        "status": extractionState.rawValue,
                        "jobState": extractionJobState.rawValue,
                        "attempt": 0,
                        "maxAttempts": 3,
                        "retryAvailableAt": NSNull(),
                        "firstFailureCode": NSNull(),
                        "failureCode": NSNull(),
                        "failureCategory": NSNull(),
                        "terminationCode": NSNull(),
                        "retryable": false,
                        "deadLetterState": NSNull(),
                    ],
                    "effectExecution": [
                        "status": OwnerTruthInterviewCandidateProposalEffectState.disabled.rawValue,
                    ],
                    "candidateReview": [
                        "status": candidateProposalReviewState.rawValue,
                    ],
                ],
                expectedVaultID: vaultID,
                expectedReviewBatchID: reviewBatchID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    /// A local-only, content-free discovery fixture for the focused reviewReady
    /// handoff. The view under test receives two opaque batches and must show
    /// only the batch admitted by the current natural-input session.
    final class CandidateConfirmationInboxFixture: OwnerTruthInterviewCandidateConfirmationInboxClient {
        private let vaultID: OwnerTruthVaultID?
        private let focusedReviewBatchID: OwnerTruthRecordID
        private let otherReviewBatchID = OwnerTruthRecordID(
            rawValue: UUID(uuidString: "00000000-0000-0000-0000-0000000000b8")!
        )
        private(set) var requestCount = 0

        init(vaultID: OwnerTruthVaultID?, focusedReviewBatchID: OwnerTruthRecordID) {
            self.vaultID = vaultID
            self.focusedReviewBatchID = focusedReviewBatchID
        }

        var otherReviewBatchIDForUIQA: OwnerTruthRecordID { otherReviewBatchID }

        func fetchOwnerTruthInterviewCandidateConfirmationInbox(
            vaultID: OwnerTruthVaultID,
            completion: @escaping (Result<OwnerTruthInterviewCandidateConfirmationInbox, Error>) -> Void
        ) {
            guard self.vaultID == vaultID else {
                completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
                return
            }
            requestCount += 1
            do {
                completion(.success(try OwnerTruthInterviewCandidateConfirmationInbox(
                    backendJSONObject: [
                        "schemaVersion": OwnerTruthInterviewCandidateConfirmationInbox.schemaVersion,
                        "vaultId": vaultID.rawValue,
                        "confirmations": [
                            [
                                "reviewBatchId": focusedReviewBatchID.rawValue.uuidString,
                                "readiness": OwnerTruthInterviewCandidateReviewReadiness.reviewReady.rawValue,
                                "batchCandidateCount": 1,
                                "singleCandidateCount": 0,
                            ],
                            [
                                "reviewBatchId": otherReviewBatchID.rawValue.uuidString,
                                "readiness": OwnerTruthInterviewCandidateReviewReadiness.reviewReady.rawValue,
                                "batchCandidateCount": 1,
                                "singleCandidateCount": 1,
                            ],
                        ],
                    ],
                    expectedVaultID: vaultID
                )))
            } catch {
                completion(.failure(error))
            }
        }
    }

    func setOwnerTruthInterviewBoundary(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewBoundaryCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        boundariesBySessionID[command.sessionID.rawValue] = command.boundary
        let lifecycle: OwnerTruthInterviewSessionLifecycle = command.boundary == .skipOnce
            ? .active
            : .paused
        do {
            completion(.success(try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": 1,
                        "sessionVersion": command.expectedSessionVersion + 1,
                        "state": lifecycle.rawValue,
                        "boundary": command.boundary.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func pauseOwnerTruthInterviewForTopicSwitch(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewPauseForTopicSwitchCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              let current = currentSessionReceipt,
              current.threadID == command.threadID,
              current.sessionID == command.sessionID,
              current.lifecycle == .active,
              current.threadVersion == command.expectedThreadVersion,
              current.sessionVersion == command.expectedSessionVersion else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            let receipt = try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": command.expectedThreadVersion + 1,
                        "sessionVersion": command.expectedSessionVersion + 1,
                        "state": OwnerTruthInterviewSessionLifecycle.paused.rawValue,
                        "boundary": current.boundary.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )
            boundariesBySessionID[command.sessionID.rawValue] = current.boundary
            currentSessionReceipt = nil
            lastTopicSwitchPauseReceipt = receipt
            completion(.success(receipt))
        } catch {
            completion(.failure(error))
        }
    }

    func recordOwnerTruthInterviewPacing(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewPacingCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              let current = currentSessionReceipt,
              current.threadID == command.threadID,
              current.sessionID == command.sessionID,
              current.lifecycle == .active,
              current.boundary == .open,
              current.sessionVersion == command.expectedSessionVersion else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        if command.event == .summaryCompleted, pacingDeepeningTurnCount < 2 {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        switch command.event {
        case .deepeningCompleted:
            pacingDeepeningTurnCount += 1
        case .summaryCompleted:
            pacingDeepeningTurnCount = 0
        }
        pacingEvents.append(command.event)
        do {
            let receipt = try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": current.threadVersion,
                        "sessionVersion": command.expectedSessionVersion + 1,
                        "state": OwnerTruthInterviewSessionLifecycle.active.rawValue,
                        "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )
            currentSessionReceipt = receipt
            completion(.success(receipt))
        } catch {
            completion(.failure(error))
        }
    }

    func restoreOwnerTruthInterviewDoNotAsk(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewRestoreDoNotAskCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        guard self.vaultID == vaultID,
              boundariesBySessionID[command.sessionID.rawValue] == .doNotAsk else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        boundariesBySessionID[command.sessionID.rawValue] = .open
        do {
            completion(.success(try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": 1,
                        "sessionVersion": command.expectedSessionVersion + 1,
                        "state": OwnerTruthInterviewSessionLifecycle.active.rawValue,
                        "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func restoreOwnerTruthInterviewCooldown(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthInterviewRestoreCooldownCommand,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputReceipt, Error>) -> Void
    ) {
        // Server clock enforcement is covered by the deployed Postgres smoke.
        // This in-memory client only proves the QA control calls the typed
        // restore contract and returns to an active/open presentation.
        guard self.vaultID == vaultID,
              boundariesBySessionID[command.sessionID.rawValue] == .cooldown else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        boundariesBySessionID[command.sessionID.rawValue] = .open
        do {
            completion(.success(try OwnerTruthInterviewNaturalInputReceipt(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputReceipt.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "receipt": [
                        "status": OwnerTruthCommandOutcome.created.rawValue,
                        "threadId": command.threadID.rawValue.uuidString,
                        "sessionId": command.sessionID.rawValue.uuidString,
                        "threadVersion": 1,
                        "sessionVersion": command.expectedSessionVersion + 1,
                        "state": OwnerTruthInterviewSessionLifecycle.active.rawValue,
                        "boundary": OwnerTruthInterviewSessionBoundary.open.rawValue,
                    ],
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func fetchOwnerTruthInterviewNaturalInputContinuation(
        vaultID: OwnerTruthVaultID,
        sessionID: OwnerTruthRecordID,
        completion: @escaping (Result<OwnerTruthInterviewNaturalInputContinuation, Error>) -> Void
    ) {
        guard self.vaultID == vaultID else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        if endedSessions.contains(sessionID.rawValue) {
            do {
                completion(.success(try OwnerTruthInterviewNaturalInputContinuation(
                    backendJSONObject: [
                        "schemaVersion": OwnerTruthInterviewNaturalInputContinuation.schemaVersion,
                        "vaultId": vaultID.rawValue,
                        "presentation": [
                            "state": OwnerTruthInterviewNaturalInputContinuationState.reviewPending.rawValue,
                            "canContinue": false,
                            "canContinueLater": true,
                        ],
                    ],
                    expectedVaultID: vaultID
                )))
            } catch {
                completion(.failure(error))
            }
            return
        }
        let boundary = boundariesBySessionID[sessionID.rawValue] ?? .open
        let presentation: (
            state: OwnerTruthInterviewNaturalInputContinuationState,
            canContinue: Bool,
            canContinueLater: Bool
        )
        switch boundary {
        case .open, .skipOnce:
            presentation = sessionsWithNarrative.contains(sessionID.rawValue)
                ? (postNarrativeContinuationState, true, true)
                : (.readyForNarrative, true, true)
        case .cooldown:
            presentation = (.paused, false, true)
        case .doNotAsk:
            presentation = (.paused, false, false)
        }
        do {
            completion(.success(try OwnerTruthInterviewNaturalInputContinuation(
                backendJSONObject: [
                    "schemaVersion": OwnerTruthInterviewNaturalInputContinuation.schemaVersion,
                    "vaultId": vaultID.rawValue,
                    "presentation": [
                        "state": presentation.state.rawValue,
                        "canContinue": presentation.canContinue,
                        "canContinueLater": presentation.canContinueLater,
                    ],
                ],
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }
}

private enum InterviewNaturalInputUIQAClientError: Error {
    case invalidRequest
}

struct OwnerTruthKnowledgeRecommendationPlanUIQASmokeResult: Codable {
    static let fileName = "owner-truth-knowledge-recommendation-plan-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let selectionState: String?
    let selectedSlots: [String]
    let selectedCount: Int
    let filteredCount: Int
    let coverageDimensionCount: Int
    let candidateIdentifierExposed: Bool
    let singleRecommendationAccepted: Bool
    let emptyRecommendationAccepted: Bool
    let nonReadyPlanAccepted: Bool
    let malformedPlanRejected: Bool
    let useCasePhase: String?
    let useCaseSelectedCount: Int
    let useCaseCoverageDimensionCount: Int
    let useCaseOpaqueIdentifiersExposed: Bool
    let useCaseStaleCompletionRejected: Bool
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

/// This smoke has no product surface. It proves that the iOS client accepts
/// the server-planned, value-minimized M0-B response without retaining opaque
/// candidate or projection identifiers.
enum OwnerTruthKnowledgeRecommendationPlanUIQASmoke {
    static func run(accountLease: AccountLease) {
        guard let vaultID = OwnerTruthVaultID(accountLease.vaultId) else {
            writeFailure("vaultUnavailable")
            return
        }
        let client = OwnerTruthKnowledgeRecommendationPlanUIQAClient(
            vaultID: vaultID
        )
        client.fetchOwnerTruthKnowledgeRecommendationPlan(vaultID: vaultID) { result in
            switch result {
            case .success(let plan):
                let variants = client.verifyContractVariants(vaultID: vaultID)
                let useCaseVariants = verifyUseCaseVariants(
                    accountLease: accountLease,
                    vaultID: vaultID
                )
                let slots = plan.selected.map(\.slot.rawValue)
                let expectedSlots: Set<OwnerTruthKnowledgeRecommendationSlot> = [.continuity, .breadth]
                let completed = OwnerTruthCandidateReviewQAGate.isEnabled
                    && plan.state == .ready
                    && plan.selected.count == 2
                    && Set(plan.selected.map(\.slot)) == expectedSlots
                    && plan.filteredCount == 1
                    && plan.coverage.count == OwnerTruthKnowledgeRecommendationDimension.allCases.count
                    && variants.singleRecommendationAccepted
                    && variants.emptyRecommendationAccepted
                    && variants.nonReadyPlanAccepted
                    && variants.malformedPlanRejected
                    && useCaseVariants.phase == .ready
                    && useCaseVariants.selectedCount == 2
                    && useCaseVariants.coverageDimensionCount
                        == OwnerTruthKnowledgeRecommendationDimension.allCases.count
                    && !useCaseVariants.opaqueIdentifiersExposed
                    && useCaseVariants.staleCompletionRejected
                write(
                    OwnerTruthKnowledgeRecommendationPlanUIQASmokeResult(
                        completed: completed,
                        qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                        selectionState: plan.state.rawValue,
                        selectedSlots: slots,
                        selectedCount: plan.selected.count,
                        filteredCount: plan.filteredCount,
                        coverageDimensionCount: plan.coverage.count,
                        candidateIdentifierExposed: false,
                        singleRecommendationAccepted: variants.singleRecommendationAccepted,
                        emptyRecommendationAccepted: variants.emptyRecommendationAccepted,
                        nonReadyPlanAccepted: variants.nonReadyPlanAccepted,
                        malformedPlanRejected: variants.malformedPlanRejected,
                        useCasePhase: useCaseVariants.phase.rawValue,
                        useCaseSelectedCount: useCaseVariants.selectedCount,
                        useCaseCoverageDimensionCount: useCaseVariants.coverageDimensionCount,
                        useCaseOpaqueIdentifiersExposed: useCaseVariants.opaqueIdentifiersExposed,
                        useCaseStaleCompletionRejected: useCaseVariants.staleCompletionRejected,
                        launchArguments: [
                            QALaunchScenario.ownerTruthKnowledgeRecommendationPlanSmoke.rawValue,
                            OwnerTruthCandidateReviewQAGate.launchArgument,
                        ],
                        failureReason: completed ? nil : "planInvariantMismatch"
                    )
                )
            case .failure:
                writeFailure("planParseFailed")
            }
        }
    }

    static func writeFailure(_ reason: String) {
        write(
            OwnerTruthKnowledgeRecommendationPlanUIQASmokeResult(
                completed: false,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                selectionState: nil,
                selectedSlots: [],
                selectedCount: 0,
                filteredCount: 0,
                coverageDimensionCount: 0,
                candidateIdentifierExposed: false,
                singleRecommendationAccepted: false,
                emptyRecommendationAccepted: false,
                nonReadyPlanAccepted: false,
                malformedPlanRejected: false,
                useCasePhase: nil,
                useCaseSelectedCount: 0,
                useCaseCoverageDimensionCount: 0,
                useCaseOpaqueIdentifiersExposed: false,
                useCaseStaleCompletionRejected: false,
                launchArguments: [
                    QALaunchScenario.ownerTruthKnowledgeRecommendationPlanSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: reason
            )
        )
    }

    private static func write(_ result: OwnerTruthKnowledgeRecommendationPlanUIQASmokeResult) {
        do {
            let resultURL = try result.writeToDocuments()
            let status = result.completed ? "completed" : "failed"
            print("[UI_QA] OwnerTruthKnowledgeRecommendationPlanSmoke \(status) result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthKnowledgeRecommendationPlanSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }

    private static func verifyUseCaseVariants(
        accountLease: AccountLease,
        vaultID: OwnerTruthVaultID
    ) -> OwnerTruthKnowledgeRecommendationPlanUIQAUseCaseVariants {
        let client = OwnerTruthKnowledgeRecommendationPlanUIQAClient(vaultID: vaultID)
        let runtime = OwnerTruthKnowledgeRecommendationPlanUIQALeaseRuntime(
            accountLease: accountLease
        )
        let useCase = OwnerTruthKnowledgeRecommendationPlanUseCase(
            accountLease: accountLease,
            client: client,
            accountLeaseRuntime: runtime,
            qaGateEnabled: { true }
        )
        useCase.refresh()
        let reflectedState = String(reflecting: useCase.viewState)
        let opaqueIdentifiersExposed = [
            accountLease.vaultId,
            "candidate-continuity-opaque",
            "candidate-breadth-opaque",
            "continuity-template-opaque",
            "breadth-template-opaque",
            "memory-version-opaque",
            "qa-checkpoint-opaque",
        ].contains { reflectedState.contains($0) }

        let deferredClient = OwnerTruthKnowledgeRecommendationPlanDeferredUIQAClient(vaultID: vaultID)
        let staleRuntime = OwnerTruthKnowledgeRecommendationPlanUIQALeaseRuntime(
            accountLease: accountLease
        )
        let staleUseCase = OwnerTruthKnowledgeRecommendationPlanUseCase(
            accountLease: accountLease,
            client: deferredClient,
            accountLeaseRuntime: staleRuntime,
            qaGateEnabled: { true }
        )
        staleUseCase.refresh()
        staleRuntime.allowCommit = false
        deferredClient.resolve()
        let staleCompletionRejected = staleUseCase.viewState.phase == .unavailable
            && staleUseCase.viewState.notice == .staleAccountLease

        return OwnerTruthKnowledgeRecommendationPlanUIQAUseCaseVariants(
            phase: useCase.viewState.phase,
            selectedCount: useCase.viewState.recommendations.count,
            coverageDimensionCount: useCase.viewState.coverage.count,
            opaqueIdentifiersExposed: opaqueIdentifiersExposed,
            staleCompletionRejected: staleCompletionRejected
        )
    }
}

private final class OwnerTruthKnowledgeRecommendationPlanUIQAClient: OwnerTruthKnowledgeRecommendationPlanClient {
    private let vaultID: OwnerTruthVaultID

    init(vaultID: OwnerTruthVaultID) {
        self.vaultID = vaultID
    }

    func fetchOwnerTruthKnowledgeRecommendationPlan(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthKnowledgeRecommendationPlan, Error>) -> Void
    ) {
        guard vaultID == self.vaultID else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        do {
            completion(.success(try OwnerTruthKnowledgeRecommendationPlan(
                backendJSONObject: Self.fixture(vaultID: vaultID),
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func verifyContractVariants(
        vaultID: OwnerTruthVaultID
    ) -> OwnerTruthKnowledgeRecommendationPlanUIQAContractVariants {
        do {
            var singleResponse = Self.fixture(vaultID: vaultID)
            guard var singleRecommendations = singleResponse["recommendations"] as? [String: Any],
                  let selected = singleRecommendations["selected"] as? [[String: Any]],
                  selected.count == 2 else {
                return .failed
            }
            singleRecommendations["selected"] = [selected[1]]
            singleRecommendations["filtered"] = [] as [[String: Any]]
            singleResponse["recommendations"] = singleRecommendations
            let singlePlan = try OwnerTruthKnowledgeRecommendationPlan(
                backendJSONObject: singleResponse,
                expectedVaultID: vaultID
            )

            var emptyResponse = Self.fixture(vaultID: vaultID)
            guard var emptyRecommendations = emptyResponse["recommendations"] as? [String: Any] else {
                return .failed
            }
            emptyRecommendations["selected"] = [] as [[String: Any]]
            emptyRecommendations["filtered"] = [] as [[String: Any]]
            emptyResponse["recommendations"] = emptyRecommendations
            let emptyPlan = try OwnerTruthKnowledgeRecommendationPlan(
                backendJSONObject: emptyResponse,
                expectedVaultID: vaultID
            )

            var unavailableResponse = Self.fixture(vaultID: vaultID)
            guard var unavailableRecommendations = unavailableResponse["recommendations"] as? [String: Any],
                  var unavailableDimensionRead = unavailableRecommendations["dimensionRead"] as? [String: Any] else {
                return .failed
            }
            unavailableRecommendations["selectionState"] = OwnerTruthKnowledgeRecommendationPlanState.unavailable.rawValue
            unavailableRecommendations["selected"] = [] as [[String: Any]]
            unavailableRecommendations["filtered"] = [] as [[String: Any]]
            unavailableDimensionRead["state"] = OwnerTruthKnowledgeRecommendationPlanState.unavailable.rawValue
            unavailableDimensionRead.removeValue(forKey: "coverage")
            unavailableDimensionRead.removeValue(forKey: "includedMemoryVersionIds")
            unavailableDimensionRead.removeValue(forKey: "excluded")
            unavailableRecommendations["dimensionRead"] = unavailableDimensionRead
            unavailableResponse["recommendations"] = unavailableRecommendations
            let unavailablePlan = try OwnerTruthKnowledgeRecommendationPlan(
                backendJSONObject: unavailableResponse,
                expectedVaultID: vaultID
            )

            var malformedResponse = Self.fixture(vaultID: vaultID)
            guard var malformedRecommendations = malformedResponse["recommendations"] as? [String: Any] else {
                return .failed
            }
            malformedRecommendations["selected"] = [selected[0], selected[0]]
            malformedResponse["recommendations"] = malformedRecommendations
            let malformedRejected: Bool
            do {
                _ = try OwnerTruthKnowledgeRecommendationPlan(
                    backendJSONObject: malformedResponse,
                    expectedVaultID: vaultID
                )
                malformedRejected = false
            } catch {
                malformedRejected = true
            }

            return OwnerTruthKnowledgeRecommendationPlanUIQAContractVariants(
                singleRecommendationAccepted: singlePlan.selected.count == 1
                    && singlePlan.selected.first?.slot == .breadth,
                emptyRecommendationAccepted: emptyPlan.state == .ready && emptyPlan.selected.isEmpty,
                nonReadyPlanAccepted: unavailablePlan.state == .unavailable
                    && unavailablePlan.coverage.isEmpty
                    && unavailablePlan.selected.isEmpty,
                malformedPlanRejected: malformedRejected
            )
        } catch {
            return .failed
        }
    }

    static func fixture(vaultID: OwnerTruthVaultID) -> [String: Any] {
        let policyVersion = "knowledge-dimension-policy-v1"
        let dimensions: [[String: Any]] = [
            ["dimension": "lifeStage", "evidenceCount": 1, "coveredFacetCount": 1, "missingFacetCount": 1],
            ["dimension": "importantPeople", "evidenceCount": 1, "coveredFacetCount": 1, "missingFacetCount": 1],
            ["dimension": "keyDecisions", "evidenceCount": 0, "coveredFacetCount": 0, "missingFacetCount": 3],
            ["dimension": "professionalExperience", "evidenceCount": 0, "coveredFacetCount": 0, "missingFacetCount": 2],
            ["dimension": "values", "evidenceCount": 1, "coveredFacetCount": 1, "missingFacetCount": 1],
            ["dimension": "aspirationsAndBoundaries", "evidenceCount": 0, "coveredFacetCount": 0, "missingFacetCount": 2],
        ]
        return [
            "schemaVersion": OwnerTruthKnowledgeRecommendationPlan.schemaVersion,
            "vaultId": vaultID.rawValue,
            "recommendations": [
                "schemaVersion": OwnerTruthKnowledgeRecommendationPlan.recommendationSchemaVersion,
                "selectionState": OwnerTruthKnowledgeRecommendationPlanState.ready.rawValue,
                "dimensionReadSchemaVersion": OwnerTruthKnowledgeRecommendationPlan.dimensionReadSchemaVersion,
                "dimensionRead": [
                    "schemaVersion": OwnerTruthKnowledgeRecommendationPlan.dimensionReadSchemaVersion,
                    "state": OwnerTruthKnowledgeRecommendationPlanState.ready.rawValue,
                    "vaultId": vaultID.rawValue,
                    "authorityEpoch": 1,
                    // These opaque fields exercise the discard boundary. The
                    // parsed model keeps only count-only coverage below.
                    "checkpoint": "qa-checkpoint-opaque",
                    "includedMemoryVersionIds": ["memory-version-opaque"],
                    "excluded": [["memoryVersionId": "excluded-memory-opaque", "reasonCode": "superseded"]],
                    "coverage": [
                        "schemaVersion": OwnerTruthKnowledgeRecommendationPlan.dimensionProjectionSchemaVersion,
                        "policyVersion": policyVersion,
                        "excludedEvidenceCount": 1,
                        "dimensions": dimensions,
                    ],
                ],
                "selected": [
                    [
                        "candidateId": "candidate-continuity-opaque",
                        "evidenceRefCount": 1,
                        "missingFacet": "experience",
                        "policyVersion": policyVersion,
                        "questionTemplateId": "continuity-template-opaque",
                        "reasonCode": "activeThreadContinuation",
                        "slot": OwnerTruthKnowledgeRecommendationSlot.continuity.rawValue,
                        "targetDimension": OwnerTruthKnowledgeRecommendationDimension.lifeStage.rawValue,
                    ],
                    [
                        "candidateId": "candidate-breadth-opaque",
                        "evidenceRefCount": 1,
                        "missingFacet": "relationshipChange",
                        "policyVersion": policyVersion,
                        "questionTemplateId": "breadth-template-opaque",
                        "reasonCode": "missingDimensionFacet",
                        "slot": OwnerTruthKnowledgeRecommendationSlot.breadth.rawValue,
                        "targetDimension": OwnerTruthKnowledgeRecommendationDimension.importantPeople.rawValue,
                    ],
                ],
                "filtered": [[
                    "candidateId": "candidate-filtered-opaque",
                    "reasonCode": "sameFacetAlreadySelected",
                    "slot": OwnerTruthKnowledgeRecommendationSlot.breadth.rawValue,
                ]],
                "policyVersion": policyVersion,
                "selectionSchemaVersion": OwnerTruthKnowledgeRecommendationPlan.selectionSchemaVersion,
                "candidateSource": "serverPlanned",
                "plannerSchemaVersion": OwnerTruthKnowledgeRecommendationPlan.plannerSchemaVersion,
            ],
        ]
    }
}

private struct OwnerTruthKnowledgeRecommendationPlanUIQAContractVariants {
    let singleRecommendationAccepted: Bool
    let emptyRecommendationAccepted: Bool
    let nonReadyPlanAccepted: Bool
    let malformedPlanRejected: Bool

    static let failed = Self(
        singleRecommendationAccepted: false,
        emptyRecommendationAccepted: false,
        nonReadyPlanAccepted: false,
        malformedPlanRejected: false
    )
}

private final class OwnerTruthKnowledgeRecommendationPlanDeferredUIQAClient: OwnerTruthKnowledgeRecommendationPlanClient {
    private let vaultID: OwnerTruthVaultID
    private var pendingCompletion: ((Result<OwnerTruthKnowledgeRecommendationPlan, Error>) -> Void)?

    init(vaultID: OwnerTruthVaultID) {
        self.vaultID = vaultID
    }

    func fetchOwnerTruthKnowledgeRecommendationPlan(
        vaultID: OwnerTruthVaultID,
        completion: @escaping (Result<OwnerTruthKnowledgeRecommendationPlan, Error>) -> Void
    ) {
        guard vaultID == self.vaultID, pendingCompletion == nil else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        pendingCompletion = completion
    }

    func resolve() {
        guard let completion = pendingCompletion else { return }
        pendingCompletion = nil
        do {
            completion(.success(try OwnerTruthKnowledgeRecommendationPlan(
                backendJSONObject: OwnerTruthKnowledgeRecommendationPlanUIQAClient.fixture(vaultID: vaultID),
                expectedVaultID: vaultID
            )))
        } catch {
            completion(.failure(error))
        }
    }
}

private final class OwnerTruthKnowledgeRecommendationPlanUIQALeaseRuntime: AccountLeaseRuntimePort, @unchecked Sendable {
    private let accountLease: AccountLease
    var allowRequest = true
    var allowCommit = true

    init(accountLease: AccountLease) {
        self.accountLease = accountLease
    }

    func capture(forSubjectId subjectId: String?) -> AccountLease? {
        subjectId == accountLease.subjectId ? accountLease : nil
    }

    func validate(
        _ lease: AccountLease,
        at checkpoint: AccountLeaseCheckpoint
    ) -> AccountLeaseValidationDecision {
        let allowed = lease == accountLease && (checkpoint != .request || allowRequest)
            && (checkpoint != .commit || allowCommit)
        return AccountLeaseValidationDecision(
            checkpoint: checkpoint,
            allowed: allowed,
            reason: allowed ? .allowed : .generationMismatch,
            sessionRotated: !allowed
        )
    }
}

private struct OwnerTruthKnowledgeRecommendationPlanUIQAUseCaseVariants {
    let phase: OwnerTruthKnowledgeRecommendationPlanUseCasePhase
    let selectedCount: Int
    let coverageDimensionCount: Int
    let opaqueIdentifiersExposed: Bool
    let staleCompletionRejected: Bool
}

struct OwnerTruthKnowledgeDimensionConfirmationUIQASmokeResult: Codable {
    static let fileName = "owner-truth-knowledge-dimension-confirmation-uiqa-result.json"

    let completed: Bool
    let qaGateEnabled: Bool
    let createdOutcome: String?
    let replayOutcome: String?
    let confirmedDimension: String?
    let confirmedFacets: [String]
    let authorityEpoch: Int?
    let receiptRetainsOpaqueIdentifiers: Bool
    let boundHashMismatchRejected: Bool
    let malformedReceiptRejected: Bool
    let useCaseCreatedOutcome: String?
    let useCaseReplayOutcome: String?
    let stableRetryCommandID: Bool
    let unavailableActivationRejected: Bool
    let staleCompletionRejected: Bool
    let useCaseStateRetainsOpaqueIdentifiers: Bool
    let launchArguments: [String]
    let failureReason: String?

    func writeToDocuments(fileManager: FileManager = .default) throws -> URL {
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let resultURL = documentsURL.appendingPathComponent(Self.fileName, isDirectory: false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: resultURL, options: [.atomic])
        return resultURL
    }
}

/// This has no product surface. It proves that a QA-only explicit Owner
/// dimension confirmation validates the current-memory binding, accepts an
/// idempotent replay, and drops opaque receipt identifiers before UI state.
enum OwnerTruthKnowledgeDimensionConfirmationUIQASmoke {
    static func run(accountLease: AccountLease) {
        guard let vaultID = OwnerTruthVaultID(accountLease.vaultId) else {
            writeFailure("vaultUnavailable")
            return
        }
        do {
            let command = try OwnerTruthKnowledgeDimensionConfirmationCommand(
                commandID: "qa-dimension-confirm-001",
                memoryVersionID: OwnerTruthRecordID(
                    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000401")!
                ),
                expectedContentHash: String(repeating: "a", count: 64),
                dimension: .keyDecisions,
                coveredFacets: ["reason", "choice"]
            )
            let client = OwnerTruthKnowledgeDimensionConfirmationUIQAClient(vaultID: vaultID)
            client.confirmOwnerTruthKnowledgeDimension(vaultID: vaultID, command: command) { createdResult in
                switch createdResult {
                case .failure:
                    writeFailure("createdReceiptRejected")
                case .success(let createdReceipt):
                    client.confirmOwnerTruthKnowledgeDimension(vaultID: vaultID, command: command) { replayResult in
                        switch replayResult {
                        case .failure:
                            writeFailure("replayReceiptRejected")
                        case .success(let replayReceipt):
                            let variants = client.verifyContractVariants(
                                vaultID: vaultID,
                                command: command
                            )
                            let useCaseVariants = verifyUseCaseVariants(
                                accountLease: accountLease,
                                vaultID: vaultID
                            )
                            let completed = OwnerTruthCandidateReviewQAGate.isEnabled
                                && createdReceipt.outcome == .created
                                && replayReceipt.outcome == .deduplicated
                                && createdReceipt.dimension == .keyDecisions
                                && createdReceipt.coveredFacets == ["choice", "reason"]
                                && createdReceipt.authorityEpoch == 1
                                && !client.receiptRetainsOpaqueIdentifiers(createdReceipt, command: command)
                                && variants.boundHashMismatchRejected
                                && variants.malformedReceiptRejected
                                && useCaseVariants.createdOutcome == .created
                                && useCaseVariants.replayOutcome == .deduplicated
                                && useCaseVariants.stableRetryCommandID
                                && useCaseVariants.unavailableActivationRejected
                                && useCaseVariants.staleCompletionRejected
                                && !useCaseVariants.stateRetainsOpaqueIdentifiers
                            write(
                                OwnerTruthKnowledgeDimensionConfirmationUIQASmokeResult(
                                    completed: completed,
                                    qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                                    createdOutcome: createdReceipt.outcome.rawValue,
                                    replayOutcome: replayReceipt.outcome.rawValue,
                                    confirmedDimension: createdReceipt.dimension.rawValue,
                                    confirmedFacets: createdReceipt.coveredFacets,
                                    authorityEpoch: createdReceipt.authorityEpoch,
                                    receiptRetainsOpaqueIdentifiers: client.receiptRetainsOpaqueIdentifiers(
                                        createdReceipt,
                                        command: command
                                    ),
                                    boundHashMismatchRejected: variants.boundHashMismatchRejected,
                                    malformedReceiptRejected: variants.malformedReceiptRejected,
                                    useCaseCreatedOutcome: useCaseVariants.createdOutcome?.rawValue,
                                    useCaseReplayOutcome: useCaseVariants.replayOutcome?.rawValue,
                                    stableRetryCommandID: useCaseVariants.stableRetryCommandID,
                                    unavailableActivationRejected: useCaseVariants.unavailableActivationRejected,
                                    staleCompletionRejected: useCaseVariants.staleCompletionRejected,
                                    useCaseStateRetainsOpaqueIdentifiers: useCaseVariants.stateRetainsOpaqueIdentifiers,
                                    launchArguments: [
                                        QALaunchScenario.ownerTruthKnowledgeDimensionConfirmationSmoke.rawValue,
                                        OwnerTruthCandidateReviewQAGate.launchArgument,
                                    ],
                                    failureReason: completed ? nil : "confirmationInvariantMismatch"
                                )
                            )
                        }
                    }
                }
            }
        } catch {
            writeFailure("commandRejected")
        }
    }

    static func writeFailure(_ reason: String) {
        write(
            OwnerTruthKnowledgeDimensionConfirmationUIQASmokeResult(
                completed: false,
                qaGateEnabled: OwnerTruthCandidateReviewQAGate.isEnabled,
                createdOutcome: nil,
                replayOutcome: nil,
                confirmedDimension: nil,
                confirmedFacets: [],
                authorityEpoch: nil,
                receiptRetainsOpaqueIdentifiers: false,
                boundHashMismatchRejected: false,
                malformedReceiptRejected: false,
                useCaseCreatedOutcome: nil,
                useCaseReplayOutcome: nil,
                stableRetryCommandID: false,
                unavailableActivationRejected: false,
                staleCompletionRejected: false,
                useCaseStateRetainsOpaqueIdentifiers: false,
                launchArguments: [
                    QALaunchScenario.ownerTruthKnowledgeDimensionConfirmationSmoke.rawValue,
                    OwnerTruthCandidateReviewQAGate.launchArgument,
                ],
                failureReason: reason
            )
        )
    }

    private static func write(_ result: OwnerTruthKnowledgeDimensionConfirmationUIQASmokeResult) {
        do {
            let resultURL = try result.writeToDocuments()
            let status = result.completed ? "completed" : "failed"
            print("[UI_QA] OwnerTruthKnowledgeDimensionConfirmationSmoke \(status) result=\(resultURL.path)")
        } catch {
            print("[UI_QA] OwnerTruthKnowledgeDimensionConfirmationSmoke failed reason=resultWrite error=\(error.localizedDescription)")
        }
    }

    private static func verifyUseCaseVariants(
        accountLease: AccountLease,
        vaultID: OwnerTruthVaultID
    ) -> OwnerTruthKnowledgeDimensionConfirmationUIQAUseCaseVariants {
        let activation = OwnerTruthCandidateMemoryActivation(
            outcome: .created,
            memoryID: OwnerTruthRecordID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000403")!),
            memoryVersionID: OwnerTruthRecordID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000401")!),
            contentHash: String(repeating: "a", count: 64)
        )
        let client = OwnerTruthKnowledgeDimensionConfirmationUIQAClient(vaultID: vaultID)
        let runtime = OwnerTruthKnowledgeDimensionConfirmationUIQALeaseRuntime(
            accountLease: accountLease
        )
        let useCase = OwnerTruthKnowledgeDimensionConfirmationUseCase(
            accountLease: accountLease,
            client: client,
            accountLeaseRuntime: runtime,
            qaGateEnabled: { true },
            commandIDFactory: { "owner-truth-dimension-qa-001" }
        )
        useCase.confirm(
            memoryActivation: activation,
            dimension: .keyDecisions,
            coveredFacets: ["reason", "choice"]
        )
        let createdOutcome = useCase.viewState.latestReceipt?.outcome
        useCase.confirm(
            memoryActivation: activation,
            dimension: .keyDecisions,
            coveredFacets: ["choice", "reason"]
        )
        let replayOutcome = useCase.viewState.latestReceipt?.outcome
        let stableRetryCommandID = client.receivedCommandIDs.count == 2
            && Set(client.receivedCommandIDs).count == 1

        let requestCountBeforeUnavailableActivation = client.receivedCommandIDs.count
        useCase.confirm(
            memoryActivation: OwnerTruthCandidateMemoryActivation(
                outcome: .notApplicable,
                memoryID: nil,
                memoryVersionID: nil,
                contentHash: nil
            ),
            dimension: .keyDecisions,
            coveredFacets: ["choice"]
        )
        let unavailableActivationRejected = useCase.viewState.phase == .failed
            && useCase.viewState.notice == .memoryActivationUnavailable
            && client.receivedCommandIDs.count == requestCountBeforeUnavailableActivation

        let deferredClient = OwnerTruthKnowledgeDimensionConfirmationDeferredUIQAClient(vaultID: vaultID)
        let staleRuntime = OwnerTruthKnowledgeDimensionConfirmationUIQALeaseRuntime(
            accountLease: accountLease
        )
        let staleUseCase = OwnerTruthKnowledgeDimensionConfirmationUseCase(
            accountLease: accountLease,
            client: deferredClient,
            accountLeaseRuntime: staleRuntime,
            qaGateEnabled: { true },
            commandIDFactory: { "owner-truth-dimension-qa-002" }
        )
        staleUseCase.confirm(
            memoryActivation: activation,
            dimension: .keyDecisions,
            coveredFacets: ["choice"]
        )
        staleRuntime.allowCommit = false
        deferredClient.resolve(outcome: .created)
        let staleCompletionRejected = staleUseCase.viewState.phase == .unavailable
            && staleUseCase.viewState.notice == .staleAccountLease

        let reflectedState = String(reflecting: useCase.viewState)
        let stateRetainsOpaqueIdentifiers = reflectedState.contains(activation.memoryVersionID!.rawValue.uuidString)
            || reflectedState.contains(activation.contentHash!)

        return OwnerTruthKnowledgeDimensionConfirmationUIQAUseCaseVariants(
            createdOutcome: createdOutcome,
            replayOutcome: replayOutcome,
            stableRetryCommandID: stableRetryCommandID,
            unavailableActivationRejected: unavailableActivationRejected,
            staleCompletionRejected: staleCompletionRejected,
            stateRetainsOpaqueIdentifiers: stateRetainsOpaqueIdentifiers
        )
    }
}

private final class OwnerTruthKnowledgeDimensionConfirmationUIQAClient: OwnerTruthKnowledgeDimensionConfirmationClient {
    private let vaultID: OwnerTruthVaultID
    private var completedCommandIDs: Set<String> = []
    private(set) var receivedCommandIDs: [String] = []

    init(vaultID: OwnerTruthVaultID) {
        self.vaultID = vaultID
    }

    func confirmOwnerTruthKnowledgeDimension(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthKnowledgeDimensionConfirmationCommand,
        completion: @escaping (Result<OwnerTruthKnowledgeDimensionConfirmationReceipt, Error>) -> Void
    ) {
        guard vaultID == self.vaultID else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        receivedCommandIDs.append(command.commandID)
        let outcome: OwnerTruthKnowledgeDimensionConfirmationOutcome = completedCommandIDs.insert(command.commandID)
            .inserted ? .created : .deduplicated
        do {
            completion(.success(try OwnerTruthKnowledgeDimensionConfirmationReceipt(
                backendJSONObject: Self.fixture(command: command, outcome: outcome),
                expectedCommand: command
            )))
        } catch {
            completion(.failure(error))
        }
    }

    func verifyContractVariants(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthKnowledgeDimensionConfirmationCommand
    ) -> OwnerTruthKnowledgeDimensionConfirmationUIQAContractVariants {
        guard vaultID == self.vaultID else { return .failed }
        var hashMismatch = Self.fixture(command: command, outcome: .created)
        guard var hashMismatchConfirmation = hashMismatch["confirmation"] as? [String: Any] else {
            return .failed
        }
        hashMismatchConfirmation["boundContentHash"] = String(repeating: "b", count: 64)
        hashMismatch["confirmation"] = hashMismatchConfirmation
        let boundHashMismatchRejected: Bool
        do {
            _ = try OwnerTruthKnowledgeDimensionConfirmationReceipt(
                backendJSONObject: hashMismatch,
                expectedCommand: command
            )
            boundHashMismatchRejected = false
        } catch {
            boundHashMismatchRejected = true
        }

        var malformedReceipt = Self.fixture(command: command, outcome: .created)
        guard var malformedConfirmation = malformedReceipt["confirmation"] as? [String: Any] else {
            return .failed
        }
        malformedConfirmation["coveredFacets"] = ["choice", "choice"]
        malformedReceipt["confirmation"] = malformedConfirmation
        let malformedReceiptRejected: Bool
        do {
            _ = try OwnerTruthKnowledgeDimensionConfirmationReceipt(
                backendJSONObject: malformedReceipt,
                expectedCommand: command
            )
            malformedReceiptRejected = false
        } catch {
            malformedReceiptRejected = true
        }

        return OwnerTruthKnowledgeDimensionConfirmationUIQAContractVariants(
            boundHashMismatchRejected: boundHashMismatchRejected,
            malformedReceiptRejected: malformedReceiptRejected
        )
    }

    func receiptRetainsOpaqueIdentifiers(
        _ receipt: OwnerTruthKnowledgeDimensionConfirmationReceipt,
        command: OwnerTruthKnowledgeDimensionConfirmationCommand
    ) -> Bool {
        let reflected = String(reflecting: receipt)
        return reflected.contains(command.memoryVersionID.rawValue.uuidString)
            || reflected.contains(command.expectedContentHash)
            || reflected.contains("00000000-0000-0000-0000-000000000402")
    }

    static func fixture(
        command: OwnerTruthKnowledgeDimensionConfirmationCommand,
        outcome: OwnerTruthKnowledgeDimensionConfirmationOutcome
    ) -> [String: Any] {
        [
            "schemaVersion": OwnerTruthKnowledgeDimensionConfirmationReceipt.responseSchemaVersion,
            "status": outcome.rawValue,
            "confirmation": [
                "schemaVersion": OwnerTruthKnowledgeDimensionConfirmationReceipt.confirmationSchemaVersion,
                "status": outcome.rawValue,
                "confirmationId": "00000000-0000-0000-0000-000000000402",
                "memoryId": "00000000-0000-0000-0000-000000000403",
                "memoryVersionId": command.memoryVersionID.rawValue.uuidString,
                "boundContentHash": command.expectedContentHash,
                "dimension": command.dimension.rawValue,
                "coveredFacets": command.coveredFacets,
                "authorityEpoch": 1,
            ],
        ]
    }
}

private final class OwnerTruthKnowledgeDimensionConfirmationDeferredUIQAClient: OwnerTruthKnowledgeDimensionConfirmationClient {
    private let vaultID: OwnerTruthVaultID
    private var pendingCommand: OwnerTruthKnowledgeDimensionConfirmationCommand?
    private var pendingCompletion: ((Result<OwnerTruthKnowledgeDimensionConfirmationReceipt, Error>) -> Void)?

    init(vaultID: OwnerTruthVaultID) {
        self.vaultID = vaultID
    }

    func confirmOwnerTruthKnowledgeDimension(
        vaultID: OwnerTruthVaultID,
        command: OwnerTruthKnowledgeDimensionConfirmationCommand,
        completion: @escaping (Result<OwnerTruthKnowledgeDimensionConfirmationReceipt, Error>) -> Void
    ) {
        guard vaultID == self.vaultID, pendingCompletion == nil else {
            completion(.failure(InterviewNaturalInputUIQAClientError.invalidRequest))
            return
        }
        pendingCommand = command
        pendingCompletion = completion
    }

    func resolve(outcome: OwnerTruthKnowledgeDimensionConfirmationOutcome) {
        guard let command = pendingCommand,
              let completion = pendingCompletion else {
            return
        }
        pendingCommand = nil
        pendingCompletion = nil
        do {
            completion(.success(try OwnerTruthKnowledgeDimensionConfirmationReceipt(
                backendJSONObject: OwnerTruthKnowledgeDimensionConfirmationUIQAClient.fixture(
                    command: command,
                    outcome: outcome
                ),
                expectedCommand: command
            )))
        } catch {
            completion(.failure(error))
        }
    }
}

private final class OwnerTruthKnowledgeDimensionConfirmationUIQALeaseRuntime: AccountLeaseRuntimePort, @unchecked Sendable {
    private let accountLease: AccountLease
    var allowRequest = true
    var allowCommit = true

    init(accountLease: AccountLease) {
        self.accountLease = accountLease
    }

    func capture(forSubjectId subjectId: String?) -> AccountLease? {
        subjectId == accountLease.subjectId ? accountLease : nil
    }

    func validate(
        _ lease: AccountLease,
        at checkpoint: AccountLeaseCheckpoint
    ) -> AccountLeaseValidationDecision {
        let allowed = lease == accountLease && (checkpoint != .request || allowRequest)
            && (checkpoint != .commit || allowCommit)
        return AccountLeaseValidationDecision(
            checkpoint: checkpoint,
            allowed: allowed,
            reason: allowed ? .allowed : .generationMismatch,
            sessionRotated: !allowed
        )
    }
}

private struct OwnerTruthKnowledgeDimensionConfirmationUIQAContractVariants {
    let boundHashMismatchRejected: Bool
    let malformedReceiptRejected: Bool

    static let failed = Self(
        boundHashMismatchRejected: false,
        malformedReceiptRejected: false
    )
}

private struct OwnerTruthKnowledgeDimensionConfirmationUIQAUseCaseVariants {
    let createdOutcome: OwnerTruthKnowledgeDimensionConfirmationOutcome?
    let replayOutcome: OwnerTruthKnowledgeDimensionConfirmationOutcome?
    let stableRetryCommandID: Bool
    let unavailableActivationRejected: Bool
    let staleCompletionRejected: Bool
    let stateRetainsOpaqueIdentifiers: Bool
}

#endif

/// Editing is local page state. The only persisted business states remain
/// pending/accepted/rejected; the submitted proposal is frozen to what was shown.
final class OwnerTruthLiveThemeDetailViewController: UIViewController, UITextViewDelegate {
    private var theme: OwnerTruthLiveTheme
    private var reviewButtons: [String: UIButton] = [:]
    private let lease: AccountLease
    private let client: OwnerTruthLiveThemeClient
    private let runtime: AccountLeaseRuntimePort
    private let pending: OwnerTruthCandidateReviewPendingResultStoring
    private let drafts: OwnerTruthCandidateEditDraftStore
    private var draft: OwnerTruthCandidateEditDraftStore.Draft?
    private var fields: [String: UITextView] = [:]
    private let stack = UIStackView()
    private let notice = UILabel()
    private let editButton = UIButton(type: .system)
    private let confirmButton = UIButton(type: .system)
    private let rejectButton = UIButton(type: .system)
    private var editingFields = false
    private var busy = false
    private var retiredAfterCredentialRotation = false
    private var previewGeneration: UInt64 = 0
    private var previewAwaitingResponse = false
    private var presentedCommandID: String?
    private var unresolved = false
    private var staleDraft = false
    private var draftNotSaved = false
    var onCompleted: (() -> Void)?
    var onVerifiedCompletion: ((OwnerTruthMemoryChangeSetGroupPendingResultRecord,
        OwnerTruthMemoryChangeSetGroupCommitResult) -> Void)?
    init(theme: OwnerTruthLiveTheme, lease: AccountLease, client: OwnerTruthLiveThemeClient,
         runtime: AccountLeaseRuntimePort, pending: OwnerTruthCandidateReviewPendingResultStoring,
         drafts: OwnerTruthCandidateEditDraftStore = .shared) {
        self.theme = theme; self.lease = lease; self.client = client; self.runtime = runtime
        self.pending = pending; self.drafts = drafts
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func viewDidLoad() {
        super.viewDidLoad(); title = "待确认记忆"; view.backgroundColor = DJDesignTokens.Color.background
        view.tintColor = DJDesignTokens.Color.accentDeep
        let scroll = UIScrollView(); scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll); stack.axis = .vertical; stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false; scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor), scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -30),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40)])
        addLabel(theme.title, font: .preferredFont(forTextStyle: .title2))
        if let time = OwnerTruthMemoryDisplay.timestamp(theme.sourceCreatedAt, prefix: "记录于") {
            addLabel(time, font: .preferredFont(forTextStyle: .footnote))
        }
        addLabel(theme.summary, font: .preferredFont(forTextStyle: .body))
        if theme.linkedTopicID != nil { addLabel("这是对已处理记忆的补充或更正，确认前不会修改原记忆。", font: .preferredFont(forTextStyle: .footnote)) }
        notice.numberOfLines = 0; notice.font = .preferredFont(forTextStyle: .footnote); stack.addArrangedSubview(notice)
        editButton.accessibilityIdentifier = "live-theme-edit"
        confirmButton.accessibilityIdentifier = "live-theme-confirm"
        editButton.setTitle("查看与编辑内容", for: .normal); editButton.addTarget(self, action: #selector(toggleEdit), for: .touchUpInside)
        stack.addArrangedSubview(editButton)
        var restored: [String: String] = [:]
        do {
            draft = try drafts.load(candidateID: theme.binding.topicId, for: lease)
            if let draft {
                staleDraft = draft.baseProposalVersion != theme.binding.version || draft.baseContentHash != theme.binding.proposalHash
                restored = try JSONDecoder().decode([String: String].self, from: Data(draft.primaryValue.utf8))
                if staleDraft {
                    notice.text = "这条记忆有新补充。你的旧编辑已保留，需核对新内容后再确认。"
                    addLabel("已保留的旧编辑：\n" + restored.sorted(by: { $0.key < $1.key }).map(\.value).joined(separator: "\n"), font: .preferredFont(forTextStyle: .body))
                    let reset = UIButton(type: .system); reset.setTitle("核对后使用新版本", for: .normal)
                    reset.addTarget(self, action: #selector(useNewVersion), for: .touchUpInside); stack.addArrangedSubview(reset)
                    let merge = UIButton(type: .system); merge.setTitle("保留我的编辑，合并新补充", for: .normal)
                    merge.accessibilityIdentifier = "live-theme-merge-draft"
                    merge.addTarget(self, action: #selector(mergeOldEdits), for: .touchUpInside); stack.addArrangedSubview(merge)
                    restored = [:]
                } else { editingFields = true; notice.text = "已恢复上次编辑，尚未确认。" }
            }
        } catch { staleDraft = true; notice.text = "编辑草稿无法读取，已保留原文件；暂不能提交。" }
        for member in theme.members {
            if let original = member.evidenceText, original != member.statement || member.requiresIndividualReview {
                addLabel("原话：\(original)\n整理：\(member.statement)", font: .preferredFont(forTextStyle: .body))
            }
            if member.requiresIndividualReview {
                let button = UIButton(type: .system)
                button.setTitle("请核对这条差异", for: .normal)
                button.setTitle("已逐条核对", for: .selected)
                button.setImage(UIImage(systemName: "square"), for: .normal)
                button.setImage(UIImage(systemName: "checkmark.square.fill"), for: .selected)
                button.accessibilityIdentifier = "live-evidence-review-\(member.atomID)"
                button.addAction(UIAction { [weak self, weak button] _ in
                    guard let self, let button, !self.busy, !self.staleDraft,
                          member.evidenceText != nil, self.runtime.validate(self.lease, at: .ui).allowed else { return }
                    button.isSelected.toggle()
                    self.theme.reviewedAtoms[member.atomID] = button.isSelected ? member.proposalHash : nil
                    self.previewGeneration &+= 1
                }, for: .touchUpInside)
                stack.addArrangedSubview(button)
                reviewButtons[member.atomID] = button
            }
            let field = UITextView(); field.font = .preferredFont(forTextStyle: .body); field.isScrollEnabled = false
            field.text = restored[member.atomID] ?? member.statement; field.delegate = self
            field.backgroundColor = DJDesignTokens.Color.surface; field.textColor = DJDesignTokens.Color.textPrimary; field.layer.cornerRadius = 8
            field.accessibilityIdentifier = "live-theme-fact-\(member.atomID)"
            field.isHidden = !editingFields; field.heightAnchor.constraint(greaterThanOrEqualToConstant: 64).isActive = true
            fields[member.atomID] = field; stack.addArrangedSubview(field)
        }
        confirmButton.setTitle("预览并确认", for: .normal); confirmButton.addTarget(self, action: #selector(previewAccept), for: .touchUpInside)
        rejectButton.setTitle("不保存这条记忆", for: .normal); rejectButton.addTarget(self, action: #selector(previewReject), for: .touchUpInside)
        stack.addArrangedSubview(confirmButton); stack.addArrangedSubview(rejectButton)
        do { unresolved = !(try pending.groupRecords(subjectID: lease.subjectId, vaultID: lease.vaultId)).isEmpty }
        catch { unresolved = true }
        if unresolved { notice.text = "上次确认结果尚未核实，请返回列表核实后继续。" }
        if OwnerTruthLiveReviewCoverageGate.isEnabled {
            NotificationCenter.default.addObserver(self, selector: #selector(retireUnsentPreview), name: UIApplication.willResignActiveNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(retireUnsentPreview), name: .djAccountLifecycleWillTeardown, object: nil)
        }
        if theme.members.contains(where: { $0.evidenceText != nil }) {
            for name in [Notification.Name.djAccountLifecycleWillTeardown, .djRecoveryAuthorityEpochDidChange, .djUserDidLogout] {
                NotificationCenter.default.addObserver(self, selector: #selector(concealEvidence), name: name, object: nil)
            }
        }
        updateControls()
    }
    @objc private func concealEvidence() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.concealEvidence() }
            return
        }
        retiredAfterCredentialRotation = true
        theme.reviewedAtoms.removeAll()
        retireUnsentPreview()
        view.endEditing(true)
        stack.isHidden = true
        title = "请返回重新核对"
        updateControls()
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Presenting the owner sheet is not a navigation exit. Only retire an
        // unsubmitted preview when this detail actually leaves its container.
        if isMovingFromParent || isBeingDismissed || navigationController?.isBeingDismissed == true {
            retireUnsentPreview()
        }
    }
    private func previewAuthorityIsCurrent() -> Bool {
        // A read-only snapshot check avoids recording a validation on every display refresh.
        runtime.capture(forSubjectId: lease.subjectId) == lease && UIApplication.shared.applicationState == .active
    }
    @objc private func retireUnsentPreview() {
        guard OwnerTruthLiveReviewCoverageGate.isEnabled else { return }
        previewGeneration &+= 1
        guard previewAwaitingResponse || presentedCommandID != nil else { return }
        previewAwaitingResponse = false; presentedCommandID = nil; busy = false
        if let review = (presentedViewController as? UINavigationController)?.topViewController as? OwnerTruthLiveOwnerReviewViewController { review.retireSensitivePreview() }
        notice.text = "本次核对已暂停，请返回后重新预览。你的编辑仍保留。"
        updateControls()
    }
    deinit { NotificationCenter.default.removeObserver(self) }
    private func addLabel(_ text: String, font: UIFont) {
        let label = UILabel(); label.text = text; label.numberOfLines = 0; label.font = font; label.textColor = DJDesignTokens.Color.textPrimary; stack.addArrangedSubview(label)
    }
    private func updateControls() {
        let allowed = runtime.validate(lease, at: .commit).allowed && !busy && !unresolved && !staleDraft && !retiredAfterCredentialRotation
        confirmButton.isEnabled = allowed && !draftNotSaved; rejectButton.isEnabled = allowed && !draftNotSaved; editButton.isEnabled = allowed
        fields.values.forEach { $0.isEditable = allowed }
        reviewButtons.values.forEach { $0.isEnabled = allowed }
    }
    @objc private func toggleEdit() {
        editingFields.toggle(); fields.values.forEach { $0.isHidden = !editingFields }
    }
    @objc private func useNewVersion() {
        guard !busy, let old = draft,
              !OwnerTruthLiveConfirmationGate.isEnabled || (!unresolved && runtime.validate(lease, at: .commit).allowed) else { return }
        let alert = UIAlertController(title: "使用新版本", message: "旧编辑不会自动覆盖新补充。确认后清除旧编辑草稿，你可以重新编辑上面展示的新版本。", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "继续核对", style: .cancel))
        alert.addAction(UIAlertAction(title: "使用新版本", style: .destructive) { [weak self] _ in
            guard let self, self.runtime.validate(self.lease, at: .commit).allowed,
                      !OwnerTruthLiveConfirmationGate.isEnabled || !self.unresolved else { return }
            do {
                try self.drafts.discard(candidateID: self.theme.binding.topicId, expectedEditRevision: old.editRevision, for: self.lease)
                self.draft = nil; self.staleDraft = false; self.notice.text = "请核对新版本后确认。"; self.updateControls()
            } catch { self.notice.text = "草稿已发生变化，请重新打开。" }
        }); present(alert, animated: true)
    }
    @objc private func mergeOldEdits() {
        guard staleDraft, !busy, let old = draft,
              !OwnerTruthLiveConfirmationGate.isEnabled || (!unresolved && runtime.validate(lease, at: .commit).allowed) else { return }
        do {
            let values = try JSONDecoder().decode([String: String].self, from: Data(old.primaryValue.utf8))
            let currentIDs = Set(theme.members.map(\.atomID))
            // A removed/replaced fact has no safe automatic destination. Keep
            // the full draft and ask the owner to copy edits after comparison.
            guard Set(values.keys).isSubset(of: currentIDs) else {
                notice.text = "部分旧内容已被更正，无法自动合并。旧编辑仍显示在上方，请核对后使用新版本并手动填写。"; return
            }
            let message = "以下修改将保留，其余内容采用新补充。请核对后再预览确认：\n" + values.sorted(by: { $0.key < $1.key }).map(\.value).joined(separator: "\n")
            let alert = UIAlertController(title: "合并编辑与新补充", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "继续核对", style: .cancel))
            alert.addAction(UIAlertAction(title: "合并到编辑草稿", style: .default) { [weak self] _ in
                guard let self, self.runtime.validate(self.lease, at: .commit).allowed,
                      !OwnerTruthLiveConfirmationGate.isEnabled || !self.unresolved else { return }
                do {
                    self.draft = try self.drafts.mergeOntoProposal(candidateID: self.theme.binding.topicId,
                        baseProposalVersion: self.theme.binding.version, baseContentHash: self.theme.binding.proposalHash,
                        primaryValue: old.primaryValue, expectedEditRevision: old.editRevision, for: self.lease)
                    for (id,value) in values { self.fields[id]?.text = value }
                    self.staleDraft = false; self.editingFields = true; self.fields.values.forEach { $0.isHidden = false }
                    self.notice.text = "编辑与新补充已合并保存，尚未确认。"; self.updateControls()
                } catch { self.notice.text = "未能合并保存，原编辑仍保留。请重新打开后核对。" }
            }); present(alert, animated: true)
        } catch { notice.text = "旧编辑无法读取，未作修改。" }
    }
    private func editedValues() -> [String: String] {
        Dictionary(uniqueKeysWithValues: theme.members.compactMap { member in
            let value = fields[member.atomID]?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? member.statement
            return value == member.statement ? nil : (member.atomID, value)
        })
    }
    func textViewDidChange(_ textView: UITextView) {
        guard !staleDraft, !busy, runtime.validate(lease, at: .commit).allowed,
              !OwnerTruthLiveConfirmationGate.isEnabled || !unresolved else { return }
        previewGeneration &+= 1
        guard textView.markedTextRange == nil else { draftNotSaved = true; updateControls(); return }
        do {
            let edits = editedValues()
            guard edits.values.allSatisfy({ $0.count <= 4_000 }) else {
                draftNotSaved = true; notice.text = "每条最多 4000 字，请缩短后再保存。"; updateControls(); return
            }
            let data = try JSONEncoder().encode(edits)
            draft = try drafts.save(candidateID: theme.binding.topicId, baseProposalVersion: theme.binding.version,
                baseContentHash: theme.binding.proposalHash, primaryValue: String(decoding: data, as: UTF8.self),
                facetValues: [:], expectedEditRevision: draft?.editRevision ?? 0, for: lease)
            draftNotSaved = false
            updateControls()
            notice.text = "编辑已保存，尚未确认。"
        } catch { draftNotSaved = true; notice.text = "编辑未保存，请缩短内容或稍后重试。上次成功保存的草稿仍保留。"; updateControls() }
    }
    @objc private func previewAccept() { preview(rejecting: false) }
    @objc private func previewReject() { preview(rejecting: true) }
    private func preview(rejecting: Bool) {
        guard !busy, !unresolved, !staleDraft, !draftNotSaved, !retiredAfterCredentialRotation, runtime.validate(lease, at: .request).allowed else { return }
        if OwnerTruthLiveReviewCoverageGate.isEnabled, !previewAuthorityIsCurrent() {
            notice.text = "当前核对身份或页面状态已变化，请返回后重新打开。"; return
        }
        previewGeneration &+= 1
        let generation = previewGeneration
        let edits = rejecting ? [:] : editedValues()
        if !rejecting, theme.members.contains(where: {
            $0.requiresIndividualReview && edits[$0.atomID] == nil && theme.reviewedAtoms[$0.atomID] != $0.proposalHash
        }) {
            notice.text = "请先逐条核对标出的差异，或修改整理内容。"
            return
        }
        guard edits.values.allSatisfy({ !$0.isEmpty && $0.count <= 4000 }) else { notice.text = "编辑内容不能为空或超过 4000 字。"; return }
        let commandID = UUID().uuidString.lowercased()
        previewAwaitingResponse = true
        busy = true; updateControls(); notice.text = "正在核对最新版本…"
        client.previewOwnerTruthLiveTheme(lease: lease, theme: theme, commandID: commandID, edits: edits, rejecting: rejecting) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.runtime.validate(self.lease, at: .commit).allowed else { return }
                if OwnerTruthLiveReviewCoverageGate.isEnabled,
                   (generation != self.previewGeneration || !self.previewAuthorityIsCurrent()
                    || self.viewIfLoaded?.window == nil || self.navigationController?.topViewController !== self) {
                    if generation == self.previewGeneration { self.retireUnsentPreview() }
                    return
                }
                self.previewAwaitingResponse = false
                switch result {
                case .failure(let error):
                    if case DreamJourneyBackendClient.ClientError.backendError(let status?, _) = error,
                       [403, 404, 409].contains(status), self.theme.members.contains(where: { $0.evidenceText != nil }) {
                        self.concealEvidence()
                        return
                    }
                    self.busy = false; self.notice.text = "暂不能确认。内容可能已有更新，请返回刷新；你的编辑仍保留。"; self.updateControls()
                case .success(let proposal):
                    guard proposal.reviewability == .reviewable,
                          !OwnerTruthLiveConfirmationGate.isEnabled || OwnerTruthLiveConfirmationContract.previewMatches(
                            proposal, theme: self.theme, edits: edits, rejecting: rejecting) else {
                        self.busy = false; self.notice.text = "确认信息不完整，暂不能提交。"; self.updateControls(); return
                    }
                    if OwnerTruthLiveReviewCoverageGate.isEnabled {
                        guard let material = proposal.ownerReviewMaterial else {
                            self.busy = false; self.notice.text = "无法核对本次确认范围，请返回后重新打开。"; self.updateControls(); return
                        }
                        let local = OwnerTruthLiveLocalReviewGate.isEnabled
                            ? OwnerTruthInterviewLiveTurnOutboxStore.shared.localRecognitionReview(for: self.lease, material: material)
                            : nil
                        if let local, !local.canReject && !local.canSave {
                            self.busy = false
                            self.notice.text = "暂时无法核对本机记录，请稍后重新预览。你的编辑仍保留。"
                            self.updateControls()
                            return
                        }
                        self.presentedCommandID = commandID
                        let review = OwnerTruthLiveOwnerReviewViewController(
                            originalText: Self.confirmationText(theme: self.theme, edits: edits, proposal: proposal),
                            material: material, rejecting: rejecting, localReview: local,
                            canRead: { [weak self] in guard let self else { return false }; return generation == self.previewGeneration && self.previewAuthorityIsCurrent() },
                            cancel: { [weak self] in
                                guard let self, self.consumePreview(commandID) else { return }
                                self.busy = false; self.updateControls()
                            }, choose: { [weak self] in
                                self?.submit(commandID: commandID, edits: edits, rejecting: rejecting,
                                             proposal: proposal, localReview: local)
                            }, rejectInstead: { [weak self] in
                                guard let self, self.consumePreview(commandID) else { return }
                                self.busy = false; self.updateControls(); self.preview(rejecting: true)
                            })
                        let navigation = UINavigationController(rootViewController: review)
                        navigation.isModalInPresentation = true
                        self.present(navigation, animated: true)
                        return
                    }
                    let body = rejecting ? "这条待确认记忆将移出列表。" : Self.confirmationText(theme: self.theme, edits: edits, proposal: proposal)
                    let alert = UIAlertController(title: rejecting ? "不保存这条记忆？" : "确认保存以下内容？", message: body, preferredStyle: .alert)
                    if OwnerTruthLiveConfirmationGate.isEnabled { self.presentedCommandID = commandID }
                    alert.addAction(UIAlertAction(title: "返回编辑", style: .cancel) { [weak self] _ in
                        guard let self, self.consumePreview(commandID) else { return }
                        self.busy = false
                        self.updateControls()
                    })
                    alert.addAction(UIAlertAction(title: rejecting ? "不保存" : "确认保存", style: rejecting ? .destructive : .default) { [weak self] _ in
                        self?.submit(commandID: commandID, edits: edits, rejecting: rejecting, proposal: proposal)
                    }); self.present(alert, animated: true)
                }
            }
        }
    }
    static func confirmationText(theme: OwnerTruthLiveTheme, edits: [String: String], proposal: OwnerTruthMemoryChangeSetGroupProposal) -> String {
        let statements = theme.members.map { edits[$0.atomID] ?? $0.statement }
        let changes = proposal.members.flatMap { member in
            member.proposedChangeSet.operations.flatMap { operation -> [String] in
                var lines: [String] = []
                if let before = operation.factDiff.before?.ownerTruthFactPreviewText {
                    lines.append("原有内容：" + before)
                }
                if let after = operation.factDiff.after?.ownerTruthFactPreviewText,
                   operation.recognizedKind != .add || !statements.contains(after) {
                    lines.append("确认后：" + after)
                }
                lines += operation.factDiff.changedFields.flatMap(ownerTruthStructuredFieldDiffTexts)
                return lines
            }
        }
        return (statements + changes).joined(separator: "\n\n")
    }

    // UIKit delivers both actions on the main thread. Only the displayed preview may decide once.
    private func consumePreview(_ commandID: String) -> Bool {
        guard OwnerTruthLiveConfirmationGate.isEnabled else { return true }
        guard presentedCommandID == commandID else { return false }
        presentedCommandID = nil
        return true
    }

    private enum VerifiedDraftCleanup { case cleared, newerEditRetained, differentEditRetained, unverified }

    private static func cleanupVerifiedDraft(_ reviewed: OwnerTruthCandidateEditDraftStore.Draft?,
        store: OwnerTruthCandidateEditDraftStore, topicID: String, lease: AccountLease) -> VerifiedDraftCleanup {
        let reviewedRevision = reviewed?.editRevision ?? 0
        do {
            if let reviewed {
                try store.discardReviewedLiveDraft(reviewed, for: lease)
            }
            if let remaining = try store.load(candidateID: topicID, for: lease) {
                if remaining.editRevision > reviewedRevision { return .newerEditRetained }
                return remaining != reviewed ? .differentEditRetained : .unverified
            }
            return .cleared
        } catch {
            // A CAS conflict can prove that a newer, readable edit remains.
            // An IO error never proves what text is still available on disk.
            if case .staleEdit? = error as? OwnerTruthCandidateEditDraftStore.StoreError,
               let remaining = try? store.load(candidateID: topicID, for: lease) {
                if remaining.editRevision > reviewedRevision { return .newerEditRetained }
                if remaining != reviewed { return .differentEditRetained }
            }
            return .unverified
        }
    }

    private func canFinishVerifiedConfirmation() -> Bool {
        let validation = runtime.validate(lease, at: .commit)
        return validation.allowed && !validation.sessionRotated
    }

    private func submit(commandID: String, edits: [String: String], rejecting: Bool,
                        proposal: OwnerTruthMemoryChangeSetGroupProposal,
                        localReview: OwnerTruthLocalRecognitionReview? = nil) {
        guard consumePreview(commandID) else { return }
        guard runtime.validate(lease, at: .request).allowed, let vault = OwnerTruthVaultID(lease.vaultId) else { busy = false; updateControls(); return }
        if OwnerTruthLiveReviewCoverageGate.isEnabled,
           (!previewAuthorityIsCurrent() || proposal.ownerReviewMaterial?.permits(commandID: commandID, rejecting: rejecting) != true) {
            busy = false; notice.text = "本次核对未允许这项操作，请重新选择。"; updateControls(); return
        }
        let reviewedDraft = draft
        guard !draftNotSaved, (rejecting || edits == editedValues()),
              (try? drafts.load(candidateID: theme.binding.topicId, for: lease)) == reviewedDraft else {
            busy = false; notice.text = "编辑已变化，请重新预览。"; updateControls(); return
        }
        let record = OwnerTruthMemoryChangeSetGroupPendingResultRecord(accountLease: lease,
            vaultID: vault, commandID: commandID, proposal: proposal)
        do {
            if OwnerTruthLiveConfirmationGate.isEnabled {
                guard OwnerTruthLiveConfirmationContract.previewMatches(proposal, theme: theme, edits: edits, rejecting: rejecting) else {
                    busy = false; notice.text = "确认信息与本次选择不一致，请重新预览。"; updateControls(); return
                }
                // The owner may have left this sheet open while a later recognition arrived.
                // Recheck after dismissal, before reserving a command or exposing a write.
                if OwnerTruthLiveLocalReviewGate.isEnabled {
                    guard let localReview, let material = proposal.ownerReviewMaterial,
                          rejecting ? localReview.canReject : localReview.canSave,
                          localReview == OwnerTruthInterviewLiveTurnOutboxStore.shared.localRecognitionReview(
                              for: lease, material: material), previewAuthorityIsCurrent() else {
                        busy = false
                        notice.text = "本机识别记录有变化，这次选择未提交。请重新预览后再决定。"
                        updateControls()
                        return
                    }
                }
                try OwnerTruthLiveConfirmationPendingAccess.reserve(record, in: pending)
            } else { try pending.upsertGroup(record) }
        } catch {
            busy = false
            if OwnerTruthLiveConfirmationGate.isEnabled {
                unresolved = true
                notice.text = "本机审核记录尚未核实，请返回列表核实后继续。"
            } else { notice.text = "无法保存确认记录，尚未发送。" }
            updateControls(); return
        }
        notice.text = "正在保存确认结果…"
        client.confirmOwnerTruthLiveTheme(lease: lease, theme: theme, commandID: commandID, edits: edits,
            rejecting: rejecting, proposal: proposal) { [weak self, pending, runtime, lease] outcome in
            DispatchQueue.main.async {
                // The terminal rejection owns the exact pending record, not the
                // detail page's lifetime. Never discard edits on this path.
                var removedOriginal = false
                var sameScopeRotatedVerifiedRejection = false
                var checkedOutcome = outcome
                if case .serverRejected(let error) = outcome,
                   case .backendError(_, let context)? = error as? DreamJourneyBackendClient.ClientError,
                   context.liveThemeRejection == .themeVersionChanged, context.rejectedThemeCommandID != commandID {
                    checkedOutcome = .outcomeUnknown(error)
                }
                if OwnerTruthLiveConfirmationGate.isEnabled,
                   OwnerTruthLiveConfirmationContract.requiresOriginalDecisionLookup(outcome),
                   case .serverRejected(let error) = outcome {
                    checkedOutcome = .outcomeUnknown(error)
                }
                if OwnerTruthLiveConfirmationGate.isEnabled {
                    let validation = runtime.validate(lease, at: .commit)
                    if OwnerTruthLiveReviewCoverageGate.isEnabled, validation.allowed, validation.sessionRotated,
                       case .serverRejected(let error) = checkedOutcome,
                       case .backendError(let status, let context)? = error as? DreamJourneyBackendClient.ClientError,
                       status == 409, let rejection = context.liveThemeRejection {
                        switch rejection {
                        case .themeReviewCoverageChanged, .themeLateOwnerTurnUnverifiable, .themeVersionChanged:
                            sameScopeRotatedVerifiedRejection = true
                        }
                    }
                    let sameScopeProvenNotSent: Bool
                    if OwnerTruthLiveReviewCoverageGate.isEnabled, case .notSent = checkedOutcome {
                        sameScopeProvenNotSent = validation.allowed
                    } else { sameScopeProvenNotSent = false }
                    // A proven non-exposed attempt may remove only its exact reservation even
                    // after same-scope credential rotation. Unknown outcomes stay locked.
                    guard validation.allowed else { return }
                    if validation.sessionRotated, !sameScopeProvenNotSent, !sameScopeRotatedVerifiedRejection {
                        // The exposed decision remains unknown under the old credentials.
                        // Keep its exact reservation and retire the page; only the list
                        // may query the original command with validated current credentials.
                        if OwnerTruthLiveReviewCoverageGate.isEnabled, let self {
                            self.busy = false
                            self.unresolved = true
                            self.retiredAfterCredentialRotation = true
                            self.notice.text = "结果尚未确认，请返回列表核实。不会自动重复提交。"
                            self.updateControls()
                        }
                        return
                    }
                    switch checkedOutcome {
                    case .notSent, .serverRejected:
                        removedOriginal = (try? OwnerTruthLiveConfirmationPendingAccess.removeOriginal(record, from: pending)) == true
                    default: break
                    }
                }
                guard let self, self.runtime.validate(self.lease, at: .commit).allowed else { return }
                self.busy = false
                if sameScopeRotatedVerifiedRejection { self.retiredAfterCredentialRotation = true }
                if OwnerTruthLiveConfirmationGate.isEnabled, case .committed(let commit) = checkedOutcome {
                    do { try OwnerTruthLiveConfirmationContract.validate(commit, vaultID: record.vaultID,
                        commandID: record.commandID, binding: record.binding) }
                    catch { checkedOutcome = .outcomeUnknown(error) }
                }
                switch checkedOutcome {
                case .committed(let commit):
                    do {
                        if OwnerTruthLiveConfirmationGate.isEnabled {
                            guard try OwnerTruthLiveConfirmationPendingAccess.removeOriginal(record, from: self.pending) else {
                                throw OwnerTruthRemoteContractError.invalidDecision("Pending Live command changed")
                            }
                            // Only this exact record's successful cleanup can publish the
                            // verified decision. Local draft cleanup must not suppress it.
                            self.unresolved = true
                            self.updateControls()
                            self.onVerifiedCompletion?(record, commit)
                            guard self.canFinishVerifiedConfirmation() else {
                                self.notice.text = "账号状态已更新，请返回列表。"; self.updateControls(); return
                            }
                            let cleanup = OwnerTruthLiveThemeDetailViewController.cleanupVerifiedDraft(reviewedDraft, store: self.drafts,
                                topicID: self.theme.binding.topicId, lease: self.lease)
                            self.onCompleted?()
                            guard self.canFinishVerifiedConfirmation() else {
                                self.notice.text = "账号状态已更新，请返回列表。"; self.updateControls(); return
                            }
                            let resultText = rejecting ? "已确认不保存。" :
                                (commit.members.allSatisfy { $0.activationOutcome == .notApplicable }
                                 ? "已处理，未新增记忆。" : "已保存到正式记忆。")
                            switch cleanup {
                            case .cleared:
                                self.notice.text = resultText
                                self.navigationController?.popViewController(animated: true)
                            case .newerEditRetained:
                                self.notice.text = resultText + "本机较新的编辑已保留，尚未提交。"
                            case .differentEditRetained:
                                self.notice.text = resultText + "本机其他编辑已保留，尚未提交。"
                            case .unverified:
                                self.notice.text = resultText + "本机草稿的清理结果暂无法核对。"
                            }
                        } else {
                            try self.pending.removeGroup(subjectID: self.lease.subjectId, vaultID: self.lease.vaultId, commandID: commandID)
                            if let draft = self.draft { try self.drafts.discard(candidateID: self.theme.binding.topicId, expectedEditRevision: draft.editRevision, for: self.lease) }
                            self.onCompleted?(); self.navigationController?.popViewController(animated: true)
                        }
                    } catch {
                        self.unresolved = true
                        self.notice.text = OwnerTruthLiveConfirmationGate.isEnabled
                            ? "已收到本次处理结果，本机记录仍需核实，请返回列表。"
                            : "已保存；本地确认记录待核实，请返回列表。"
                    }
                case .notSent, .serverRejected:
                    if OwnerTruthLiveConfirmationGate.isEnabled {
                        self.unresolved = !removedOriginal
                    } else {
                        do { try self.pending.removeGroup(subjectID: self.lease.subjectId, vaultID: self.lease.vaultId, commandID: commandID) }
                        catch { self.unresolved = true }
                    }
                    if OwnerTruthLiveConfirmationGate.isEnabled, self.unresolved {
                        self.notice.text = "本机审核记录尚未清除，请返回列表核实。"
                    } else if sameScopeRotatedVerifiedRejection {
                        self.notice.text = "本次确认未通过，编辑已保留。请返回列表，重新打开这条记忆再核对。"
                    } else if OwnerTruthLiveConfirmationGate.isEnabled, case .serverRejected = outcome {
                        self.notice.text = "本次确认未通过，编辑已保留。请重新预览后再选择。"
                    } else {
                        self.notice.text = "未完成确认，请返回刷新；编辑仍保留。"
                    }
                case .outcomeUnknown:
                    self.unresolved = true; self.notice.text = "结果尚未确认，请返回列表核实。不会自动重复提交。"
                }
                self.updateControls()
            }
        }
    }
}

/// Display-only formatting; a missing timestamp is never replaced by the current time.
enum OwnerTruthMemoryDisplay {
    static func timestamp(_ date: Date?, prefix: String) -> String? {
        guard let date else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return "\(prefix) \(formatter.string(from: date))"
    }
}


/// Ephemeral owner-only screen. Supplemental words are labels, never editor/draft values.
final class OwnerTruthLiveOwnerReviewViewController: UIViewController, UIAdaptivePresentationControllerDelegate {
    private let originalText: String
    private var material: OwnerTruthLiveOwnerReviewMaterial?
    private var localReview: OwnerTruthLocalRecognitionReview?
    private let rejecting: Bool
    private let canRead: () -> Bool
    private let cancel: () -> Void
    private var choose: (() -> Void)?
    private var rejectInstead: (() -> Void)?
    private let content = UIStackView()
    private let actions = UIStackView()
    private let decision = UIButton(type: .system)
    private var consumed = false
    private var authorityLink: CADisplayLink?
    private final class AuthorityTick: NSObject {
        weak var owner: OwnerTruthLiveOwnerReviewViewController?
        @objc func tick() { owner?.checkAuthority() }
    }
    private let authorityTick = AuthorityTick()
    init(originalText: String, material: OwnerTruthLiveOwnerReviewMaterial, rejecting: Bool,
         localReview: OwnerTruthLocalRecognitionReview? = nil,
         canRead: @escaping () -> Bool, cancel: @escaping () -> Void,
         choose: @escaping () -> Void, rejectInstead: @escaping () -> Void) {
        self.originalText = originalText; self.material = material; self.rejecting = rejecting
        self.localReview = localReview
        self.canRead = canRead; self.cancel = cancel; self.choose = choose; self.rejectInstead = rejectInstead
        super.init(nibName: nil, bundle: nil)
        isModalInPresentation = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func viewDidLoad() {
        super.viewDidLoad(); title = "核对这条记忆"; view.backgroundColor = .systemBackground
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "返回编辑", style: .plain, target: self, action: #selector(back))
        let scroll = UIScrollView(); scroll.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(scroll)
        scroll.accessibilityIdentifier = "live-owner-review-scroll"
        content.axis = .vertical; content.spacing = 16; content.translatesAutoresizingMaskIntoConstraints = false; scroll.addSubview(content)
        actions.axis = .vertical; actions.spacing = 4; actions.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(actions)
        decision.accessibilityIdentifier = "live-owner-review-decide"
        decision.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        NSLayoutConstraint.activate([
            actions.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            actions.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            actions.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor), scroll.bottomAnchor.constraint(equalTo: actions.topAnchor, constant: -12),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 20),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -20),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40)])
        guard let material, canRead() else { conceal(); return }
        let maySave = material.verified && material.allowedActions.contains("accept") && localReview?.canSave != false
        let mayReject = material.allowedActions.contains("reject") && localReview?.canReject != false
        let hasLocalConflict = localReview?.conflicts.isEmpty == false
        if let localReview, hasLocalConflict {
            label("同一句话有不同的识别结果", id: "live-owner-review-local-heading", style: .headline)
            for (index, conflict) in localReview.conflicts.enumerated() {
                label("整理时采用的文字\n" + conflict.sealedText, id: "live-owner-review-sealed-\(index)")
                if let later = conflict.laterText {
                    label("本机后来收到的文字\n" + later, id: "live-owner-review-later-\(index)")
                } else {
                    label("之前收到的另一份识别已无法核对。", id: "live-owner-review-lost-\(index)")
                }
            }
            label(rejecting ? "不保存只会放弃下面这条记忆，其他内容会保留。" : "识别结果仅供核对，不会追加到下面这条记忆中。",
                  id: "live-owner-review-local-scope", style: .footnote)
        }
        if let localReview, localReview.conflicts.contains(where: { $0.laterText == nil }) {
            label("暂时不能保存。你仍可以选择不保存这条记忆。",
                  id: "live-owner-review-local-blocked", style: .headline)
        }
        // A long original memory cannot bury the new words or the reason saving is blocked.
        if !material.verified {
            label("后来补回的话暂时无法核对，现在不能保存这条记忆。", id: "live-owner-review-status", style: .headline)
            label("未经核实的原话不会展示。你可以选择不保存这条记忆，后来补回的话和其他记忆不会被删除。", id: "live-owner-review-scope", style: .footnote)
        } else if !material.turns.isEmpty {
            label("同场后来补回的话（仅供本人此次核对）", id: "live-owner-review-status", style: .headline)
            for turn in material.turns { label("第\(turn.sequence)句：\n\(turn.text)", id: "live-owner-review-turn-\(turn.messageID)") }
            let scope = rejecting ? "此次只选择不保存下面这条记忆，不会删除后来补回的话或其他记忆。"
                : (maySave ? "此次只保存下面这条记忆。上面的补句仅供你核对，不会一并保存。" : "上面的补句仅供核对，不会一并保存。")
            label(scope, id: "live-owner-review-scope", style: .footnote)
        } else if maySave && !hasLocalConflict {
            label(rejecting ? "请核对要选择不保存的内容。其他记忆不会被删除。" : "请核对这次要保存的内容与修改。", id: "live-owner-review-scope", style: .footnote)
        }
        if !hasLocalConflict {
            label(maySave ? "你可保存或不保存这条记忆。返回编辑可以更改选择。" : "本次只允许选择不保存。", id: "live-owner-review-allowed-actions", style: .footnote)
        }
        let scopeTitle = rejecting ? "这次不保存的内容" : (maySave ? "这次要保存的内容" : "待确认的内容")
        label(hasLocalConflict ? scopeTitle : "这条记忆与本次修改", id: nil, style: .headline)
        label(originalText, id: "live-owner-review-original")
        let allowed = rejecting ? mayReject : maySave
        if !rejecting && mayReject && (!allowed || hasLocalConflict) {
            let reject = UIButton(type: .system); reject.setTitle("不保存这条记忆", for: .normal)
            reject.accessibilityIdentifier = "live-owner-review-preview-reject"
            reject.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
            reject.addTarget(self, action: #selector(newRejectPreview), for: .touchUpInside); actions.addArrangedSubview(reject)
        }
        decision.setTitle(rejecting ? "确认不保存这条记忆" : (allowed ? "确认只保存这条记忆" : "现在不能保存这条记忆"), for: .normal)
        decision.isEnabled = allowed; decision.addTarget(self, action: #selector(commitChoice), for: .touchUpInside)
        actions.addArrangedSubview(decision)
        NotificationCenter.default.addObserver(self, selector: #selector(conceal), name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(conceal), name: .djAccountLifecycleWillTeardown, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(checkAuthority), name: UIApplication.willEnterForegroundNotification, object: nil)
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        navigationController?.isModalInPresentation = true
        navigationController?.presentationController?.delegate = self
        checkAuthority()
        if material != nil && authorityLink == nil {
            authorityTick.owner = self
            authorityLink = CADisplayLink(target: authorityTick, selector: #selector(AuthorityTick.tick))
            authorityLink?.add(to: .main, forMode: .common)
        }
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        authorityLink?.invalidate(); authorityLink = nil
        if isBeingDismissed || navigationController?.isBeingDismissed == true || isMovingFromParent { cancelOnce() }
    }
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { cancelOnce() }
    private func label(_ text: String, id: String?, style: UIFont.TextStyle = .body) {
        let label = UILabel(); label.numberOfLines = 0; label.text = text
        label.font = .preferredFont(forTextStyle: style); label.adjustsFontForContentSizeCategory = true
        label.textColor = style == .footnote ? .secondaryLabel : .label
        label.accessibilityIdentifier = id; content.addArrangedSubview(label)
    }
    @objc private func checkAuthority() { if !canRead() { conceal() } }
    func retireSensitivePreview() { conceal() }
    @objc private func conceal() {
        material = nil; localReview = nil; choose = nil; rejectInstead = nil
        authorityLink?.invalidate(); authorityLink = nil; content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        actions.arrangedSubviews.forEach { if $0 !== decision { $0.removeFromSuperview() } }
        decision.isEnabled = false
        label("本次核对已暂停，请返回编辑后重新预览。", id: "live-owner-review-concealed", style: .headline)
    }
    private func cancelOnce() {
        guard !consumed else { return }; consumed = true; material = nil; localReview = nil; choose = nil; rejectInstead = nil; cancel()
    }
    private func finish(_ action: @escaping () -> Void) {
        guard !consumed else { return }; consumed = true; material = nil; localReview = nil; choose = nil; rejectInstead = nil
        authorityLink?.invalidate(); authorityLink = nil
        dismiss(animated: true, completion: action)
    }
    @objc private func back() { finish(cancel) }
    @objc private func commitChoice() {
        guard canRead(), let material,
              material.allowedActions.contains(rejecting ? "reject" : "accept"), rejecting || material.verified,
              (rejecting ? localReview?.canReject : localReview?.canSave) != false else { conceal(); return }
        guard let choose else { return }; finish(choose)
    }
    @objc private func newRejectPreview() { guard canRead(), material != nil else { conceal(); return }; guard let rejectInstead else { return }; finish(rejectInstead) }
    deinit { authorityLink?.invalidate(); NotificationCenter.default.removeObserver(self) }
}

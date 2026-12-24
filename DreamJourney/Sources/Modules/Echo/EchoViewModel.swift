import Foundation

struct EchoDelayedReplyCallsiteContext: Codable, Equatable {
    let accountLease: AccountLease
    let resourceOwnerId: String
    let operationId: String
    let roleContextKey: String

    init?(
        accountLease: AccountLease,
        resourceOwnerId: String,
        operationId: String,
        roleContextKey: String
    ) {
        let normalizedOwnerId = resourceOwnerId.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedOperationId = operationId.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedRoleContextKey = roleContextKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedOwnerId.isEmpty,
              normalizedOwnerId == accountLease.subjectId,
              !normalizedOperationId.isEmpty,
              !normalizedRoleContextKey.isEmpty,
              EchoDelayedReplyOperationScope(
                  accountLease: accountLease,
                  resourceOwnerId: normalizedOwnerId,
                  operationId: normalizedOperationId
              ) != nil else {
            return nil
        }
        self.accountLease = accountLease
        self.resourceOwnerId = normalizedOwnerId
        self.operationId = normalizedOperationId
        self.roleContextKey = normalizedRoleContextKey
    }

    var operationScope: EchoDelayedReplyOperationScope? {
        EchoDelayedReplyOperationScope(
            accountLease: accountLease,
            resourceOwnerId: resourceOwnerId,
            operationId: operationId
        )
    }
}

final class EchoDelayedReplyCallsiteScopeStore {
    private let storageNamespace = "dj.echo.delayedReply.callsite-scope.v1"
    private let defaults: UserDefaults
    private let accountLeaseRuntime: AccountLeaseRuntimePort
    private let lock = NSLock()

    init(
        defaults: UserDefaults = .standard,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared
    ) {
        self.defaults = defaults
        self.accountLeaseRuntime = accountLeaseRuntime
    }

    @discardableResult
    func save(_ context: EchoDelayedReplyCallsiteContext) -> Bool {
        guard accountLeaseRuntime.validate(context.accountLease, at: .request).allowed,
              let data = try? JSONEncoder().encode(context) else {
            return false
        }
        let storageKey = key(
            accountLease: context.accountLease,
            resourceOwnerId: context.resourceOwnerId
        )

        lock.lock()
        defer { lock.unlock() }
        guard accountLeaseRuntime.validate(context.accountLease, at: .commit).allowed else {
            return false
        }
        let previousData = defaults.data(forKey: storageKey)
        defaults.set(data, forKey: storageKey)
        guard accountLeaseRuntime.validate(context.accountLease, at: .commit).allowed else {
            restore(previousData: previousData, replacing: data, forKey: storageKey)
            return false
        }
        return true
    }

    func load(
        accountLease: AccountLease,
        resourceOwnerId: String,
        roleContextKey: String
    ) -> EchoDelayedReplyCallsiteContext? {
        guard accountLeaseRuntime.validate(accountLease, at: .request).allowed else {
            return nil
        }
        let storageKey = key(accountLease: accountLease, resourceOwnerId: resourceOwnerId)
        lock.lock()
        defer { lock.unlock() }
        guard let data = defaults.data(forKey: storageKey),
              let context = try? JSONDecoder().decode(
                  EchoDelayedReplyCallsiteContext.self,
                  from: data
              ),
              context.accountLease == accountLease,
              context.resourceOwnerId == resourceOwnerId,
              context.roleContextKey == roleContextKey,
              accountLeaseRuntime.validate(accountLease, at: .runtime).allowed else {
            return nil
        }
        return context
    }

    @discardableResult
    func clear(_ context: EchoDelayedReplyCallsiteContext) -> Bool {
        guard accountLeaseRuntime.validate(context.accountLease, at: .commit).allowed else {
            return false
        }
        let storageKey = key(
            accountLease: context.accountLease,
            resourceOwnerId: context.resourceOwnerId
        )
        lock.lock()
        defer { lock.unlock() }
        guard let data = defaults.data(forKey: storageKey),
              let stored = try? JSONDecoder().decode(
                  EchoDelayedReplyCallsiteContext.self,
                  from: data
              ),
              stored == context,
              accountLeaseRuntime.validate(context.accountLease, at: .commit).allowed else {
            return false
        }
        defaults.removeObject(forKey: storageKey)
        guard accountLeaseRuntime.validate(context.accountLease, at: .commit).allowed else {
            if defaults.data(forKey: storageKey) == nil {
                defaults.set(data, forKey: storageKey)
            }
            return false
        }
        return true
    }

    private func key(accountLease: AccountLease, resourceOwnerId: String) -> String {
        let identity = EchoDelayedReplyOperationScope.identityDigest(
            values: [
                "subject", accountLease.subjectId,
                "vault", accountLease.vaultId,
                "generation", String(accountLease.generation),
                "generation-id", accountLease.generationId.uuidString,
                "authority-epoch", accountLease.authorityEpoch,
                "resource-owner", resourceOwnerId,
            ]
        )
        return "\(storageNamespace).\(identity)"
    }

    private func restore(previousData: Data?, replacing data: Data, forKey storageKey: String) {
        guard defaults.data(forKey: storageKey) == data else { return }
        if let previousData {
            defaults.set(previousData, forKey: storageKey)
        } else {
            defaults.removeObject(forKey: storageKey)
        }
    }
}

/// Outcome of the narrow, QA-only read path from a server-persisted delayed
/// reply Answer into the local Echo session. None of these states permit a
/// local due time to manufacture a business reply.
enum EchoDelayedReplyAnswerReconciliationOutcome: Equatable {
    case disabled
    case notEligible
    case staleScope
    case serverAnswerNotReady
    case serverReconciliationRequired
    case serverReadFailed
    case inboxCommitFailed
    case delivered(answerID: String)
}

enum EchoInteractionState {
    case idle
    case starting
    case listening
    case thinking
    case waitingReply(minutes: Int)
    /// The local schedule is due, but no server-side Answer/receipt has been
    /// observed. A due timer must never be presented as an arrived reply.
    case awaitingReplyDelivery
    case neutralSafety(EchoSafetyDecision)
    case speaking
    case replied
    case error(String)
}

/// Pure, provider-independent turn lifecycle used by Echo application code.
/// It intentionally does not carry transcript, context, audio or digital-human state.
enum EchoTurnPhase: String, Equatable {
    case idle
    case starting
    case listening
    case thinking
    case waitingReply
    case awaitingReplyDelivery
    case speaking
    case replied
    case failed
}

enum EchoTurnIntent: Equatable {
    case prepareVoiceInteraction
    case voiceCaptureStarted
    case userTurnAccepted
    case delayedReplyScheduled
    case delayedReplyRestored
    case delayedReplyDue
    case replyStarted
    case replyInterrupted
    case replyDelivered
    case reset
    case failure
    case retry
}

struct EchoTurnTransition: Equatable {
    let intent: EchoTurnIntent
    let previousPhase: EchoTurnPhase
    let currentPhase: EchoTurnPhase
    let accepted: Bool
}

struct EchoTurnIntentReducer {
    private(set) var phase: EchoTurnPhase = .idle

    func accepts(_ intent: EchoTurnIntent) -> Bool {
        nextPhase(for: intent) != nil
    }

    @discardableResult
    mutating func reduce(_ intent: EchoTurnIntent) -> EchoTurnTransition {
        let previousPhase = phase
        guard let nextPhase = nextPhase(for: intent) else {
            return EchoTurnTransition(
                intent: intent,
                previousPhase: previousPhase,
                currentPhase: previousPhase,
                accepted: false
            )
        }

        phase = nextPhase
        return EchoTurnTransition(
            intent: intent,
            previousPhase: previousPhase,
            currentPhase: nextPhase,
            accepted: true
        )
    }

    private func nextPhase(for intent: EchoTurnIntent) -> EchoTurnPhase? {
        switch intent {
        case .prepareVoiceInteraction:
            switch phase {
            case .idle, .replied, .failed:
                return .starting
            case .starting, .listening, .thinking, .waitingReply, .awaitingReplyDelivery, .speaking:
                return nil
            }
        case .voiceCaptureStarted:
            switch phase {
            case .idle, .starting, .replied:
                return .listening
            case .listening, .thinking, .waitingReply, .awaitingReplyDelivery, .speaking, .failed:
                return nil
            }
        case .userTurnAccepted:
            switch phase {
            case .starting, .listening:
                return .thinking
            case .idle, .thinking, .waitingReply, .awaitingReplyDelivery, .speaking, .replied, .failed:
                return nil
            }
        case .delayedReplyScheduled:
            switch phase {
            case .listening, .thinking:
                return .waitingReply
            case .idle, .starting, .waitingReply, .awaitingReplyDelivery, .speaking, .replied, .failed:
                return nil
            }
        case .delayedReplyRestored:
            switch phase {
            case .idle, .replied, .failed:
                return .waitingReply
            case .starting, .listening, .thinking, .waitingReply, .awaitingReplyDelivery, .speaking:
                return nil
            }
        case .delayedReplyDue:
            switch phase {
            case .idle, .waitingReply:
                return .awaitingReplyDelivery
            case .starting, .listening, .thinking, .awaitingReplyDelivery, .speaking, .replied, .failed:
                return nil
            }
        case .replyStarted:
            switch phase {
            case .starting, .listening, .thinking:
                return .speaking
            case .idle, .waitingReply, .awaitingReplyDelivery, .speaking, .replied, .failed:
                return nil
            }
        case .replyInterrupted:
            switch phase {
            case .starting, .listening, .thinking, .speaking:
                return .listening
            case .idle, .waitingReply, .awaitingReplyDelivery, .replied, .failed:
                return nil
            }
        case .replyDelivered:
            switch phase {
            case .waitingReply, .awaitingReplyDelivery, .speaking:
                return .replied
            case .idle, .starting, .listening, .thinking, .replied, .failed:
                return nil
            }
        case .reset:
            return .idle
        case .failure:
            return .failed
        case .retry:
            return phase == .failed ? .idle : nil
        }
    }
}

struct EchoReplyPacingPolicy {
    static let waitAfterUserTurnCount = 10
    static let replyDelayMinuteRange = 5...10
    private static let earlyWaitSignalKeywords = [
        "睡不着",
        "焦虑",
        "很难过",
        "害怕",
        "孤单",
        "撑不住",
        "快崩溃",
        "一直哭",
    ]

    static func shouldWaitForReply(afterUserTurnCount userTurnCount: Int, userText: String) -> Bool {
        triggerForWait(afterUserTurnCount: userTurnCount, userText: userText) != nil
    }

    static func triggerForWait(afterUserTurnCount userTurnCount: Int, userText: String) -> EchoDelayedReplyTrigger? {
        guard EchoSafetyPolicy.evaluate(text: userText).allowsDelayedReply else {
            return nil
        }
        if shouldTriggerEarlyWait(for: userText) {
            return .contentSignal
        }
        if userTurnCount >= waitAfterUserTurnCount {
            return .tenRoundBaseline
        }
        return nil
    }

    static func shouldTriggerEarlyWait(for userText: String) -> Bool {
        let normalizedText = userText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedText.isEmpty else { return false }
        return earlyWaitSignalKeywords.contains { normalizedText.contains($0) }
    }

    static func replyDelayMinutes(forCompletedSessionCount sessionCount: Int) -> Int {
        let offset = max(0, sessionCount) % 6
        return replyDelayMinuteRange.lowerBound + offset
    }
}

struct EchoArchiveContextStatus: Equatable {
    let totalItemCount: Int
    let availableItemCount: Int
    let mode: DigitalHumanMode

    init(
        totalItemCount: Int,
        availableItemCount: Int,
        mode: DigitalHumanMode = .sunlight
    ) {
        self.totalItemCount = totalItemCount
        self.availableItemCount = availableItemCount
        self.mode = mode
    }

    static let empty = EchoArchiveContextStatus(totalItemCount: 0, availableItemCount: 0)

    static func personal(count: Int, mode: DigitalHumanMode) -> Self {
        guard count > 0, mode != .silent else { return .empty }
        return Self(totalItemCount: count, availableItemCount: count, mode: mode)
    }

    var hasAvailableContext: Bool {
        availableItemCount > 0
    }

    var shouldShowArchiveContextIndicator: Bool {
        hasAvailableContext && mode != .silent
    }

    var indicatorText: String? {
        guard shouldShowArchiveContextIndicator else { return nil }
        switch mode {
        case .star:
            return availableItemCount > 1
                ? "\(availableItemCount) 条关怀线索正在参与回响"
                : "关怀线索正在参与回响"
        case .sunlight:
            return availableItemCount > 1
                ? "\(availableItemCount) 条档案线索正在参与回响"
                : "档案线索正在参与回响"
        case .silent:
            return nil
        }
    }
}

protocol EchoContextBuildTransport {
    var isContextBuildConfigured: Bool { get }

    func buildEchoContextPacket(
        userId: String,
        query: String,
        personaScope: String,
        digitalHumanId: String,
        lifecycleMode: DigitalHumanMode,
        viewerFamilyMemberID: String?,
        completion: @escaping (Result<EchoContextPacket, Error>) -> Void
    )

    func requiresStrictOwnerTruthContextAuthority(
        userId: String,
        personaScope: String,
        digitalHumanId: String
    ) -> Bool
}

extension EchoContextBuildTransport {
    func requiresStrictOwnerTruthContextAuthority(
        userId _: String,
        personaScope _: String,
        digitalHumanId _: String
    ) -> Bool {
        false
    }
}

extension DreamJourneyBackendClient: EchoContextBuildTransport {}

/// Default-off transport for observing the Owner Truth Context shadow during an
/// ordinary Echo turn.  The transport returns only the value-free trace
/// summary, so the coordinator cannot accidentally use Shadow output as
/// generation text.
protocol EchoOwnerTruthContextShadowTransport: AnyObject {
    var isOwnerTruthContextCitationQAConfigured: Bool { get }

    func observeOwnerTruthContextShadow(
        vaultID: OwnerTruthVaultID,
        expectedOwnerSubjectID: String,
        query: String,
        completion: @escaping (Result<OwnerTruthContextCitationTraceSummary, Error>) -> Void
    )
}

/// QA-only transport for the server-side same-request V1/V4 comparison. It
/// returns value-free metadata and is separate from both public Context and
/// the ordinary Owner Truth shadow transport.
protocol EchoOwnerTruthContextShadowCompareTransport: AnyObject {
    var isOwnerTruthContextCitationQAConfigured: Bool { get }

    func compareOwnerTruthContextShadow(
        vaultID: OwnerTruthVaultID,
        expectedOwnerSubjectID: String,
        intent: String,
        query: String,
        completion: @escaping (Result<OwnerTruthContextShadowCompare, Error>) -> Void
    )
}

/// Provider-independent ownership for one backend context-build request.
/// The controller still owns rendering and DialogEngine submission; this lease
/// only prevents an older asynchronous response from mutating a newer Echo turn.
struct EchoContextBuildLease: Equatable {
    let generation: UInt64
    let turnID: String
    let expectedIdentity: EchoKnowledgeContextIdentity
    /// Context packets are private reads.  Bind the request to the exact
    /// account lease so a late response cannot survive an authority-epoch,
    /// account, or session transition.
    let accountLease: AccountLease?
}

struct EchoContextBuildIdentityMismatch: Equatable {
    let expectedIdentity: EchoKnowledgeContextIdentity
    let responseUserId: String
    let responsePersonaScope: String?
    let responseDigitalHumanId: String?
}

/// Value-minimized reason for refusing a Context response after the account
/// authority that started the request is no longer current.
struct EchoContextBuildAuthorityInvalidation: Equatable {
    let checkpoint: AccountLeaseCheckpoint
    let reason: AccountLeaseValidationReason
}

/// Provider-independent ownership for a single QA-only Owner Truth Context
/// observation.  It is intentionally separate from the public Context Packet
/// lease: a shadow response must never unblock, replace, or retry a public
/// Echo generation request.
struct EchoOwnerTruthContextShadowLease: Equatable {
    let generation: UInt64
    let turnID: String
    let expectedIdentity: EchoKnowledgeContextIdentity
    let vaultID: OwnerTruthVaultID
}

/// A distinct request fence for the backend's same-request comparison. It
/// cannot share a lease with the public Context request because its callback
/// must never delay or influence a user-visible Echo response.
struct EchoOwnerTruthContextShadowCompareLease: Equatable {
    let generation: UInt64
    let turnID: String
    let expectedIdentity: EchoKnowledgeContextIdentity
    let vaultID: OwnerTruthVaultID
}

enum EchoContextBuildDelivery {
    case success(EchoContextPacket)
    case identityMismatch(EchoContextBuildIdentityMismatch)
    case authorityInvalidated(EchoContextBuildAuthorityInvalidation)
    case failure(Error)
}

enum EchoOwnerTruthContextShadowDelivery {
    case success(OwnerTruthContextCitationTraceSummary)
    case failure(Error)
}

enum EchoOwnerTruthContextShadowCompareDelivery {
    case success(OwnerTruthContextShadowCompare)
    case failure(Error)
}

/// A shadow response is evidence for one exact Echo request, never a generic
/// context result.  Rejecting a hash/length mismatch keeps a delayed callback
/// from being attached to a different live turn.
enum EchoOwnerTruthContextShadowCorrelationError: Error, Equatable {
    case queryMismatch
}

/// One QA-only correlation lease for observing the legacy Context Packet and
/// the Owner Truth Context shadow for the exact same self-owner Echo turn.
/// It carries only normalized request metadata; neither answer text nor memory
/// values are retained here.
struct EchoOwnerTruthContextParityLease: Equatable {
    let generation: UInt64
    let turnID: String
    let expectedIdentity: EchoKnowledgeContextIdentity
    let accountSubjectID: String
    let vaultID: String
    let requestIntent: String
    let queryHash: String
    let queryLength: Int
}

/// A deliberately value-minimized legacy observation. The public Context
/// Packet can contain generation text, so the pairing buffer never stores it.
struct EchoOwnerTruthContextParityLegacyObservation: Equatable {
    let contextVersion: String
    let selectedContextCount: Int
    let filteredContextCount: Int
    let rankingTraceCount: Int
    let selectedContextSourceCount: Int
    let fallbackCount: Int
    let citationSetHash: OwnerTruthMigrationParityDigest?

    init(packet: EchoContextPacket) {
        contextVersion = packet.contextVersion
        selectedContextCount = packet.selectedContextCount
        filteredContextCount = packet.filteredContextCount
        rankingTraceCount = packet.rankingTraceCount
        selectedContextSourceCount = packet.selectedContextSourceCounts.count
        fallbackCount = packet.fallbacks.count
        citationSetHash = Self.citationSetHash(
            packet.selectedContextRefs,
            domain: "legacy-echo-context-citation-set-v1"
        )
    }

    private static func citationSetHash(
        _ refs: [String],
        domain: String
    ) -> OwnerTruthMigrationParityDigest? {
        let normalized = refs
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .sorted()
        guard !normalized.isEmpty else { return nil }
        return OwnerTruthMigrationParityDigest.make(
            ([domain] + normalized).joined(separator: "|")
        )
    }
}

/// The Shadow half of a parity observation is reduced before it can be held by
/// the coordinator. Reference IDs and checkpoints become one-way digests.
struct EchoOwnerTruthContextParityShadowObservation: Equatable {
    let contextVersion: String
    let authorityState: OwnerTruthContextShadowState
    let authorityEpoch: Int?
    let queryHash: String?
    let queryLength: Int?
    let selectedContextCount: Int
    let filteredContextCount: Int
    let rankingTraceCount: Int
    let selectedContextSourceCount: Int
    let fallbackCount: Int
    let citationSetHash: OwnerTruthMigrationParityDigest?
    let projectionCheckpointHash: OwnerTruthMigrationParityDigest?

    init(summary: OwnerTruthContextCitationTraceSummary) {
        contextVersion = summary.contextVersion
        authorityState = summary.authorityState
        authorityEpoch = summary.authorityEpoch
        queryHash = summary.queryHash
        queryLength = summary.queryLength
        selectedContextCount = summary.selectedContextCount
        filteredContextCount = summary.filteredContextCount
        rankingTraceCount = summary.rankingTraceCount
        selectedContextSourceCount = summary.selectedContextSourceCounts.count
        fallbackCount = summary.fallbacks.count
        citationSetHash = Self.citationSetHash(
            summary.selectedContextRefs,
            domain: "owner-truth-echo-context-citation-set-v1"
        )
        projectionCheckpointHash = summary.projectionCheckpoint.map {
            OwnerTruthMigrationParityDigest.make(
                "owner-truth-echo-context-checkpoint-v1|\($0)"
            )
        }
    }

    private static func citationSetHash(
        _ refs: [String],
        domain: String
    ) -> OwnerTruthMigrationParityDigest? {
        let normalized = refs
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .sorted()
        guard !normalized.isEmpty else { return nil }
        return OwnerTruthMigrationParityDigest.make(
            ([domain] + normalized).joined(separator: "|")
        )
    }
}

/// This is the only live V1/V4 parity shape that may enter Echo QA UI or an
/// evidence bundle. It is diagnostic only: mismatch data never changes a
/// route, writer, authority, reply input, or release decision.
struct EchoOwnerTruthContextParityQAEvidenceReadout: Codable, Equatable, Sendable {
    static let schemaVersion = "echo-owner-truth-context-parity-readout-v1"

    let schemaVersion: String
    let comparisonState: String
    let promotionDecision: String
    let queryHashDigest: String
    let queryLength: Int
    let legacyContextVersion: String
    let ownerTruthContextVersion: String
    let legacySelectedContextCount: Int
    let ownerTruthSelectedContextCount: Int
    let legacyFilteredContextCount: Int
    let ownerTruthFilteredContextCount: Int
    let legacyRankingTraceCount: Int
    let ownerTruthRankingTraceCount: Int
    let legacySourceCount: Int
    let ownerTruthSourceCount: Int
    let legacyFallbackCount: Int
    let ownerTruthFallbackCount: Int
    let mismatchCodes: [String]
    let blockerCount: Int
    let unresolvedM08Count: Int

    init(
        lease: EchoOwnerTruthContextParityLease,
        legacy: EchoOwnerTruthContextParityLegacyObservation,
        ownerTruth: EchoOwnerTruthContextParityShadowObservation,
        report: OwnerTruthMigrationParityViewStateReport
    ) {
        schemaVersion = Self.schemaVersion
        comparisonState = "observedNonPromoting"
        promotionDecision = "notEvaluated"
        queryHashDigest = OwnerTruthMigrationParityDigest.make(
            "echo-owner-truth-context-parity-query-v1|\(lease.queryHash)"
        ).rawValue
        queryLength = lease.queryLength
        legacyContextVersion = legacy.contextVersion
        ownerTruthContextVersion = ownerTruth.contextVersion
        legacySelectedContextCount = legacy.selectedContextCount
        ownerTruthSelectedContextCount = ownerTruth.selectedContextCount
        legacyFilteredContextCount = legacy.filteredContextCount
        ownerTruthFilteredContextCount = ownerTruth.filteredContextCount
        legacyRankingTraceCount = legacy.rankingTraceCount
        ownerTruthRankingTraceCount = ownerTruth.rankingTraceCount
        legacySourceCount = legacy.selectedContextSourceCount
        ownerTruthSourceCount = ownerTruth.selectedContextSourceCount
        legacyFallbackCount = legacy.fallbackCount
        ownerTruthFallbackCount = ownerTruth.fallbackCount
        mismatchCodes = Array(Set(report.mismatches.map { $0.code.rawValue })).sorted()
        blockerCount = report.blockerCount
        unresolvedM08Count = report.unresolvedM08Count
    }

    func panelLines(prefix: String = "ctxParity") -> [String] {
        [
            "\(prefix) schema: \(schemaVersion)",
            "\(prefix) state: \(comparisonState) promotion=\(promotionDecision)",
            "\(prefix) query: length=\(queryLength) hash=\(queryHashDigest)",
            "\(prefix) version: legacy=\(legacyContextVersion) ownerTruth=\(ownerTruthContextVersion)",
            "\(prefix) selected/filtered: \(legacySelectedContextCount)/\(legacyFilteredContextCount) -> \(ownerTruthSelectedContextCount)/\(ownerTruthFilteredContextCount)",
            "\(prefix) ranking/sources/fallbacks: \(legacyRankingTraceCount)/\(legacySourceCount)/\(legacyFallbackCount) -> \(ownerTruthRankingTraceCount)/\(ownerTruthSourceCount)/\(ownerTruthFallbackCount)",
            "\(prefix) mismatches: \(mismatchCodes.isEmpty ? "none" : mismatchCodes.joined(separator: ",")) blockers=\(blockerCount) m08=\(unresolvedM08Count)"
        ]
    }
}

/// The server has already compared both Context plans from one normalized
/// request. This readout remains value-free and non-promoting before it reaches
/// an Echo QA panel or evidence bundle.
struct EchoOwnerTruthContextShadowCompareQAEvidenceReadout: Codable, Equatable, Sendable {
    static let schemaVersion = "echo-owner-truth-context-shadow-compare-readout-v1"

    let schemaVersion: String
    let disposition: String
    let requestCorrelationMatches: Bool
    let queryHashDigest: String
    let queryLength: Int
    let legacySchemaVersion: Int
    let legacyContextVersion: String
    let legacySelectedContextCount: Int
    let legacyFilteredContextCount: Int
    let legacyFallbackCount: Int
    let ownerTruthContextVersion: String
    let ownerTruthState: String
    let ownerTruthSelectedContextCount: Int
    let ownerTruthFilteredContextCount: Int
    let ownerTruthFallbackCount: Int
    let allSelectedItemsHaveTypedCitation: Bool
    let authorityEpochPresent: Bool
    let projectionCheckpointPresent: Bool

    init(comparison: OwnerTruthContextShadowCompare) {
        schemaVersion = Self.schemaVersion
        disposition = comparison.disposition.rawValue
        requestCorrelationMatches = comparison.requestCorrelationMatches
        queryHashDigest = OwnerTruthMigrationParityDigest.make(
            "echo-owner-truth-context-shadow-compare-query-v1|\(comparison.requestCorrelation.queryHash ?? "absent")"
        ).rawValue
        queryLength = comparison.requestCorrelation.queryLength
        legacySchemaVersion = comparison.legacy.schemaVersion
        legacyContextVersion = comparison.legacy.contextVersion
        legacySelectedContextCount = comparison.legacy.selectedContextCount
        legacyFilteredContextCount = comparison.legacy.filteredContextCount
        legacyFallbackCount = comparison.legacy.fallbackCount
        ownerTruthContextVersion = comparison.v4.contextVersion
        ownerTruthState = comparison.v4.state.rawValue
        ownerTruthSelectedContextCount = comparison.v4.selectedContextCount
        ownerTruthFilteredContextCount = comparison.v4.filteredContextCount
        ownerTruthFallbackCount = comparison.v4.fallbackCount
        allSelectedItemsHaveTypedCitation = comparison.v4.allSelectedItemsHaveTypedCitation
        authorityEpochPresent = comparison.v4.authorityEpochPresent
        projectionCheckpointPresent = comparison.v4.projectionCheckpointPresent
    }

    func panelLines(prefix: String = "ctxCompare") -> [String] {
        [
            "\(prefix) schema: \(schemaVersion) disposition=\(disposition)",
            "\(prefix) query: match=\(requestCorrelationMatches) length=\(queryLength) hash=\(queryHashDigest)",
            "\(prefix) legacy: schema=\(legacySchemaVersion) version=\(legacyContextVersion) selected/filtered/fallback=\(legacySelectedContextCount)/\(legacyFilteredContextCount)/\(legacyFallbackCount)",
            "\(prefix) v4: state=\(ownerTruthState) version=\(ownerTruthContextVersion) selected/filtered/fallback=\(ownerTruthSelectedContextCount)/\(ownerTruthFilteredContextCount)/\(ownerTruthFallbackCount)",
            "\(prefix) typedCitation=\(allSelectedItemsHaveTypedCitation) authorityEpoch=\(authorityEpochPresent) checkpoint=\(projectionCheckpointPresent)"
        ]
    }
}

enum EchoOwnerTruthContextParityObservationError: Error, Equatable {
    case qaDisabled
    case legacyIdentityMismatch
    case shadowQueryMismatch
}

/// Builds C05 view-state snapshots from independent live results. It preserves
/// the legacy response as the public source of truth and uses the C05 report
/// only to explain differences in QA evidence.
enum EchoOwnerTruthContextParityAdapter {
    static func compare(
        lease: EchoOwnerTruthContextParityLease,
        legacy: EchoOwnerTruthContextParityLegacyObservation,
        ownerTruth: EchoOwnerTruthContextParityShadowObservation,
        qaGateEnabled: Bool
    ) throws -> EchoOwnerTruthContextParityQAEvidenceReadout {
        guard qaGateEnabled else {
            throw EchoOwnerTruthContextParityObservationError.qaDisabled
        }
        guard ownerTruth.queryHash == lease.queryHash,
              ownerTruth.queryLength == lease.queryLength else {
            throw EchoOwnerTruthContextParityObservationError.shadowQueryMismatch
        }

        let intentHash = OwnerTruthMigrationParityDigest.make(
            "echo-owner-truth-context-parity-intent-v1|\(lease.queryHash)|\(lease.queryLength)"
        )
        let subjectHash = OwnerTruthMigrationParityDigest.make(
            "echo-owner-truth-context-parity-subject-v1|\(lease.accountSubjectID)"
        )
        let vaultHash = OwnerTruthMigrationParityDigest.make(
            "echo-owner-truth-context-parity-vault-v1|\(lease.vaultID)"
        )
        let legacyAuthority = OwnerTruthMigrationParityAuthorityBinding(
            ownerSubjectHash: subjectHash,
            vaultHash: vaultHash,
            authorityEpochHash: OwnerTruthMigrationParityDigest.make(
                "echo-owner-truth-context-parity-legacy-epoch-unavailable-v1"
            )
        )
        let ownerTruthAuthority = OwnerTruthMigrationParityAuthorityBinding(
            ownerSubjectHash: subjectHash,
            vaultHash: vaultHash,
            authorityEpochHash: OwnerTruthMigrationParityDigest.make(
                "echo-owner-truth-context-parity-owner-truth-epoch-v1|\(ownerTruth.authorityEpoch.map(String.init) ?? "absent")"
            )
        )
        let legacySnapshot = OwnerTruthMigrationParityViewStateSnapshot(
            source: .legacy,
            surface: .context,
            intentHash: intentHash,
            authority: legacyAuthority,
            routeDecision: .allowed,
            visibility: visibility(
                selected: legacy.selectedContextCount,
                filtered: legacy.filteredContextCount,
                available: true
            ),
            phase: phase(
                selected: legacy.selectedContextCount,
                available: true
            ),
            cacheState: .fresh,
            viewStateHash: viewStateHash(
                version: legacy.contextVersion,
                selected: legacy.selectedContextCount,
                filtered: legacy.filteredContextCount,
                ranking: legacy.rankingTraceCount,
                sourceCount: legacy.selectedContextSourceCount,
                fallbackCount: legacy.fallbackCount,
                domain: "legacy"
            ),
            citationSetHash: legacy.citationSetHash
        )
        let ownerTruthAvailable = ownerTruth.authorityState == .ready
        let ownerTruthSnapshot = OwnerTruthMigrationParityViewStateSnapshot(
            source: .v4,
            surface: .context,
            intentHash: intentHash,
            authority: ownerTruthAuthority,
            routeDecision: ownerTruthAvailable ? .allowed : .unavailable,
            visibility: visibility(
                selected: ownerTruth.selectedContextCount,
                filtered: ownerTruth.filteredContextCount,
                available: ownerTruthAvailable
            ),
            phase: phase(
                selected: ownerTruth.selectedContextCount,
                available: ownerTruthAvailable
            ),
            cacheState: ownerTruthAvailable ? .fresh : .unavailable,
            viewStateHash: viewStateHash(
                version: ownerTruth.contextVersion,
                selected: ownerTruth.selectedContextCount,
                filtered: ownerTruth.filteredContextCount,
                ranking: ownerTruth.rankingTraceCount,
                sourceCount: ownerTruth.selectedContextSourceCount,
                fallbackCount: ownerTruth.fallbackCount,
                domain: "ownerTruth"
            ),
            citationSetHash: ownerTruth.citationSetHash,
            projectionCheckpointHash: ownerTruth.projectionCheckpointHash
        )
        let report = try OwnerTruthMigrationParityViewStateComparator.compare(
            legacy: legacySnapshot,
            v4: ownerTruthSnapshot,
            qaGateEnabled: true
        )
        return EchoOwnerTruthContextParityQAEvidenceReadout(
            lease: lease,
            legacy: legacy,
            ownerTruth: ownerTruth,
            report: report
        )
    }

    private static func visibility(
        selected: Int,
        filtered: Int,
        available: Bool
    ) -> OwnerTruthMigrationParityVisibility {
        guard available else { return .hidden }
        if selected > 0 { return .visible }
        return filtered > 0 ? .redacted : .hidden
    }

    private static func phase(
        selected: Int,
        available: Bool
    ) -> OwnerTruthMigrationParityViewStatePhase {
        guard available else { return .unavailable }
        return selected > 0 ? .ready : .empty
    }

    private static func viewStateHash(
        version: String,
        selected: Int,
        filtered: Int,
        ranking: Int,
        sourceCount: Int,
        fallbackCount: Int,
        domain: String
    ) -> OwnerTruthMigrationParityDigest {
        OwnerTruthMigrationParityDigest.make(
            [
                "echo-owner-truth-context-parity-view-state-v1",
                domain,
                version,
                String(selected),
                String(filtered),
                String(ranking),
                String(sourceCount),
                String(fallbackCount),
            ].joined(separator: "|")
        )
    }
}

/// Incremental application coordinator for Echo business requests.
/// Runtime digital-human/audio lifecycles intentionally remain outside this seam.
final class EchoApplicationCoordinator {
    private struct OwnerTruthContextParityPendingObservation {
        let lease: EchoOwnerTruthContextParityLease
        var legacy: EchoOwnerTruthContextParityLegacyObservation?
        var ownerTruth: EchoOwnerTruthContextParityShadowObservation?
    }

    private var nextContextBuildGeneration: UInt64 = 0
    private var nextOwnerTruthContextShadowGeneration: UInt64 = 0
    private var nextOwnerTruthContextShadowCompareGeneration: UInt64 = 0
    private var nextOwnerTruthContextParityGeneration: UInt64 = 0
    private let contextBuildTransport: EchoContextBuildTransport
    private let ownerTruthContextShadowTransport: EchoOwnerTruthContextShadowTransport
    private let ownerTruthContextShadowCompareTransport: EchoOwnerTruthContextShadowCompareTransport
    private let accountLeaseValidator: (AccountLease, AccountLeaseCheckpoint) -> AccountLeaseValidationDecision
    private let ownerTruthContextCitationQAEnabled: () -> Bool
    private let ownerTruthMigrationParityQAEnabled: () -> Bool
    private(set) var activeContextBuildLease: EchoContextBuildLease?
    private var deliveredContextBuildLease: EchoContextBuildLease?
    private(set) var activeOwnerTruthContextShadowLease: EchoOwnerTruthContextShadowLease?
    private(set) var activeOwnerTruthContextShadowCompareLease: EchoOwnerTruthContextShadowCompareLease?
    private(set) var activeOwnerTruthContextParityLease: EchoOwnerTruthContextParityLease?
    private var ownerTruthContextParityPendingObservation: OwnerTruthContextParityPendingObservation?

    init(
        contextBuildTransport: EchoContextBuildTransport = DreamJourneyBackendClient.shared,
        ownerTruthContextShadowTransport: EchoOwnerTruthContextShadowTransport = DreamJourneyBackendClient.shared,
        ownerTruthContextShadowCompareTransport: EchoOwnerTruthContextShadowCompareTransport = DreamJourneyBackendClient.shared,
        accountLeaseValidator: @escaping (AccountLease, AccountLeaseCheckpoint) -> AccountLeaseValidationDecision = { lease, checkpoint in
            AccountLeaseRuntime.shared.validate(lease, at: checkpoint)
        },
        ownerTruthContextCitationQAEnabled: @escaping () -> Bool = {
            OwnerTruthContextCitationQAGate.isEnabled
        },
        ownerTruthMigrationParityQAEnabled: @escaping () -> Bool = {
            OwnerTruthMigrationParityQAGate.isEnabled
        }
    ) {
        self.contextBuildTransport = contextBuildTransport
        self.ownerTruthContextShadowTransport = ownerTruthContextShadowTransport
        self.ownerTruthContextShadowCompareTransport = ownerTruthContextShadowCompareTransport
        self.accountLeaseValidator = accountLeaseValidator
        self.ownerTruthContextCitationQAEnabled = ownerTruthContextCitationQAEnabled
        self.ownerTruthMigrationParityQAEnabled = ownerTruthMigrationParityQAEnabled
    }

    func requiresStrictContextAuthority(for identity: EchoKnowledgeContextIdentity) -> Bool {
        contextBuildTransport.requiresStrictOwnerTruthContextAuthority(
            userId: identity.userId,
            personaScope: identity.personaScope,
            digitalHumanId: identity.digitalHumanId
        )
    }

    @discardableResult
    func beginContextBuild(
        turnID: String,
        expectedIdentity: EchoKnowledgeContextIdentity,
        accountLease: AccountLease? = nil
    ) -> EchoContextBuildLease {
        nextContextBuildGeneration &+= 1
        let lease = EchoContextBuildLease(
            generation: nextContextBuildGeneration,
            turnID: turnID,
            expectedIdentity: expectedIdentity,
            accountLease: accountLease
        )
        activeContextBuildLease = lease
        deliveredContextBuildLease = nil
        return lease
    }

    @discardableResult
    func invalidateContextBuild() -> EchoContextBuildLease? {
        let invalidatedLease = activeContextBuildLease
        activeContextBuildLease = nil
        deliveredContextBuildLease = nil
        invalidateOwnerTruthContextShadow()
        invalidateOwnerTruthContextShadowCompare()
        invalidateOwnerTruthContextParity()
        return invalidatedLease
    }

    func isCurrent(_ lease: EchoContextBuildLease) -> Bool {
        activeContextBuildLease == lease
    }

    /// A provider may incorrectly invoke one request completion more than once.
    /// Keep the active lease available to the controller's paired QA observers,
    /// but permit only its first terminal Context delivery.
    private func claimContextBuildDelivery(_ lease: EchoContextBuildLease) -> Bool {
        guard isCurrent(lease), deliveredContextBuildLease != lease else {
            return false
        }
        deliveredContextBuildLease = lease
        return true
    }

    @discardableResult
    func invalidateOwnerTruthContextShadow() -> EchoOwnerTruthContextShadowLease? {
        let invalidatedLease = activeOwnerTruthContextShadowLease
        activeOwnerTruthContextShadowLease = nil
        return invalidatedLease
    }

    func isCurrent(_ lease: EchoOwnerTruthContextShadowLease) -> Bool {
        activeOwnerTruthContextShadowLease == lease
    }

    @discardableResult
    func invalidateOwnerTruthContextShadowCompare() -> EchoOwnerTruthContextShadowCompareLease? {
        let invalidatedLease = activeOwnerTruthContextShadowCompareLease
        activeOwnerTruthContextShadowCompareLease = nil
        return invalidatedLease
    }

    func isCurrent(_ lease: EchoOwnerTruthContextShadowCompareLease) -> Bool {
        activeOwnerTruthContextShadowCompareLease == lease
    }

    /// Starts a second, independent QA-only fence for a live legacy/V4 Context
    /// comparison. Both source reads remain observational; the returned report
    /// is never allowed to select the public Echo response source.
    @discardableResult
    func beginOwnerTruthContextParity(
        turnID: String,
        query: String,
        accountLease: AccountLease,
        expectedIdentity: EchoKnowledgeContextIdentity
    ) -> EchoOwnerTruthContextParityLease? {
        guard ownerTruthContextCitationQAEnabled(),
              ownerTruthMigrationParityQAEnabled(),
              expectedIdentity.isPersonal,
              expectedIdentity.userId == accountLease.subjectId else {
            return nil
        }
        let normalizedVaultID = accountLease.vaultId.trimmingCharacters(in: .whitespacesAndNewlines)
        let fingerprint = OwnerTruthContextCitationTraceSummary.queryFingerprint(for: query)
        guard !normalizedVaultID.isEmpty,
              let queryHash = fingerprint.hash,
              fingerprint.length > 0 else {
            return nil
        }

        invalidateOwnerTruthContextParity()
        nextOwnerTruthContextParityGeneration &+= 1
        let lease = EchoOwnerTruthContextParityLease(
            generation: nextOwnerTruthContextParityGeneration,
            turnID: turnID,
            expectedIdentity: expectedIdentity,
            accountSubjectID: accountLease.subjectId,
            vaultID: normalizedVaultID,
            requestIntent: "echo_chat",
            queryHash: queryHash,
            queryLength: fingerprint.length
        )
        activeOwnerTruthContextParityLease = lease
        ownerTruthContextParityPendingObservation = OwnerTruthContextParityPendingObservation(
            lease: lease,
            legacy: nil,
            ownerTruth: nil
        )
        return lease
    }

    @discardableResult
    func invalidateOwnerTruthContextParity() -> EchoOwnerTruthContextParityLease? {
        let invalidatedLease = activeOwnerTruthContextParityLease
        activeOwnerTruthContextParityLease = nil
        ownerTruthContextParityPendingObservation = nil
        return invalidatedLease
    }

    @discardableResult
    func invalidateOwnerTruthContextParity(
        matching lease: EchoOwnerTruthContextParityLease
    ) -> Bool {
        guard activeOwnerTruthContextParityLease == lease else {
            return false
        }
        _ = invalidateOwnerTruthContextParity()
        return true
    }

    func isCurrent(_ lease: EchoOwnerTruthContextParityLease) -> Bool {
        activeOwnerTruthContextParityLease == lease
    }

    /// Records only a value-minimized legacy packet observation. The caller
    /// still independently owns the public Context Packet and DialogEngine.
    func recordOwnerTruthContextParityLegacy(
        _ packet: EchoContextPacket,
        contextBuildLease: EchoContextBuildLease,
        parityLease: EchoOwnerTruthContextParityLease
    ) -> EchoOwnerTruthContextParityQAEvidenceReadout? {
        guard isCurrent(contextBuildLease),
              isCurrent(parityLease),
              contextBuildLease.turnID == parityLease.turnID,
              contextBuildLease.expectedIdentity == parityLease.expectedIdentity,
              EchoKnowledgeContextPolicy.responseIdentityMatches(
                  expected: parityLease.expectedIdentity,
                  responseUserId: packet.userId,
                  responsePersonaScope: packet.personaScope,
                  responseDigitalHumanId: packet.digitalHumanId
              ),
              packet.intent == parityLease.requestIntent,
              packet.requestCorrelation?.matches(
                  intent: parityLease.requestIntent,
                  queryHash: parityLease.queryHash,
                  queryLength: parityLease.queryLength
              ) == true,
              var pending = ownerTruthContextParityPendingObservation,
              pending.lease == parityLease else {
            _ = invalidateOwnerTruthContextParity(matching: parityLease)
            return nil
        }
        pending.legacy = EchoOwnerTruthContextParityLegacyObservation(packet: packet)
        ownerTruthContextParityPendingObservation = pending
        return completeOwnerTruthContextParityIfReady()
    }

    /// The shadow callback has already passed its own request-generation fence;
    /// this method adds the pair fence and rejects any uncorrelated summary.
    func recordOwnerTruthContextParityShadow(
        _ summary: OwnerTruthContextCitationTraceSummary,
        parityLease: EchoOwnerTruthContextParityLease
    ) -> EchoOwnerTruthContextParityQAEvidenceReadout? {
        guard isCurrent(parityLease),
              summary.queryHash == parityLease.queryHash,
              summary.queryLength == parityLease.queryLength,
              var pending = ownerTruthContextParityPendingObservation,
              pending.lease == parityLease else {
            _ = invalidateOwnerTruthContextParity(matching: parityLease)
            return nil
        }
        pending.ownerTruth = EchoOwnerTruthContextParityShadowObservation(summary: summary)
        ownerTruthContextParityPendingObservation = pending
        return completeOwnerTruthContextParityIfReady()
    }

    private func completeOwnerTruthContextParityIfReady() -> EchoOwnerTruthContextParityQAEvidenceReadout? {
        guard let pending = ownerTruthContextParityPendingObservation,
              activeOwnerTruthContextParityLease == pending.lease,
              let legacy = pending.legacy,
              let ownerTruth = pending.ownerTruth else {
            return nil
        }
        _ = invalidateOwnerTruthContextParity()
        return try? EchoOwnerTruthContextParityAdapter.compare(
            lease: pending.lease,
            legacy: legacy,
            ownerTruth: ownerTruth,
            qaGateEnabled: ownerTruthContextCitationQAEnabled()
                && ownerTruthMigrationParityQAEnabled()
        )
    }

    @discardableResult
    func requestContextBuild(
        turnID: String,
        query: String,
        expectedIdentity: EchoKnowledgeContextIdentity,
        accountLease: AccountLease,
        lifecycleMode: DigitalHumanMode,
        viewerFamilyMemberID: String?,
        completion: @escaping (EchoContextBuildLease, EchoContextBuildDelivery) -> Void
    ) -> EchoContextBuildLease? {
        guard contextBuildTransport.isContextBuildConfigured,
              accountLeaseValidator(accountLease, .request).allowed else {
            return nil
        }
        invalidateOwnerTruthContextShadow()
        let lease = beginContextBuild(
            turnID: turnID,
            expectedIdentity: expectedIdentity,
            accountLease: accountLease
        )
        contextBuildTransport.buildEchoContextPacket(
            userId: expectedIdentity.userId,
            query: query,
            personaScope: expectedIdentity.personaScope,
            digitalHumanId: expectedIdentity.digitalHumanId,
            lifecycleMode: lifecycleMode,
            viewerFamilyMemberID: viewerFamilyMemberID
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.claimContextBuildDelivery(lease) else {
                    return
                }
                let authorityDecision = self.accountLeaseValidator(accountLease, .runtime)
                guard authorityDecision.allowed else {
                    _ = self.invalidateContextBuild()
                    completion(
                        lease,
                        .authorityInvalidated(
                            EchoContextBuildAuthorityInvalidation(
                                checkpoint: authorityDecision.checkpoint,
                                reason: authorityDecision.reason
                            )
                        )
                    )
                    return
                }
                switch result {
                case .success(let packet):
                    guard EchoKnowledgeContextPolicy.responseIdentityMatches(
                        expected: lease.expectedIdentity,
                        responseUserId: packet.userId,
                        responsePersonaScope: packet.personaScope,
                        responseDigitalHumanId: packet.digitalHumanId
                    ) else {
                        completion(
                            lease,
                            .identityMismatch(
                                EchoContextBuildIdentityMismatch(
                                    expectedIdentity: lease.expectedIdentity,
                                    responseUserId: packet.userId,
                                    responsePersonaScope: packet.personaScope,
                                    responseDigitalHumanId: packet.digitalHumanId
                                )
                            )
                        )
                        return
                    }
                    completion(lease, .success(packet))
                case .failure(let error):
                    completion(lease, .failure(error))
                }
            }
        }
        return lease
    }

    /// Starts a value-free Owner Truth Context observation for an active owner
    /// only.  Family/persona contexts stay out of this QA cohort until their
    /// independent grants and read policy are ready.  This method never changes
    /// the public Context Packet or any DialogEngine input.
    @discardableResult
    func requestOwnerTruthContextShadow(
        turnID: String,
        query: String,
        accountLease: AccountLease,
        expectedIdentity: EchoKnowledgeContextIdentity,
        completion: @escaping (EchoOwnerTruthContextShadowLease, EchoOwnerTruthContextShadowDelivery) -> Void
    ) -> EchoOwnerTruthContextShadowLease? {
        guard ownerTruthContextShadowTransport.isOwnerTruthContextCitationQAConfigured,
              expectedIdentity.userId == accountLease.subjectId,
              expectedIdentity.isPersonal,
              let vaultID = OwnerTruthVaultID(accountLease.vaultId) else {
            return nil
        }

        invalidateOwnerTruthContextShadow()
        nextOwnerTruthContextShadowGeneration &+= 1
        let lease = EchoOwnerTruthContextShadowLease(
            generation: nextOwnerTruthContextShadowGeneration,
            turnID: turnID,
            expectedIdentity: expectedIdentity,
            vaultID: vaultID
        )
        activeOwnerTruthContextShadowLease = lease
        ownerTruthContextShadowTransport.observeOwnerTruthContextShadow(
            vaultID: vaultID,
            expectedOwnerSubjectID: accountLease.subjectId,
            query: query
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.isCurrent(lease) else {
                    return
                }
                switch result {
                case .success(let summary):
                    guard summary.matchesSubmittedQuery(query) else {
                        completion(
                            lease,
                            .failure(EchoOwnerTruthContextShadowCorrelationError.queryMismatch)
                        )
                        return
                    }
                    completion(lease, .success(summary))
                case .failure(let error):
                    completion(lease, .failure(error))
                }
            }
        }
        return lease
    }

    /// Requests the server-side same-request comparison as a third QA-only
    /// observation. It is independently fenced, so a late compare callback can
    /// never block, retry, or replace the public Context packet or shadow trace.
    @discardableResult
    func requestOwnerTruthContextShadowCompare(
        turnID: String,
        query: String,
        accountLease: AccountLease,
        expectedIdentity: EchoKnowledgeContextIdentity,
        completion: @escaping (EchoOwnerTruthContextShadowCompareLease, EchoOwnerTruthContextShadowCompareDelivery) -> Void
    ) -> EchoOwnerTruthContextShadowCompareLease? {
        let fingerprint = OwnerTruthContextCitationTraceSummary.queryFingerprint(for: query)
        guard ownerTruthContextCitationQAEnabled(),
              ownerTruthMigrationParityQAEnabled(),
              ownerTruthContextShadowCompareTransport.isOwnerTruthContextCitationQAConfigured,
              accountLeaseValidator(accountLease, .request).allowed,
              expectedIdentity.userId == accountLease.subjectId,
              expectedIdentity.isPersonal,
              let vaultID = OwnerTruthVaultID(accountLease.vaultId),
              fingerprint.hash != nil,
              fingerprint.length > 0 else {
            return nil
        }

        invalidateOwnerTruthContextShadowCompare()
        nextOwnerTruthContextShadowCompareGeneration &+= 1
        let lease = EchoOwnerTruthContextShadowCompareLease(
            generation: nextOwnerTruthContextShadowCompareGeneration,
            turnID: turnID,
            expectedIdentity: expectedIdentity,
            vaultID: vaultID
        )
        activeOwnerTruthContextShadowCompareLease = lease
        ownerTruthContextShadowCompareTransport.compareOwnerTruthContextShadow(
            vaultID: vaultID,
            expectedOwnerSubjectID: accountLease.subjectId,
            intent: "echo_chat",
            query: query
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.isCurrent(lease) else {
                    return
                }
                guard self.accountLeaseValidator(accountLease, .runtime).allowed else {
                    _ = self.invalidateOwnerTruthContextShadowCompare()
                    return
                }
                switch result {
                case .success(let comparison):
                    guard comparison.requestCorrelation.intent == "echo_chat",
                          comparison.requestCorrelationMatches else {
                        _ = self.invalidateOwnerTruthContextShadowCompare()
                        completion(
                            lease,
                            .failure(EchoOwnerTruthContextShadowCorrelationError.queryMismatch)
                        )
                        return
                    }
                    _ = self.invalidateOwnerTruthContextShadowCompare()
                    completion(lease, .success(comparison))
                case .failure(let error):
                    _ = self.invalidateOwnerTruthContextShadowCompare()
                    completion(lease, .failure(error))
                }
            }
        }
        return lease
    }
}

final class EchoViewModel {
    private let contextStore: DigitalHumanContextStore
    private let memoryManager: ConversationMemoryManager
    private let archiveContextStatusProvider: () -> EchoArchiveContextStatus
    private let accountLeaseRuntime: AccountLeaseRuntimePort
    private let delayedReplyStore: EchoDelayedReplyStore
    private let delayedReplyCallsiteScopeStore: EchoDelayedReplyCallsiteScopeStore
    private let delayedReplyNotificationScheduler: EchoDelayedReplyNotificationScheduler
    private let delayedReplyAnswerReadClient: EchoDelayedReplyAnswerReadClient
    private let delayedReplyAnswerReconciliationEnabled: () -> Bool
    private let echoReplyMessageStore: EchoReplyMessageStore

    private(set) var context: DigitalHumanContext
    private(set) var archiveContextStatus: EchoArchiveContextStatus = .empty
    private(set) var state: EchoInteractionState = .idle
    private(set) var pendingDelayedReply: EchoDelayedReply?
    private(set) var pendingDelayedReplyContext: EchoDelayedReplyCallsiteContext?
    private var currentSessionUserTurnCount = 0
    private var turnIntentReducer = EchoTurnIntentReducer()
    private var delayedReplyAnswerReconciliationOperationID: String?

    var turnPhase: EchoTurnPhase { turnIntentReducer.phase }

    var onStateChange: ((EchoInteractionState) -> Void)?
    var onTranscriptAppend: ((String, Bool) -> Void)?
    var onArchiveContextStatusChange: ((EchoArchiveContextStatus) -> Void)?
    var isWaitingForDelayedReply: Bool {
        switch state {
        case .waitingReply, .awaitingReplyDelivery:
            return true
        default:
            return false
        }
    }
    var neutralSafetyDecision: EchoSafetyDecision? {
        guard case .neutralSafety(let decision) = state else { return nil }
        return decision
    }
    var isNeutralSafetyMode: Bool {
        neutralSafetyDecision != nil
    }

    init(
        contextStore: DigitalHumanContextStore = .shared,
        memoryManager: ConversationMemoryManager = .shared,
        archiveContextStatusProvider: @escaping () -> EchoArchiveContextStatus = EchoViewModel.currentArchiveContextStatus,
        accountLeaseRuntime: AccountLeaseRuntimePort = AccountLeaseRuntime.shared,
        delayedReplyStore: EchoDelayedReplyStore = .shared,
        delayedReplyCallsiteScopeStore: EchoDelayedReplyCallsiteScopeStore? = nil,
        delayedReplyNotificationScheduler: EchoDelayedReplyNotificationScheduler = .shared,
        delayedReplyAnswerReadClient: EchoDelayedReplyAnswerReadClient = DreamJourneyBackendClient.shared,
        delayedReplyAnswerReconciliationEnabled: @escaping () -> Bool = {
            EchoDelayedReplyAnswerReconciliationQAGate.isEnabled
        },
        echoReplyMessageStore: EchoReplyMessageStore = .shared
    ) {
        self.contextStore = contextStore
        self.memoryManager = memoryManager
        self.archiveContextStatusProvider = archiveContextStatusProvider
        self.accountLeaseRuntime = accountLeaseRuntime
        self.delayedReplyStore = delayedReplyStore
        self.delayedReplyCallsiteScopeStore = delayedReplyCallsiteScopeStore
            ?? EchoDelayedReplyCallsiteScopeStore(accountLeaseRuntime: accountLeaseRuntime)
        self.delayedReplyNotificationScheduler = delayedReplyNotificationScheduler
        self.delayedReplyAnswerReadClient = delayedReplyAnswerReadClient
        self.delayedReplyAnswerReconciliationEnabled = delayedReplyAnswerReconciliationEnabled
        self.echoReplyMessageStore = echoReplyMessageStore
        self.context = contextStore.current
    }

    func prepareVoiceInteraction() {
        context = contextStore.current
        memoryManager.refreshForCurrentContext()
        refreshArchiveContextStatus()
        _ = applyTurnIntent(.prepareVoiceInteraction, state: .starting)
    }

    @discardableResult
    func beginVoiceInteraction() -> Bool {
        context = contextStore.current
        memoryManager.refreshForCurrentContext()
        refreshArchiveContextStatus()
        return applyTurnIntent(.voiceCaptureStarted, state: .listening)
    }

    @discardableResult
    func finishUserVoice(text: String) -> Bool {
        guard let accountLease = accountLeaseRuntime.capture(forSubjectId: nil) else {
            _ = applyTurnIntent(.failure, state: .error("账号状态已变化，请重新进入回响"))
            return false
        }
        return finishUserVoice(
            text: text,
            accountLease: accountLease,
            resourceOwnerId: accountLease.subjectId,
            roleContextKey: Self.roleContextKey(for: contextStore.current)
        )
    }

    @discardableResult
    func finishUserVoice(
        text: String,
        accountLease: AccountLease,
        resourceOwnerId: String,
        roleContextKey: String,
        replayingQuestion: Bool = false,
        allowsDelayedReply: Bool = true
    ) -> Bool {
        guard accountLeaseRuntime.validate(accountLease, at: .request).allowed else {
            return false
        }
        let normalizedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedText.isEmpty else {
            _ = applyTurnIntent(.failure, state: .error("刚才没有听清，可以再说一次"))
            return false
        }

        let safetyDecision = EchoSafetyPolicy.evaluate(text: normalizedText)
        guard !safetyDecision.isCrisis else {
            enterNeutralSafetyMode(
                safetyDecision,
                userText: normalizedText,
                accountLease: accountLease
            )
            return false
        }

        if replayingQuestion {
            return applyTurnIntent(.userTurnAccepted, state: .thinking)
        }
        let nextUserTurnCount = currentSessionUserTurnCount + 1
        let delayedReplyTrigger: EchoDelayedReplyTrigger?
        if allowsDelayedReply && EchoReplyPacingPolicy.shouldWaitForReply(
            afterUserTurnCount: nextUserTurnCount,
            userText: normalizedText
        ) {
            delayedReplyTrigger = EchoReplyPacingPolicy.triggerForWait(
                afterUserTurnCount: nextUserTurnCount,
                userText: normalizedText
            )
        } else {
            delayedReplyTrigger = nil
        }
        let acceptedIntent: EchoTurnIntent = delayedReplyTrigger == nil
            ? .userTurnAccepted
            : .delayedReplyScheduled
        guard turnIntentReducer.accepts(acceptedIntent) else {
            return false
        }

        memoryManager.refreshForCurrentContext()
        refreshArchiveContextStatus()
        memoryManager.recordUserTurn(text: normalizedText)
        onTranscriptAppend?(normalizedText, true)
        currentSessionUserTurnCount = nextUserTurnCount

        if let waitTrigger = delayedReplyTrigger {
            let wait = EchoReplyPacingPolicy.replyDelayMinutes(
                forCompletedSessionCount: memoryManager.currentMemory.sessionCount
            )
            let now = Date()
            let delayedReply = EchoDelayedReply(
                id: UUID().uuidString,
                scheduledAt: now,
                deliverAt: now.addingTimeInterval(TimeInterval(wait * 60)),
                minutes: wait,
                userTurnCount: currentSessionUserTurnCount,
                trigger: waitTrigger
            )
            guard let callsiteContext = EchoDelayedReplyCallsiteContext(
                accountLease: accountLease,
                resourceOwnerId: resourceOwnerId,
                operationId: delayedReply.id,
                roleContextKey: roleContextKey
            ), delayedReplyStore.save(
                delayedReply,
                resourceOwnerId: callsiteContext.resourceOwnerId,
                operationId: callsiteContext.operationId,
                accountLease: callsiteContext.accountLease
            ) else {
                _ = applyTurnIntent(.failure, state: .error("等待回信保存失败，请稍后重试"))
                return false
            }
            guard delayedReplyCallsiteScopeStore.save(callsiteContext) else {
                _ = delayedReplyStore.clear(
                    resourceOwnerId: callsiteContext.resourceOwnerId,
                    operationId: callsiteContext.operationId,
                    accountLease: callsiteContext.accountLease
                )
                _ = applyTurnIntent(.failure, state: .error("等待回信保存失败，请稍后重试"))
                return false
            }
            pendingDelayedReply = delayedReply
            pendingDelayedReplyContext = callsiteContext
            return applyTurnIntent(.delayedReplyScheduled, state: .waitingReply(minutes: wait))
        }

        return applyTurnIntent(.userTurnAccepted, state: .thinking)
    }

    @discardableResult
    func receiveAIReply(_ text: String, deferTranscript: Bool = false) -> Bool {
        guard !isNeutralSafetyMode else { return false }
        let normalizedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedText.isEmpty,
              applyTurnIntent(.replyStarted, state: .speaking) else { return false }

        if !deferTranscript { recordDeliveredReply(normalizedText) }
        return true
    }

    func recordDeliveredReply(_ text: String, appendTranscript: Bool = true) {
        memoryManager.refreshForCurrentContext()
        memoryManager.recordAITurn(text: text)
        if appendTranscript { onTranscriptAppend?(text, false) }
    }

    @discardableResult
    func resumeVoiceInteractionAfterReplyInterruption(accountLease: AccountLease) -> Bool {
        guard !isNeutralSafetyMode,
              accountLeaseRuntime.validate(accountLease, at: .runtime).allowed else {
            return false
        }
        return applyTurnIntent(.replyInterrupted, state: .listening)
    }

    @discardableResult
    func markReplyDelivered(accountLease: AccountLease) -> Bool {
        guard !isNeutralSafetyMode else { return false }
        guard accountLeaseRuntime.validate(accountLease, at: .commit).allowed,
              turnIntentReducer.accepts(.replyDelivered) else { return false }
        if let callsiteContext = pendingDelayedReplyContext {
            guard callsiteContext.accountLease == accountLease,
                  retirePendingDelayedReply(callsiteContext) else {
                return false
            }
        }
        pendingDelayedReply = nil
        pendingDelayedReplyContext = nil
        return applyTurnIntent(.replyDelivered, state: .replied)
    }

    @discardableResult
    func markReplyDelivered() -> Bool {
        guard let accountLease = accountLeaseRuntime.capture(forSubjectId: nil) else { return false }
        return markReplyDelivered(accountLease: accountLease)
    }

    /// Reconciles a locally due delayed reply only after the server returns a
    /// completed private Answer with its matching redacted Inbox receipt. This
    /// stays behind a QA launch argument until the worker and deployed
    /// Postgres gates are complete.
    func reconcilePendingDelayedReplyAnswerIfQAGated(
        accountLease: AccountLease,
        roleContextKey: String,
        completion: @escaping (EchoDelayedReplyAnswerReconciliationOutcome) -> Void
    ) {
        guard delayedReplyAnswerReconciliationEnabled() else {
            completion(.disabled)
            return
        }
        guard accountLeaseRuntime.validate(accountLease, at: .request).allowed,
              case .awaitingReplyDelivery = state,
              let delayedReply = pendingDelayedReply,
              let callsiteContext = pendingDelayedReplyContext,
              callsiteContext.accountLease == accountLease,
              callsiteContext.resourceOwnerId == accountLease.subjectId,
              callsiteContext.operationId == delayedReply.id,
              callsiteContext.roleContextKey == roleContextKey,
              matchesPendingDelayedReplyContext(callsiteContext),
              delayedReplyAnswerReconciliationOperationID == nil else {
            completion(.notEligible)
            return
        }

        delayedReplyAnswerReconciliationOperationID = delayedReply.id

        delayedReplyAnswerReadClient.fetchEchoDelayedReplyAnswer(
            userID: callsiteContext.resourceOwnerId,
            delayedReplyID: delayedReply.id
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                defer {
                    if self.delayedReplyAnswerReconciliationOperationID == delayedReply.id {
                        self.delayedReplyAnswerReconciliationOperationID = nil
                    }
                }
                guard self.accountLeaseRuntime.validate(accountLease, at: .commit).allowed,
                      self.matchesPendingDelayedReplyContext(callsiteContext),
                      self.pendingDelayedReply?.id == delayedReply.id,
                      self.pendingDelayedReplyContext?.roleContextKey == roleContextKey,
                      case .awaitingReplyDelivery = self.state else {
                    completion(.staleScope)
                    return
                }

                switch result {
                case .failure(let error):
                    completion(Self.reconciliationOutcome(for: error))
                case .success(let answerContract):
                    guard answerContract.userID == callsiteContext.resourceOwnerId,
                          answerContract.delayedReplyID == delayedReply.id else {
                        completion(.staleScope)
                        return
                    }
                    guard self.echoReplyMessageStore.saveArrivedReply(
                        id: delayedReply.id,
                        sourceAnswerID: answerContract.answer.answerID,
                        deliverAt: answerContract.answer.completedAt,
                        trigger: delayedReply.trigger.rawValue,
                        accountLease: accountLease,
                        resourceOwnerId: callsiteContext.resourceOwnerId,
                        operationId: callsiteContext.operationId
                    ) else {
                        completion(.inboxCommitFailed)
                        return
                    }
                    guard self.markReplyDelivered(accountLease: accountLease) else {
                        _ = self.echoReplyMessageStore.removeArrivedReply(
                            id: delayedReply.id,
                            accountLease: accountLease,
                            resourceOwnerId: callsiteContext.resourceOwnerId,
                            operationId: callsiteContext.operationId
                        )
                        completion(.staleScope)
                        return
                    }

                    self.delayedReplyNotificationScheduler.cancelPendingDelayedReply(
                        resourceOwnerId: callsiteContext.resourceOwnerId,
                        operationId: callsiteContext.operationId,
                        accountLease: accountLease
                    )
                    self.memoryManager.refreshForCurrentContext()
                    self.memoryManager.recordAITurn(text: answerContract.answer.body)
                    self.onTranscriptAppend?(answerContract.answer.body, false)
                    completion(.delivered(answerID: answerContract.answer.answerID))
                }
            }
        }
    }

    func resetToIdle(accountLease: AccountLease) {
        guard accountLeaseRuntime.validate(accountLease, at: .commit).allowed else { return }
        if let callsiteContext = pendingDelayedReplyContext {
            guard callsiteContext.accountLease == accountLease,
                  retirePendingDelayedReply(callsiteContext) else {
                return
            }
        }
        currentSessionUserTurnCount = 0
        pendingDelayedReply = nil
        pendingDelayedReplyContext = nil
        _ = applyTurnIntent(.reset, state: .idle)
    }

    func resetToIdle() {
        guard let accountLease = accountLeaseRuntime.capture(forSubjectId: nil) else { return }
        resetToIdle(accountLease: accountLease)
    }

    func resetTransientStateForAccountRebind() {
        context = contextStore.current
        currentSessionUserTurnCount = 0
        pendingDelayedReply = nil
        pendingDelayedReplyContext = nil
        _ = applyTurnIntent(.reset, state: .idle)
    }

    func fail(_ message: String) {
        guard !isNeutralSafetyMode else { return }
        _ = applyTurnIntent(.failure, state: .error(message))
    }

    func retryAfterError() {
        guard case .error = state else { return }
        _ = applyTurnIntent(.retry, state: .idle)
    }

    static func replyDelayMinutes(for sessionCount: Int) -> Int {
        EchoReplyPacingPolicy.replyDelayMinutes(forCompletedSessionCount: sessionCount)
    }

    private static func currentArchiveContextStatus() -> EchoArchiveContextStatus {
        let snapshot = MemoryArchiveRepository.shared.contextSnapshot()
        return EchoArchiveContextStatus(
            totalItemCount: snapshot.totalItemCount,
            availableItemCount: snapshot.availableItemCount
        )
    }

    func refreshArchiveContextStatus() {
        guard !isNeutralSafetyMode else { return }
        context = contextStore.current
        if context.isSelfAssistant || context.mode == .silent {
            setArchiveStatus(.empty)
            return
        }
        memoryManager.refreshForCurrentContext()
        let providedStatus = archiveContextStatusProvider()
        archiveContextStatus = EchoArchiveContextStatus(
            totalItemCount: providedStatus.totalItemCount,
            availableItemCount: providedStatus.availableItemCount,
            mode: context.mode
        )
        onArchiveContextStatusChange?(archiveContextStatus)
    }

    func displayPersonalCitations(_ count: Int) {
        guard context.isSelfAssistant else { return }
        setArchiveStatus(.personal(count: count, mode: context.mode))
    }

    private func setArchiveStatus(_ status: EchoArchiveContextStatus) {
        guard status != archiveContextStatus else { return }
        archiveContextStatus = status
        onArchiveContextStatusChange?(status)
    }

    @discardableResult
    func restoreStoredDelayedReplyIfAvailable(
        accountLease: AccountLease,
        resourceOwnerId: String,
        roleContextKey: String,
        now: Date = Date()
    ) -> Bool {
        guard accountLeaseRuntime.validate(accountLease, at: .request).allowed,
              let callsiteContext = delayedReplyCallsiteScopeStore.load(
                  accountLease: accountLease,
                  resourceOwnerId: resourceOwnerId,
                  roleContextKey: roleContextKey
              ),
              let delayedReply = delayedReplyStore.load(
                  resourceOwnerId: callsiteContext.resourceOwnerId,
                  operationId: callsiteContext.operationId,
                  accountLease: callsiteContext.accountLease
              ),
              delayedReply.id == callsiteContext.operationId else {
            return false
        }

        if delayedReply.deliverAt <= now {
            pendingDelayedReply = delayedReply
            pendingDelayedReplyContext = callsiteContext
            return applyTurnIntent(.delayedReplyDue, state: .awaitingReplyDelivery)
        }

        let remainingMinutes = max(1, Int(ceil(delayedReply.deliverAt.timeIntervalSince(now) / 60)))
        guard turnIntentReducer.accepts(.delayedReplyRestored) else {
            return false
        }
        pendingDelayedReply = delayedReply
        pendingDelayedReplyContext = callsiteContext
        _ = applyTurnIntent(.delayedReplyRestored, state: .waitingReply(minutes: remainingMinutes))
        return true
    }

    func restoreStoredDelayedReplyIfAvailable(now: Date = Date()) -> Bool {
        guard let accountLease = accountLeaseRuntime.capture(forSubjectId: nil) else {
            return false
        }
        return restoreStoredDelayedReplyIfAvailable(
            accountLease: accountLease,
            resourceOwnerId: accountLease.subjectId,
            roleContextKey: Self.roleContextKey(for: contextStore.current),
            now: now
        )
    }

    func matchesPendingDelayedReplyContext(
        _ callsiteContext: EchoDelayedReplyCallsiteContext
    ) -> Bool {
        pendingDelayedReplyContext == callsiteContext
            && pendingDelayedReply?.id == callsiteContext.operationId
            && accountLeaseRuntime.validate(callsiteContext.accountLease, at: .runtime).allowed
    }

    private func updateState(_ newState: EchoInteractionState) {
        state = newState
        onStateChange?(newState)
    }

    @discardableResult
    private func applyTurnIntent(
        _ intent: EchoTurnIntent,
        state: EchoInteractionState
    ) -> Bool {
        let transition = turnIntentReducer.reduce(intent)
        guard transition.accepted else { return false }
        updateState(state)
        return true
    }

    private func enterNeutralSafetyMode(
        _ decision: EchoSafetyDecision,
        userText: String,
        accountLease: AccountLease
    ) {
        if let callsiteContext = pendingDelayedReplyContext,
           callsiteContext.accountLease == accountLease {
            delayedReplyNotificationScheduler.cancelPendingDelayedReply(
                resourceOwnerId: callsiteContext.resourceOwnerId,
                operationId: callsiteContext.operationId,
                accountLease: callsiteContext.accountLease
            )
            _ = retirePendingDelayedReply(callsiteContext)
        }
        pendingDelayedReply = nil
        pendingDelayedReplyContext = nil
        onTranscriptAppend?(userText, true)
        if let responseText = decision.responseText {
            onTranscriptAppend?(responseText, false)
        }
        _ = turnIntentReducer.reduce(.reset)
        updateState(.neutralSafety(decision))
    }

    private func retirePendingDelayedReply(
        _ callsiteContext: EchoDelayedReplyCallsiteContext
    ) -> Bool {
        guard matchesPendingDelayedReplyContext(callsiteContext),
              delayedReplyStore.clear(
                  resourceOwnerId: callsiteContext.resourceOwnerId,
                  operationId: callsiteContext.operationId,
                  accountLease: callsiteContext.accountLease
              ) else {
            return false
        }
        _ = delayedReplyCallsiteScopeStore.clear(callsiteContext)
        return true
    }

    private static func reconciliationOutcome(
        for error: Error
    ) -> EchoDelayedReplyAnswerReconciliationOutcome {
        guard case let DreamJourneyBackendClient.ClientError.backendError(_, context) = error else {
            return .serverReadFailed
        }
        switch context.code {
        case "echo_delayed_reply_answer_not_ready":
            return .serverAnswerNotReady
        case "echo_delayed_reply_answer_reconcile_required":
            return .serverReconciliationRequired
        default:
            return .serverReadFailed
        }
    }

    private static func roleContextKey(for context: DigitalHumanContext) -> String {
        [
            context.viewerUserId ?? "",
            context.ownerId.trimmingCharacters(in: .whitespacesAndNewlines),
            context.mode.rawValue,
            context.isSelfAssistant ? "self" : "family",
        ].joined(separator: "|")
    }
}

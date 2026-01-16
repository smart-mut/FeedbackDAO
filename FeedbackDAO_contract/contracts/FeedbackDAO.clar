;; title: FeedbackDAO
;; version: 1.0.0
;; summary: On-chain feedback aggregation protocol for application improvements
;; description: Token-weighted user voting and feature prioritization via oracle-fed usage analytics

;; traits
;;

;; token definitions
(define-fungible-token feedback-token)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_INPUT (err u103))
(define-constant ERR_VOTING_CLOSED (err u104))
(define-constant ERR_ALREADY_VOTED (err u105))
(define-constant ERR_INSUFFICIENT_TOKENS (err u106))
(define-constant ERR_ORACLE_ONLY (err u107))
(define-constant ERR_INVALID_STATUS (err u108))

;; Feature status constants
(define-constant STATUS_PROPOSED u0)
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_IMPLEMENTED u2)
(define-constant STATUS_REJECTED u3)

;; data vars
(define-data-var feature-id-nonce uint u0)
(define-data-var oracle-address principal CONTRACT_OWNER)
(define-data-var min-tokens-to-propose uint u100)
(define-data-var voting-period uint u1440) ;; blocks (~10 days at 10 min/block)
(define-data-var quorum-percentage uint u10) ;; 10% of total supply needed
(define-data-var total-usage-score uint u0)

;; data maps

;; Feature proposals
(define-map features
  { feature-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    category: (string-ascii 50),
    status: uint,
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    voting-ends-at: uint,
    usage-score: uint,
    priority-score: uint
  }
)

;; Track user votes per feature
(define-map user-votes
  { feature-id: uint, voter: principal }
  { vote-weight: uint, vote-direction: bool }
)

;; User token balances for voting weight
(define-map user-token-balance
  { user: principal }
  { balance: uint, locked: uint }
)

;; Usage analytics per feature (oracle-fed)
(define-map usage-analytics
  { feature-id: uint }
  {
    page-views: uint,
    user-interactions: uint,
    error-reports: uint,
    last-updated: uint
  }
)

;; User feedback submissions
(define-map user-feedback
  { feature-id: uint, user: principal }
  { feedback: (string-ascii 500), rating: uint, submitted-at: uint }
)

;; Category weights for prioritization
(define-map category-weights
  { category: (string-ascii 50) }
  { weight: uint }
)

;; public functions

;; Mint tokens to users (admin only)
(define-public (mint-tokens (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_INPUT)
    (try! (ft-mint? feedback-token amount recipient))
    (match (map-get? user-token-balance { user: recipient })
      existing (map-set user-token-balance
                { user: recipient }
                { balance: (+ (get balance existing) amount), locked: (get locked existing) })
      (map-set user-token-balance
        { user: recipient }
        { balance: amount, locked: u0 })
    )
    (ok true)
  )
)

;; Propose a new feature
(define-public (propose-feature
  (title (string-ascii 100))
  (description (string-ascii 500))
  (category (string-ascii 50)))
  (let
    (
      (new-id (+ (var-get feature-id-nonce) u1))
      (user-balance (default-to { balance: u0, locked: u0 } (map-get? user-token-balance { user: tx-sender })))
      (current-block stacks-block-height)
    )
    (asserts! (>= (get balance user-balance) (var-get min-tokens-to-propose)) ERR_INSUFFICIENT_TOKENS)
    (asserts! (> (len title) u0) ERR_INVALID_INPUT)

    (map-set features
      { feature-id: new-id }
      {
        proposer: tx-sender,
        title: title,
        description: description,
        category: category,
        status: STATUS_PROPOSED,
        votes-for: u0,
        votes-against: u0,
        created-at: current-block,
        voting-ends-at: (+ current-block (var-get voting-period)),
        usage-score: u0,
        priority-score: u0
      }
    )

    (map-set usage-analytics
      { feature-id: new-id }
      {
        page-views: u0,
        user-interactions: u0,
        error-reports: u0,
        last-updated: current-block
      }
    )

    (var-set feature-id-nonce new-id)
    (ok new-id)
  )
)

;; Vote on a feature (token-weighted)
(define-public (vote-on-feature (feature-id uint) (vote-for bool))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) ERR_NOT_FOUND))
      (user-balance (default-to { balance: u0, locked: u0 } (map-get? user-token-balance { user: tx-sender })))
      (available-tokens (- (get balance user-balance) (get locked user-balance)))
      (vote-weight available-tokens)
    )
    (asserts! (is-eq (get status feature) STATUS_PROPOSED) ERR_VOTING_CLOSED)
    (asserts! (<= stacks-block-height (get voting-ends-at feature)) ERR_VOTING_CLOSED)
    (asserts! (is-none (map-get? user-votes { feature-id: feature-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    (asserts! (> vote-weight u0) ERR_INSUFFICIENT_TOKENS)

    ;; Record vote
    (map-set user-votes
      { feature-id: feature-id, voter: tx-sender }
      { vote-weight: vote-weight, vote-direction: vote-for }
    )

    ;; Update feature votes
    (if vote-for
      (map-set features
        { feature-id: feature-id }
        (merge feature { votes-for: (+ (get votes-for feature) vote-weight) })
      )
      (map-set features
        { feature-id: feature-id }
        (merge feature { votes-against: (+ (get votes-against feature) vote-weight) })
      )
    )

    ;; Lock tokens during voting period
    (map-set user-token-balance
      { user: tx-sender }
      { balance: (get balance user-balance), locked: (+ (get locked user-balance) vote-weight) }
    )

    (ok true)
  )
)

;; Submit feedback for a feature
(define-public (submit-feedback (feature-id uint) (feedback (string-ascii 500)) (rating uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) ERR_NOT_FOUND))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_INPUT)
    (asserts! (> (len feedback) u0) ERR_INVALID_INPUT)

    (map-set user-feedback
      { feature-id: feature-id, user: tx-sender }
      { feedback: feedback, rating: rating, submitted-at: stacks-block-height }
    )
    (ok true)
  )
)

;; Oracle function: Update usage analytics
(define-public (update-usage-analytics
  (feature-id uint)
  (page-views uint)
  (user-interactions uint)
  (error-reports uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) ERR_NOT_FOUND))
      (new-usage-score (calculate-usage-score page-views user-interactions error-reports))
    )
    (asserts! (is-eq tx-sender (var-get oracle-address)) ERR_ORACLE_ONLY)

    (map-set usage-analytics
      { feature-id: feature-id }
      {
        page-views: page-views,
        user-interactions: user-interactions,
        error-reports: error-reports,
        last-updated: stacks-block-height
      }
    )

    ;; Update feature with new usage score and recalculate priority
    (let
      (
        (priority (calculate-priority-score
          (get votes-for feature)
          (get votes-against feature)
          new-usage-score
          (get category feature)))
      )
      (map-set features
        { feature-id: feature-id }
        (merge feature { usage-score: new-usage-score, priority-score: priority })
      )
    )

    (var-set total-usage-score (+ (var-get total-usage-score) new-usage-score))
    (ok true)
  )
)

;; Finalize voting and update feature status
(define-public (finalize-voting (feature-id uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) ERR_NOT_FOUND))
      (total-votes (+ (get votes-for feature) (get votes-against feature)))
      (total-supply (ft-get-supply feedback-token))
      (quorum-needed (/ (* total-supply (var-get quorum-percentage)) u100))
    )
    (asserts! (is-eq (get status feature) STATUS_PROPOSED) ERR_INVALID_STATUS)
    (asserts! (> stacks-block-height (get voting-ends-at feature)) ERR_VOTING_CLOSED)

    (if (and (>= total-votes quorum-needed) (> (get votes-for feature) (get votes-against feature)))
      (map-set features
        { feature-id: feature-id }
        (merge feature { status: STATUS_ACTIVE })
      )
      (map-set features
        { feature-id: feature-id }
        (merge feature { status: STATUS_REJECTED })
      )
    )
    (ok true)
  )
)

;; Mark feature as implemented (admin only)
(define-public (mark-implemented (feature-id uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status feature) STATUS_ACTIVE) ERR_INVALID_STATUS)

    (map-set features
      { feature-id: feature-id }
      (merge feature { status: STATUS_IMPLEMENTED })
    )
    (ok true)
  )
)

;; Unlock tokens after voting period ends
(define-public (unlock-tokens (feature-id uint))
  (let
    (
      (feature (unwrap! (map-get? features { feature-id: feature-id }) ERR_NOT_FOUND))
      (user-vote (unwrap! (map-get? user-votes { feature-id: feature-id, voter: tx-sender }) ERR_NOT_FOUND))
      (user-balance (unwrap! (map-get? user-token-balance { user: tx-sender }) ERR_NOT_FOUND))
    )
    (asserts! (> stacks-block-height (get voting-ends-at feature)) ERR_VOTING_CLOSED)

    (map-set user-token-balance
      { user: tx-sender }
      {
        balance: (get balance user-balance),
        locked: (- (get locked user-balance) (get vote-weight user-vote))
      }
    )
    (ok true)
  )
)

;; Set category weight (admin only)
(define-public (set-category-weight (category (string-ascii 50)) (weight uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= weight u100) ERR_INVALID_INPUT)
    (map-set category-weights { category: category } { weight: weight })
    (ok true)
  )
)

;; Update oracle address (admin only)
(define-public (set-oracle-address (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set oracle-address new-oracle)
    (ok true)
  )
)

;; Update governance parameters (admin only)
(define-public (update-governance-params
  (new-min-tokens uint)
  (new-voting-period uint)
  (new-quorum uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (> new-voting-period u0) (<= new-quorum u100)) ERR_INVALID_INPUT)
    (var-set min-tokens-to-propose new-min-tokens)
    (var-set voting-period new-voting-period)
    (var-set quorum-percentage new-quorum)
    (ok true)
  )
)

;; read only functions

;; Get feature details
(define-read-only (get-feature (feature-id uint))
  (map-get? features { feature-id: feature-id })
)

;; Get user vote on a feature
(define-read-only (get-user-vote (feature-id uint) (voter principal))
  (map-get? user-votes { feature-id: feature-id, voter: voter })
)

;; Get user token balance
(define-read-only (get-user-balance (user principal))
  (default-to { balance: u0, locked: u0 } (map-get? user-token-balance { user: user }))
)

;; Get usage analytics for a feature
(define-read-only (get-usage-analytics (feature-id uint))
  (map-get? usage-analytics { feature-id: feature-id })
)

;; Get user feedback for a feature
(define-read-only (get-user-feedback (feature-id uint) (user principal))
  (map-get? user-feedback { feature-id: feature-id, user: user })
)

;; Get category weight
(define-read-only (get-category-weight (category (string-ascii 50)))
  (default-to { weight: u50 } (map-get? category-weights { category: category }))
)

;; Get current feature ID nonce
(define-read-only (get-feature-count)
  (var-get feature-id-nonce)
)

;; Get governance parameters
(define-read-only (get-governance-params)
  {
    min-tokens-to-propose: (var-get min-tokens-to-propose),
    voting-period: (var-get voting-period),
    quorum-percentage: (var-get quorum-percentage),
    oracle-address: (var-get oracle-address)
  }
)

;; Get total token supply
(define-read-only (get-total-supply)
  (ft-get-supply feedback-token)
)

;; Check if voting is active for a feature
(define-read-only (is-voting-active (feature-id uint))
  (match (map-get? features { feature-id: feature-id })
    feature (and
      (is-eq (get status feature) STATUS_PROPOSED)
      (<= stacks-block-height (get voting-ends-at feature)))
    false
  )
)

;; Get feature priority ranking
(define-read-only (get-feature-priority (feature-id uint))
  (match (map-get? features { feature-id: feature-id })
    feature (get priority-score feature)
    u0
  )
)

;; private functions

;; Calculate usage score from analytics
(define-private (calculate-usage-score (page-views uint) (interactions uint) (errors uint))
  (let
    (
      ;; Weight: interactions > page-views, errors reduce score
      (base-score (+ (* page-views u1) (* interactions u3)))
      (penalty (if (> errors u0) (* errors u10) u0))
    )
    (if (> base-score penalty)
      (- base-score penalty)
      u0
    )
  )
)

;; Calculate priority score combining votes, usage, and category weight
(define-private (calculate-priority-score
  (votes-for uint)
  (votes-against uint)
  (usage-score uint)
  (category (string-ascii 50)))
  (let
    (
      (net-votes (if (> votes-for votes-against) (- votes-for votes-against) u0))
      (cat-weight (get weight (get-category-weight category)))
      ;; Priority = (net_votes * 2) + (usage_score) * (category_weight / 100)
      (raw-priority (+ (* net-votes u2) usage-score))
    )
    (/ (* raw-priority cat-weight) u100)
  )
)

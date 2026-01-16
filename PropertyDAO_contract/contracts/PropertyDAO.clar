;; title: PropertyDAO
;; version: 1.0.0
;; summary: Homeowner democracy contract for community governance
;; description: Enables tokenized resident voting, proposal management, and HOA treasury management

;; traits
;;

;; token definitions
(define-fungible-token governance-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-RESIDENT (err u101))
(define-constant ERR-ALREADY-RESIDENT (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-VOTING-CLOSED (err u105))
(define-constant ERR-VOTING-STILL-OPEN (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-PROPOSAL-ALREADY-EXECUTED (err u109))
(define-constant ERR-QUORUM-NOT-MET (err u110))
(define-constant ERR-INVALID-PROPOSAL-TYPE (err u111))

;; Proposal types
(define-constant PROPOSAL-TYPE-RULE u1)
(define-constant PROPOSAL-TYPE-SPENDING u2)
(define-constant PROPOSAL-TYPE-AMENDMENT u3)

;; Voting duration in blocks (approximately 7 days at ~10 min/block)
(define-constant VOTING-DURATION u1008)

;; Quorum percentage (30% of total voting power required)
(define-constant QUORUM-PERCENTAGE u30)

;; data vars
(define-data-var proposal-counter uint u0)
(define-data-var total-residents uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var dao-name (string-ascii 50) "PropertyDAO Community")
(define-data-var min-proposal-tokens uint u1)

;; data maps

;; Resident registry with property details
(define-map residents
    principal
    {
        property-id: uint,
        voting-power: uint,
        joined-at: uint,
        is-active: bool
    }
)

;; Property ownership tracking
(define-map properties
    uint
    {
        owner: principal,
        address: (string-ascii 100),
        unit-type: (string-ascii 20)
    }
)

;; Proposal storage
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        proposal-type: uint,
        amount-requested: uint,
        recipient: (optional principal),
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        executed: bool,
        passed: bool
    }
)

;; Vote tracking per proposal
(define-map votes
    { proposal-id: uint, voter: principal }
    { vote: bool, voting-power: uint }
)

;; Community rules storage
(define-map community-rules
    uint
    {
        title: (string-ascii 100),
        content: (string-utf8 500),
        enacted-at: uint,
        proposal-id: uint
    }
)

(define-data-var rule-counter uint u0)

;; public functions

;; Register a new resident (admin only)
(define-public (register-resident (resident principal) (property-id uint) (property-address (string-ascii 100)) (unit-type (string-ascii 20)) (voting-power uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? residents resident)) ERR-ALREADY-RESIDENT)

        ;; Register the resident
        (map-set residents resident {
            property-id: property-id,
            voting-power: voting-power,
            joined-at: stacks-block-height,
            is-active: true
        })

        ;; Register the property
        (map-set properties property-id {
            owner: resident,
            address: property-address,
            unit-type: unit-type
        })

        ;; Mint governance tokens based on voting power
        (try! (ft-mint? governance-token voting-power resident))

        ;; Update total residents
        (var-set total-residents (+ (var-get total-residents) u1))

        (ok true)
    )
)

;; Remove a resident (admin only)
(define-public (remove-resident (resident principal))
    (let (
        (resident-data (unwrap! (map-get? residents resident) ERR-NOT-RESIDENT))
    )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

        ;; Deactivate resident
        (map-set residents resident (merge resident-data { is-active: false }))

        ;; Burn their governance tokens
        (try! (ft-burn? governance-token (get voting-power resident-data) resident))

        ;; Update total residents
        (var-set total-residents (- (var-get total-residents) u1))

        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (proposal-type uint)
    (amount-requested uint)
    (recipient (optional principal)))
    (let (
        (proposer-data (unwrap! (map-get? residents tx-sender) ERR-NOT-RESIDENT))
        (proposal-id (+ (var-get proposal-counter) u1))
    )
        ;; Verify proposer is active resident
        (asserts! (get is-active proposer-data) ERR-NOT-RESIDENT)

        ;; Verify proposer has minimum tokens
        (asserts! (>= (ft-get-balance governance-token tx-sender) (var-get min-proposal-tokens)) ERR-NOT-AUTHORIZED)

        ;; Validate proposal type
        (asserts! (or (is-eq proposal-type PROPOSAL-TYPE-RULE)
                     (or (is-eq proposal-type PROPOSAL-TYPE-SPENDING)
                         (is-eq proposal-type PROPOSAL-TYPE-AMENDMENT)))
                  ERR-INVALID-PROPOSAL-TYPE)

        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            proposal-type: proposal-type,
            amount-requested: amount-requested,
            recipient: recipient,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height VOTING-DURATION),
            votes-for: u0,
            votes-against: u0,
            executed: false,
            passed: false
        })

        ;; Increment counter
        (var-set proposal-counter proposal-id)

        (ok proposal-id)
    )
)

;; Cast a vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-data (unwrap! (map-get? residents tx-sender) ERR-NOT-RESIDENT))
        (voting-power (get voting-power voter-data))
    )
        ;; Verify voter is active
        (asserts! (get is-active voter-data) ERR-NOT-RESIDENT)

        ;; Verify voting is still open
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-VOTING-CLOSED)

        ;; Verify voter hasn't already voted
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)

        ;; Record the vote
        (map-set votes { proposal-id: proposal-id, voter: tx-sender } { vote: vote-for, voting-power: voting-power })

        ;; Update proposal vote counts
        (if vote-for
            (map-set proposals proposal-id (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) }))
            (map-set proposals proposal-id (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) }))
        )

        (ok true)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
        (total-voting-power (ft-get-supply governance-token))
        (quorum-threshold (/ (* total-voting-power QUORUM-PERCENTAGE) u100))
    )
        ;; Verify voting has ended
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-VOTING-STILL-OPEN)

        ;; Verify not already executed
        (asserts! (not (get executed proposal)) ERR-PROPOSAL-ALREADY-EXECUTED)

        ;; Verify quorum was met
        (asserts! (>= total-votes quorum-threshold) ERR-QUORUM-NOT-MET)

        ;; Check if proposal passed (more votes for than against)
        (let (
            (passed (> (get votes-for proposal) (get votes-against proposal)))
        )
            ;; Execute based on proposal type if passed
            (if (and passed (is-eq (get proposal-type proposal) PROPOSAL-TYPE-SPENDING))
                (begin
                    ;; Execute spending proposal
                    (asserts! (<= (get amount-requested proposal) (var-get treasury-balance)) ERR-INSUFFICIENT-FUNDS)
                    (match (get recipient proposal)
                        recipient-principal
                            (begin
                                (var-set treasury-balance (- (var-get treasury-balance) (get amount-requested proposal)))
                                (try! (as-contract (stx-transfer? (get amount-requested proposal) tx-sender recipient-principal)))
                            )
                        true
                    )
                )
                true
            )

            ;; If rule proposal passed, add to community rules
            (if (and passed (is-eq (get proposal-type proposal) PROPOSAL-TYPE-RULE))
                (begin
                    (var-set rule-counter (+ (var-get rule-counter) u1))
                    (map-set community-rules (var-get rule-counter) {
                        title: (get title proposal),
                        content: (get description proposal),
                        enacted-at: stacks-block-height,
                        proposal-id: proposal-id
                    })
                )
                true
            )

            ;; Mark proposal as executed
            (map-set proposals proposal-id (merge proposal { executed: true, passed: passed }))

            (ok passed)
        )
    )
)

;; Contribute to treasury
(define-public (contribute-to-treasury (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Pay HOA dues (convenience function with tracking)
(define-public (pay-dues (amount uint))
    (let (
        (resident-data (unwrap! (map-get? residents tx-sender) ERR-NOT-RESIDENT))
    )
        (asserts! (get is-active resident-data) ERR-NOT-RESIDENT)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Transfer governance tokens (delegate voting power)
(define-public (transfer-voting-power (amount uint) (recipient principal))
    (let (
        (sender-data (unwrap! (map-get? residents tx-sender) ERR-NOT-RESIDENT))
        (recipient-data (unwrap! (map-get? residents recipient) ERR-NOT-RESIDENT))
    )
        (asserts! (get is-active sender-data) ERR-NOT-RESIDENT)
        (asserts! (get is-active recipient-data) ERR-NOT-RESIDENT)
        (ft-transfer? governance-token amount tx-sender recipient)
    )
)

;; Update DAO name (admin only)
(define-public (set-dao-name (new-name (string-ascii 50)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set dao-name new-name)
        (ok true)
    )
)

;; Update minimum tokens required to create proposal (admin only)
(define-public (set-min-proposal-tokens (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set min-proposal-tokens amount)
        (ok true)
    )
)

;; read only functions

;; Get resident information
(define-read-only (get-resident (resident principal))
    (map-get? residents resident)
)

;; Get property information
(define-read-only (get-property (property-id uint))
    (map-get? properties property-id)
)

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get vote information
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get community rule
(define-read-only (get-rule (rule-id uint))
    (map-get? community-rules rule-id)
)

;; Get total number of proposals
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Get total number of residents
(define-read-only (get-resident-count)
    (var-get total-residents)
)

;; Get total number of rules
(define-read-only (get-rule-count)
    (var-get rule-counter)
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

;; Get DAO name
(define-read-only (get-dao-name)
    (var-get dao-name)
)

;; Get governance token balance
(define-read-only (get-voting-power (account principal))
    (ft-get-balance governance-token account)
)

;; Get total voting power (token supply)
(define-read-only (get-total-voting-power)
    (ft-get-supply governance-token)
)

;; Check if voting is active for a proposal
(define-read-only (is-voting-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (<= stacks-block-height (get end-block proposal))
        false
    )
)

;; Get proposal status
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (if (get executed proposal)
                (if (get passed proposal) "executed-passed" "executed-failed")
                (if (<= stacks-block-height (get end-block proposal))
                    "voting-open"
                    "voting-closed-pending-execution"
                )
            )
        "not-found"
    )
)

;; Check if account is a resident
(define-read-only (is-resident (account principal))
    (match (map-get? residents account)
        resident-data (get is-active resident-data)
        false
    )
)

;; Get minimum tokens required for proposal
(define-read-only (get-min-proposal-tokens)
    (var-get min-proposal-tokens)
)

;; private functions
;;

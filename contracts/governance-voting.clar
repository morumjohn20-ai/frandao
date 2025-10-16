;; FranDAO - Governance Voting Contract
;; This contract manages DAO governance, proposal creation, voting, and execution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-amount (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-proposal-expired (err u205))
(define-constant err-proposal-not-active (err u206))
(define-constant err-already-voted (err u207))
(define-constant err-insufficient-voting-power (err u208))
(define-constant err-proposal-not-passed (err u209))
(define-constant err-proposal-already-executed (err u210))
(define-constant err-invalid-proposal-type (err u211))

;; Proposal types
(define-constant proposal-type-general "general")
(define-constant proposal-type-financial "financial")
(define-constant proposal-type-governance "governance")
(define-constant proposal-type-operational "operational")

;; Voting period (blocks)
(define-constant voting-period u1440) ;; ~10 days assuming 10 min block time
(define-constant minimum-voting-power u1000) ;; Minimum tokens needed to create proposal

;; Data Variables
(define-data-var proposal-counter uint u0)
(define-data-var total-governance-tokens uint u0)
(define-data-var quorum-threshold uint u5000) ;; 50% in basis points
(define-data-var approval-threshold uint u6000) ;; 60% in basis points

;; Data Maps
(define-map proposals uint {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposal-type: (string-ascii 20),
    votes-for: uint,
    votes-against: uint,
    total-votes: uint,
    status: (string-ascii 20),
    created-at: uint,
    expires-at: uint,
    executed-at: (optional uint),
    minimum-quorum: uint
})

(define-map proposal-votes {proposal-id: uint, voter: principal} {
    vote: bool, ;; true = for, false = against
    voting-power: uint,
    voted-at: uint
})

(define-map governance-tokens principal uint)

(define-map proposal-actions uint {
    action-type: (string-ascii 30),
    target-contract: (optional principal),
    function-name: (optional (string-ascii 50)),
    parameters: (string-ascii 200),
    executed: bool
})

(define-map voter-history principal (list 50 uint))

(define-map proposal-supporters uint (list 100 principal))

(define-map delegation {delegator: principal, delegatee: principal} {
    voting-power: uint,
    created-at: uint,
    active: bool
})

;; Private Functions
(define-private (calculate-voting-power (voter principal))
    (let (
        (base-tokens (default-to u0 (map-get? governance-tokens voter)))
        ;; For now, just return base tokens - delegation can be added later
    )
        base-tokens))


(define-private (meets-quorum (proposal-id uint))
    (let (
        (proposal-data (unwrap! (map-get? proposals proposal-id) false))
        (total-votes (get total-votes proposal-data))
        (minimum-quorum (get minimum-quorum proposal-data))
        (total-supply (var-get total-governance-tokens))
        (required-votes (/ (* total-supply minimum-quorum) u10000))
    )
        (>= total-votes required-votes)))

(define-private (proposal-passed (proposal-id uint))
    (let (
        (proposal-data (unwrap! (map-get? proposals proposal-id) false))
        (votes-for (get votes-for proposal-data))
        (total-votes (get total-votes proposal-data))
        (approval-threshold-local (var-get approval-threshold))
        (required-approval (/ (* total-votes approval-threshold-local) u10000))
    )
        (and 
            (meets-quorum proposal-id)
            (>= votes-for required-approval))))

(define-private (add-vote-to-history (voter principal) (proposal-id uint))
    (let (
        (current-history (default-to (list) (map-get? voter-history voter)))
    )
        (map-set voter-history voter 
            (unwrap! (as-max-len? (append current-history proposal-id) u50) false))
        true))

(define-private (add-supporter (proposal-id uint) (supporter principal))
    (let (
        (current-supporters (default-to (list) (map-get? proposal-supporters proposal-id)))
    )
        (map-set proposal-supporters proposal-id
            (unwrap! (as-max-len? (append current-supporters supporter) u100) false))
        true))

;; Public Functions

;; Mint governance tokens (owner only - for initial distribution)
(define-public (mint-governance-tokens (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        
        (let (
            (current-balance (default-to u0 (map-get? governance-tokens recipient)))
            (new-balance (+ current-balance amount))
        )
            (map-set governance-tokens recipient new-balance)
            (var-set total-governance-tokens (+ (var-get total-governance-tokens) amount))
            (ok true))))

;; Transfer governance tokens
(define-public (transfer-governance-tokens (recipient principal) (amount uint))
    (let (
        (sender-balance (default-to u0 (map-get? governance-tokens tx-sender)))
        (recipient-balance (default-to u0 (map-get? governance-tokens recipient)))
    )
        (asserts! (>= sender-balance amount) err-insufficient-voting-power)
        (asserts! (> amount u0) err-invalid-amount)
        
        (map-set governance-tokens tx-sender (- sender-balance amount))
        (map-set governance-tokens recipient (+ recipient-balance amount))
        (ok true)))

;; Create a new governance proposal
(define-public (create-proposal 
    (title (string-ascii 100)) 
    (description (string-ascii 500)) 
    (proposal-type (string-ascii 20))
    (action-type (string-ascii 30))
    (parameters (string-ascii 200)))
    (let (
        (proposal-id (+ (var-get proposal-counter) u1))
        (voting-power (calculate-voting-power tx-sender))
        (current-height burn-block-height)
        (expires-at (+ current-height voting-period))
        (quorum (var-get quorum-threshold))
    )
        (asserts! (>= voting-power minimum-voting-power) err-insufficient-voting-power)
        (asserts! (> (len title) u0) err-invalid-amount)
        (asserts! (> (len description) u0) err-invalid-amount)
        
        ;; Validate proposal type
        (asserts! (or 
            (is-eq proposal-type proposal-type-general)
            (or (is-eq proposal-type proposal-type-financial)
                (or (is-eq proposal-type proposal-type-governance)
                    (is-eq proposal-type proposal-type-operational))))
            err-invalid-proposal-type)
        
        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            proposal-type: proposal-type,
            votes-for: u0,
            votes-against: u0,
            total-votes: u0,
            status: "active",
            created-at: current-height,
            expires-at: expires-at,
            executed-at: none,
            minimum-quorum: quorum
        })
        
        ;; Create associated action
        (map-set proposal-actions proposal-id {
            action-type: action-type,
            target-contract: none,
            function-name: none,
            parameters: parameters,
            executed: false
        })
        
        (var-set proposal-counter proposal-id)
        (ok proposal-id)))

;; Cast vote on a proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (let (
        (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
        (voter-power (calculate-voting-power tx-sender))
        (current-height burn-block-height)
        (vote-key {proposal-id: proposal-id, voter: tx-sender})
        (existing-vote (map-get? proposal-votes vote-key))
    )
        (asserts! (is-none existing-vote) err-already-voted)
        (asserts! (is-eq (get status proposal-data) "active") err-proposal-not-active)
        (asserts! (< current-height (get expires-at proposal-data)) err-proposal-expired)
        (asserts! (> voter-power u0) err-insufficient-voting-power)
        
        ;; Record vote
        (map-set proposal-votes vote-key {
            vote: vote-for,
            voting-power: voter-power,
            voted-at: current-height
        })
        
        ;; Update proposal vote counts
        (let (
            (new-votes-for (if vote-for (+ (get votes-for proposal-data) voter-power) (get votes-for proposal-data)))
            (new-votes-against (if vote-for (get votes-against proposal-data) (+ (get votes-against proposal-data) voter-power)))
            (new-total-votes (+ (get total-votes proposal-data) voter-power))
        )
            (map-set proposals proposal-id
                (merge proposal-data {
                    votes-for: new-votes-for,
                    votes-against: new-votes-against,
                    total-votes: new-total-votes
                }))
            
            ;; Add to supporter list if voting for
            (if vote-for
                (add-supporter proposal-id tx-sender)
                true)
            
            ;; Add to voter history
            (add-vote-to-history tx-sender proposal-id)
            
            (ok true))))

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
        (action-data (unwrap! (map-get? proposal-actions proposal-id) err-not-found))
        (current-height burn-block-height)
    )
        (asserts! (>= current-height (get expires-at proposal-data)) err-proposal-not-active)
        (asserts! (proposal-passed proposal-id) err-proposal-not-passed)
        (asserts! (is-none (get executed-at proposal-data)) err-proposal-already-executed)
        (asserts! (not (get executed action-data)) err-proposal-already-executed)
        
        ;; Mark proposal as executed
        (map-set proposals proposal-id
            (merge proposal-data {
                status: "executed",
                executed-at: (some current-height)
            }))
        
        ;; Mark action as executed
        (map-set proposal-actions proposal-id
            (merge action-data {executed: true}))
        
        (ok true)))

;; Finalize expired proposal
(define-public (finalize-proposal (proposal-id uint))
    (let (
        (proposal-data (unwrap! (map-get? proposals proposal-id) err-not-found))
        (current-height burn-block-height)
    )
        (asserts! (>= current-height (get expires-at proposal-data)) err-proposal-not-active)
        (asserts! (is-eq (get status proposal-data) "active") err-proposal-not-active)
        
        (let (
            (final-status (if (proposal-passed proposal-id) "passed" "rejected"))
        )
            (map-set proposals proposal-id
                (merge proposal-data {status: final-status}))
            (ok final-status))))

;; Delegate voting power
(define-public (delegate-voting-power (delegatee principal) (amount uint))
    (let (
        (delegator-balance (default-to u0 (map-get? governance-tokens tx-sender)))
        (delegation-key {delegator: tx-sender, delegatee: delegatee})
        (existing-delegation (map-get? delegation delegation-key))
    )
        (asserts! (>= delegator-balance amount) err-insufficient-voting-power)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (is-none existing-delegation) err-already-exists)
        (asserts! (not (is-eq tx-sender delegatee)) err-unauthorized)
        
        ;; Create delegation
        (map-set delegation delegation-key {
            voting-power: amount,
            created-at: burn-block-height,
            active: true
        })
        
        (ok true)))

;; Revoke delegation
(define-public (revoke-delegation (delegatee principal))
    (let (
        (delegation-key {delegator: tx-sender, delegatee: delegatee})
        (delegation-data (unwrap! (map-get? delegation delegation-key) err-not-found))
    )
        (asserts! (get active delegation-data) err-not-found)
        
        (map-set delegation delegation-key
            (merge delegation-data {active: false}))
        
        (ok true)))

;; Update governance parameters (owner only)
(define-public (update-quorum-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-threshold u10000) err-invalid-amount)
        (var-set quorum-threshold new-threshold)
        (ok true)))

(define-public (update-approval-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-threshold u10000) err-invalid-amount)
        (var-set approval-threshold new-threshold)
        (ok true)))

;; Read-only functions

;; Get proposal details
(define-read-only (get-proposal-details (proposal-id uint))
    (map-get? proposals proposal-id))

;; Get proposal action
(define-read-only (get-proposal-action (proposal-id uint))
    (map-get? proposal-actions proposal-id))

;; Get vote details
(define-read-only (get-vote-details (proposal-id uint) (voter principal))
    (map-get? proposal-votes {proposal-id: proposal-id, voter: voter}))

;; Get voting power
(define-read-only (get-voting-power (voter principal))
    (calculate-voting-power voter))

;; Get governance token balance
(define-read-only (get-governance-balance (account principal))
    (default-to u0 (map-get? governance-tokens account)))

;; Get proposal supporters
(define-read-only (get-proposal-supporters (proposal-id uint))
    (default-to (list) (map-get? proposal-supporters proposal-id)))

;; Get voter history
(define-read-only (get-voter-history (voter principal))
    (default-to (list) (map-get? voter-history voter)))

;; Check if proposal has passed
(define-read-only (has-proposal-passed (proposal-id uint))
    (proposal-passed proposal-id))

;; Check if proposal meets quorum
(define-read-only (proposal-meets-quorum (proposal-id uint))
    (meets-quorum proposal-id))

;; Get delegation info
(define-read-only (get-delegation (delegator principal) (delegatee principal))
    (map-get? delegation {delegator: delegator, delegatee: delegatee}))

;; Get current proposal counter
(define-read-only (get-proposal-counter)
    (var-get proposal-counter))

;; Get total governance tokens
(define-read-only (get-total-governance-tokens)
    (var-get total-governance-tokens))

;; Get governance parameters
(define-read-only (get-governance-parameters)
    {
        quorum-threshold: (var-get quorum-threshold),
        approval-threshold: (var-get approval-threshold),
        voting-period: voting-period,
        minimum-voting-power: minimum-voting-power
    })

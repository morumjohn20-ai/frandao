;; FranDAO - Franchise Registry Contract
;; This contract manages franchise registration, investment tracking, and revenue distribution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-franchise-not-active (err u105))
(define-constant err-already-invested (err u106))
(define-constant err-no-investment (err u107))
(define-constant err-invalid-status (err u108))

;; Data Variables
(define-data-var franchise-counter uint u0)
(define-data-var total-revenue uint u0)

;; Data Maps
(define-map franchises uint {
    name: (string-ascii 50),
    location: (string-ascii 100),
    investment-required: uint,
    current-funding: uint,
    owner-count: uint,
    status: (string-ascii 20),
    created-at: uint,
    creator: principal
})

(define-map investments {franchise-id: uint, investor: principal} {
    amount: uint,
    ownership-percent: uint,
    invested-at: uint
})

(define-map franchise-investors uint (list 50 principal))

(define-map investor-franchises principal (list 20 uint))

(define-map revenue-distributions {franchise-id: uint, distribution-id: uint} {
    total-amount: uint,
    per-token-amount: uint,
    distributed-at: uint
})

(define-map investor-withdrawals {franchise-id: uint, investor: principal, distribution-id: uint} {
    amount: uint,
    withdrawn-at: uint
})

;; Private Functions
(define-private (calculate-ownership-percent (investment-amount uint) (total-funding uint))
    (if (> total-funding u0)
        (/ (* investment-amount u10000) total-funding)
        u0))

(define-private (update-ownership-percentages (franchise-id uint))
    (let (
        (franchise-data (unwrap! (map-get? franchises franchise-id) false))
        (total-funding (get current-funding franchise-data))
        (investors (default-to (list) (map-get? franchise-investors franchise-id)))
    )
        (fold update-single-ownership investors {franchise-id: franchise-id, total-funding: total-funding})
        true))

(define-private (update-single-ownership (investor principal) (context {franchise-id: uint, total-funding: uint}))
    (let (
        (franchise-id (get franchise-id context))
        (total-funding (get total-funding context))
        (investment-data (map-get? investments {franchise-id: franchise-id, investor: investor}))
    )
        (match investment-data
            investment-info
            (let (
                (investment-amount (get amount investment-info))
                (new-ownership (calculate-ownership-percent investment-amount total-funding))
            )
                (map-set investments 
                    {franchise-id: franchise-id, investor: investor}
                    (merge investment-info {ownership-percent: new-ownership})
                )
                context)
            context)))

(define-private (add-investor-to-franchise (franchise-id uint) (investor principal))
    (let (
        (current-investors (default-to (list) (map-get? franchise-investors franchise-id)))
        (current-franchises (default-to (list) (map-get? investor-franchises investor)))
    )
        (map-set franchise-investors franchise-id (unwrap! (as-max-len? (append current-investors investor) u50) err-invalid-amount))
        (map-set investor-franchises investor (unwrap! (as-max-len? (append current-franchises franchise-id) u20) err-invalid-amount))
        (ok true)))

;; Public Functions

;; Register a new franchise opportunity
(define-public (register-franchise (name (string-ascii 50)) (location (string-ascii 100)) (investment-required uint))
    (let (
        (franchise-id (+ (var-get franchise-counter) u1))
        (current-height burn-block-height)
    )
        (asserts! (> investment-required u0) err-invalid-amount)
        (asserts! (> (len name) u0) err-invalid-amount)
        (asserts! (> (len location) u0) err-invalid-amount)
        
        (map-set franchises franchise-id {
            name: name,
            location: location,
            investment-required: investment-required,
            current-funding: u0,
            owner-count: u0,
            status: "active",
            created-at: current-height,
            creator: tx-sender
        })
        
        (var-set franchise-counter franchise-id)
        (ok franchise-id)))

;; Invest STX in a franchise
(define-public (invest-in-franchise (franchise-id uint) (amount uint))
    (let (
        (franchise-data (unwrap! (map-get? franchises franchise-id) err-not-found))
        (current-investment (map-get? investments {franchise-id: franchise-id, investor: tx-sender}))
        (current-funding (get current-funding franchise-data))
        (new-funding (+ current-funding amount))
        (investment-required (get investment-required franchise-data))
        (current-height burn-block-height)
    )
        (asserts! (is-eq (get status franchise-data) "active") err-franchise-not-active)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= new-funding investment-required) err-invalid-amount)
        (asserts! (is-none current-investment) err-already-invested)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Record investment
        (map-set investments 
            {franchise-id: franchise-id, investor: tx-sender}
            {
                amount: amount,
                ownership-percent: u0, ;; Will be calculated after updating franchise
                invested-at: current-height
            })
        
        ;; Update franchise data
        (map-set franchises franchise-id
            (merge franchise-data {
                current-funding: new-funding,
                owner-count: (+ (get owner-count franchise-data) u1),
                status: (if (>= new-funding investment-required) "funded" "active")
            }))
        
        ;; Add investor to franchise
        (unwrap! (add-investor-to-franchise franchise-id tx-sender) err-invalid-status)
        
        ;; Update ownership percentages
        (asserts! (update-ownership-percentages franchise-id) err-invalid-status)
        
        (ok true)))

;; Distribute revenue to franchise investors
(define-public (distribute-revenue (franchise-id uint) (distribution-id uint) (total-amount uint))
    (let (
        (franchise-data (unwrap! (map-get? franchises franchise-id) err-not-found))
        (investors (default-to (list) (map-get? franchise-investors franchise-id)))
        (current-funding (get current-funding franchise-data))
        (per-token-amount (if (> current-funding u0) (/ total-amount current-funding) u0))
    )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> total-amount u0) err-invalid-amount)
        (asserts! (is-eq (get status franchise-data) "funded") err-franchise-not-active)
        
        ;; Record distribution
        (map-set revenue-distributions
            {franchise-id: franchise-id, distribution-id: distribution-id}
            {
                total-amount: total-amount,
                per-token-amount: per-token-amount,
                distributed-at: burn-block-height
            })
        
        ;; Update total revenue
        (var-set total-revenue (+ (var-get total-revenue) total-amount))
        
        (ok true)))

;; Claim revenue share for an investor
(define-public (claim-revenue (franchise-id uint) (distribution-id uint))
    (let (
        (investment-data (unwrap! (map-get? investments {franchise-id: franchise-id, investor: tx-sender}) err-no-investment))
        (distribution-data (unwrap! (map-get? revenue-distributions {franchise-id: franchise-id, distribution-id: distribution-id}) err-not-found))
        (withdrawal-key {franchise-id: franchise-id, investor: tx-sender, distribution-id: distribution-id})
        (existing-withdrawal (map-get? investor-withdrawals withdrawal-key))
        (investment-amount (get amount investment-data))
        (per-token-amount (get per-token-amount distribution-data))
        (claim-amount (/ (* investment-amount per-token-amount) u1000000)) ;; Adjust for precision
    )
        (asserts! (is-none existing-withdrawal) err-already-exists)
        (asserts! (> claim-amount u0) err-invalid-amount)
        
        ;; Record withdrawal
        (map-set investor-withdrawals withdrawal-key
            {
                amount: claim-amount,
                withdrawn-at: burn-block-height
            })
        
        ;; Transfer STX to investor
        (try! (as-contract (stx-transfer? claim-amount tx-sender tx-sender)))
        
        (ok claim-amount)))

;; Update franchise status (owner only)
(define-public (update-franchise-status (franchise-id uint) (new-status (string-ascii 20)))
    (let (
        (franchise-data (unwrap! (map-get? franchises franchise-id) err-not-found))
    )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set franchises franchise-id
            (merge franchise-data {status: new-status}))
        (ok true)))

;; Emergency withdraw function (owner only)
(define-public (emergency-withdraw (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
        (ok true)))

;; Read-only functions

;; Get franchise details
(define-read-only (get-franchise-details (franchise-id uint))
    (map-get? franchises franchise-id))

;; Get investment details
(define-read-only (get-investment-details (franchise-id uint) (investor principal))
    (map-get? investments {franchise-id: franchise-id, investor: investor}))

;; Get investor ownership percentage
(define-read-only (get-investor-ownership (franchise-id uint) (investor principal))
    (match (map-get? investments {franchise-id: franchise-id, investor: investor})
        investment-data (some (get ownership-percent investment-data))
        none))

;; Get franchise investors
(define-read-only (get-franchise-investors (franchise-id uint))
    (default-to (list) (map-get? franchise-investors franchise-id)))

;; Get investor franchises
(define-read-only (get-investor-franchises (investor principal))
    (default-to (list) (map-get? investor-franchises investor)))

;; Get revenue distribution details
(define-read-only (get-revenue-distribution (franchise-id uint) (distribution-id uint))
    (map-get? revenue-distributions {franchise-id: franchise-id, distribution-id: distribution-id}))

;; Check if investor has withdrawn from distribution
(define-read-only (has-withdrawn (franchise-id uint) (investor principal) (distribution-id uint))
    (is-some (map-get? investor-withdrawals {franchise-id: franchise-id, investor: investor, distribution-id: distribution-id})))

;; Get current franchise counter
(define-read-only (get-franchise-counter)
    (var-get franchise-counter))

;; Get total revenue distributed
(define-read-only (get-total-revenue)
    (var-get total-revenue))

;; Get contract balance
(define-read-only (get-contract-balance)
    (stx-get-balance (as-contract tx-sender)))

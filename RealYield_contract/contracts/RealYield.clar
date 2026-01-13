;; title: RealYield - Tokenized Inflation Hedge Protocol
;; version: 1.0.0
;; summary: Synthetic asset protocol for tracking real returns and purchasing power preservation
;; description: This contract enables creation and management of synthetic assets that hedge against inflation
;;              by tracking real returns across global markets with purchasing power preservation mechanisms.

;; traits
;;

;; token definitions
;; Define the fungible token for synthetic yield tokens
(define-fungible-token real-yield-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-market-inactive (err u106))
(define-constant err-oracle-stale (err u107))
(define-constant err-below-minimum (err u108))

;; Minimum amounts
(define-constant min-mint-amount u1000000) ;; 1 token with 6 decimals
(define-constant max-supply u1000000000000000) ;; 1 billion tokens with 6 decimals

;; data vars
(define-data-var total-markets uint u0)
(define-data-var protocol-fee-rate uint u25) ;; 0.25% = 25 basis points
(define-data-var accumulated-fees uint u0)
(define-data-var protocol-paused bool false)

;; data maps
;; Market configuration for different synthetic assets
(define-map markets
    { market-id: uint }
    {
        name: (string-ascii 64),
        base-asset: (string-ascii 32),
        active: bool,
        total-minted: uint,
        total-burned: uint,
        creation-height: uint,
        creator: principal
    }
)

;; Oracle price feeds for real-time market data
(define-map price-feeds
    { market-id: uint }
    {
        price: uint,           ;; Price with 6 decimals
        inflation-rate: int,   ;; Inflation rate with 4 decimals (can be negative)
        real-yield: int,       ;; Real yield with 4 decimals (can be negative)
        last-update: uint,     ;; Block height of last update
        oracle: principal
    }
)

;; User positions in synthetic assets
(define-map user-positions
    { user: principal, market-id: uint }
    {
        amount: uint,
        entry-price: uint,
        entry-height: uint,
        accumulated-yield: int
    }
)

;; Authorized oracles per market
(define-map market-oracles
    { market-id: uint, oracle: principal }
    { authorized: bool }
)

;; Global purchasing power index tracking
(define-map purchasing-power-index
    { market-id: uint }
    {
        index-value: uint,     ;; Base 100000 (100.000)
        last-adjustment: uint
    }
)

;; public functions

;; Initialize a new synthetic asset market
(define-public (create-market (name (string-ascii 64)) (base-asset (string-ascii 32)) (oracle principal))
    (let
        (
            (market-id (+ (var-get total-markets) u1))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none (map-get? markets { market-id: market-id })) err-already-exists)

        ;; Create market
        (map-set markets
            { market-id: market-id }
            {
                name: name,
                base-asset: base-asset,
                active: true,
                total-minted: u0,
                total-burned: u0,
                creation-height: stacks-block-height,
                creator: tx-sender
            }
        )

        ;; Initialize price feed
        (map-set price-feeds
            { market-id: market-id }
            {
                price: u1000000,      ;; Initial price 1.0
                inflation-rate: 0,
                real-yield: 0,
                last-update: stacks-block-height,
                oracle: oracle
            }
        )

        ;; Authorize oracle
        (map-set market-oracles
            { market-id: market-id, oracle: oracle }
            { authorized: true }
        )

        ;; Initialize purchasing power index
        (map-set purchasing-power-index
            { market-id: market-id }
            {
                index-value: u100000,  ;; Start at 100.000
                last-adjustment: stacks-block-height
            }
        )

        (var-set total-markets market-id)
        (ok market-id)
    )
)

;; Mint synthetic asset tokens
(define-public (mint-synthetic (market-id uint) (amount uint))
    (let
        (
            (market (unwrap! (map-get? markets { market-id: market-id }) err-not-found))
            (price-feed (unwrap! (map-get? price-feeds { market-id: market-id }) err-not-found))
            (current-position (default-to
                { amount: u0, entry-price: u0, entry-height: u0, accumulated-yield: 0 }
                (map-get? user-positions { user: tx-sender, market-id: market-id })
            ))
            (fee-amount (/ (* amount (var-get protocol-fee-rate)) u10000))
            (net-amount (- amount fee-amount))
        )
        (asserts! (not (var-get protocol-paused)) err-unauthorized)
        (asserts! (get active market) err-market-inactive)
        (asserts! (>= amount min-mint-amount) err-below-minimum)
        (asserts! (> amount u0) err-invalid-amount)

        ;; Mint tokens
        (try! (ft-mint? real-yield-token net-amount tx-sender))

        ;; Update market stats
        (map-set markets
            { market-id: market-id }
            (merge market { total-minted: (+ (get total-minted market) net-amount) })
        )

        ;; Update user position
        (map-set user-positions
            { user: tx-sender, market-id: market-id }
            {
                amount: (+ (get amount current-position) net-amount),
                entry-price: (get price price-feed),
                entry-height: stacks-block-height,
                accumulated-yield: (get accumulated-yield current-position)
            }
        )

        ;; Accumulate fees
        (var-set accumulated-fees (+ (var-get accumulated-fees) fee-amount))

        (ok net-amount)
    )
)

;; Burn synthetic asset tokens
(define-public (burn-synthetic (market-id uint) (amount uint))
    (let
        (
            (market (unwrap! (map-get? markets { market-id: market-id }) err-not-found))
            (current-position (unwrap! (map-get? user-positions { user: tx-sender, market-id: market-id }) err-not-found))
            (fee-amount (/ (* amount (var-get protocol-fee-rate)) u10000))
            (net-amount (- amount fee-amount))
        )
        (asserts! (not (var-get protocol-paused)) err-unauthorized)
        (asserts! (>= (get amount current-position) amount) err-insufficient-balance)
        (asserts! (> amount u0) err-invalid-amount)

        ;; Burn tokens
        (try! (ft-burn? real-yield-token amount tx-sender))

        ;; Update market stats
        (map-set markets
            { market-id: market-id }
            (merge market { total-burned: (+ (get total-burned market) amount) })
        )

        ;; Update user position
        (if (is-eq (get amount current-position) amount)
            ;; Remove position if fully burned
            (map-delete user-positions { user: tx-sender, market-id: market-id })
            ;; Otherwise update position
            (map-set user-positions
                { user: tx-sender, market-id: market-id }
                (merge current-position { amount: (- (get amount current-position) amount) })
            )
        )

        ;; Accumulate fees
        (var-set accumulated-fees (+ (var-get accumulated-fees) fee-amount))

        (ok net-amount)
    )
)

;; Update price feed (oracle only)
(define-public (update-price-feed
    (market-id uint)
    (price uint)
    (inflation-rate int)
    (real-yield int))
    (let
        (
            (price-feed (unwrap! (map-get? price-feeds { market-id: market-id }) err-not-found))
            (oracle-auth (default-to { authorized: false }
                (map-get? market-oracles { market-id: market-id, oracle: tx-sender })))
        )
        (asserts! (get authorized oracle-auth) err-unauthorized)
        (asserts! (> price u0) err-invalid-amount)

        ;; Update price feed
        (map-set price-feeds
            { market-id: market-id }
            {
                price: price,
                inflation-rate: inflation-rate,
                real-yield: real-yield,
                last-update: stacks-block-height,
                oracle: tx-sender
            }
        )

        ;; Update purchasing power index
        (try! (adjust-purchasing-power-index market-id inflation-rate))

        (ok true)
    )
)

;; Adjust purchasing power index based on inflation
(define-private (adjust-purchasing-power-index (market-id uint) (inflation-rate int))
    (let
        (
            (current-index (unwrap! (map-get? purchasing-power-index { market-id: market-id }) err-not-found))
            (index-val (get index-value current-index))
            ;; Calculate adjustment: index * (1 - inflation-rate/10000)
            (adjustment (if (>= inflation-rate 0)
                (/ (* index-val (to-uint inflation-rate)) u10000)
                (/ (* index-val (to-uint (* inflation-rate -1))) u10000)
            ))
            (new-index (if (>= inflation-rate 0)
                (- index-val adjustment)
                (+ index-val adjustment)
            ))
        )
        (map-set purchasing-power-index
            { market-id: market-id }
            {
                index-value: new-index,
                last-adjustment: stacks-block-height
            }
        )
        (ok new-index)
    )
)

;; Toggle market active status (owner only)
(define-public (toggle-market (market-id uint))
    (let
        (
            (market (unwrap! (map-get? markets { market-id: market-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        (map-set markets
            { market-id: market-id }
            (merge market { active: (not (get active market)) })
        )
        (ok true)
    )
)

;; Authorize/deauthorize oracle (owner only)
(define-public (set-oracle-authorization (market-id uint) (oracle principal) (authorized bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-some (map-get? markets { market-id: market-id })) err-not-found)

        (map-set market-oracles
            { market-id: market-id, oracle: oracle }
            { authorized: authorized }
        )
        (ok true)
    )
)

;; Update protocol fee rate (owner only)
(define-public (set-fee-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rate u1000) err-invalid-amount) ;; Max 10%
        (var-set protocol-fee-rate new-rate)
        (ok true)
    )
)

;; Withdraw accumulated fees (owner only)
(define-public (withdraw-fees (recipient principal))
    (let
        (
            (fees (var-get accumulated-fees))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> fees u0) err-insufficient-balance)

        (var-set accumulated-fees u0)
        (ok fees)
    )
)

;; Emergency pause (owner only)
(define-public (toggle-pause)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set protocol-paused (not (var-get protocol-paused)))
        (ok (var-get protocol-paused))
    )
)

;; read only functions

;; Get market information
(define-read-only (get-market (market-id uint))
    (map-get? markets { market-id: market-id })
)

;; Get price feed data
(define-read-only (get-price-feed (market-id uint))
    (map-get? price-feeds { market-id: market-id })
)

;; Get user position
(define-read-only (get-user-position (user principal) (market-id uint))
    (map-get? user-positions { user: user, market-id: market-id })
)

;; Get purchasing power index
(define-read-only (get-purchasing-power-index (market-id uint))
    (map-get? purchasing-power-index { market-id: market-id })
)

;; Calculate real yield for a position
(define-read-only (calculate-position-value (user principal) (market-id uint))
    (let
        (
            (position (map-get? user-positions { user: user, market-id: market-id }))
            (price-feed (map-get? price-feeds { market-id: market-id }))
        )
        (match position pos-data
            (match price-feed pf-data
                (ok {
                    amount: (get amount pos-data),
                    entry-price: (get entry-price pos-data),
                    current-price: (get price pf-data),
                    real-yield: (get real-yield pf-data),
                    accumulated-yield: (get accumulated-yield pos-data)
                })
                err-not-found
            )
            err-not-found
        )
    )
)

;; Get total markets count
(define-read-only (get-total-markets)
    (ok (var-get total-markets))
)

;; Get protocol fee rate
(define-read-only (get-fee-rate)
    (ok (var-get protocol-fee-rate))
)

;; Get accumulated fees
(define-read-only (get-accumulated-fees)
    (ok (var-get accumulated-fees))
)

;; Check if protocol is paused
(define-read-only (is-paused)
    (ok (var-get protocol-paused))
)

;; Check if oracle is authorized for market
(define-read-only (is-oracle-authorized (market-id uint) (oracle principal))
    (ok (default-to false
        (get authorized (map-get? market-oracles { market-id: market-id, oracle: oracle }))))
)

;; Get token balance
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance real-yield-token account))
)

;; Get total token supply
(define-read-only (get-total-supply)
    (ok (ft-get-supply real-yield-token))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (ok contract-owner)
)

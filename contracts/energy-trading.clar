;; EnerDAO - Energy Trading Contract
;; Peer-to-peer energy trading marketplace for community cooperatives

;; =============================================================================
;; ERROR CONSTANTS
;; =============================================================================

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-PARAMS (err u101))
(define-constant ERR-MEMBER-NOT-FOUND (err u102))
(define-constant ERR-TRADE-NOT-FOUND (err u107))
(define-constant ERR-ENERGY-BALANCE-INSUFFICIENT (err u108))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-TRADE-ALREADY-COMPLETED (err u116))
(define-constant ERR-TRADE-EXPIRED (err u117))
(define-constant ERR-INVALID-TRADE-TYPE (err u118))
(define-constant ERR-PRODUCER-NOT-FOUND (err u119))
(define-constant ERR-INVALID-ENERGY-AMOUNT (err u120))
(define-constant ERR-MARKET-CLOSED (err u121))
(define-constant ERR-SELF-TRADE-NOT-ALLOWED (err u122))
(define-constant ERR-INSUFFICIENT-PRODUCTION (err u123))

;; =============================================================================
;; DATA VARIABLES
;; =============================================================================

;; Contract admin (deployer by default)
(define-data-var contract-admin principal tx-sender)

;; Trading settings
(define-data-var base-energy-price uint u50) ;; 0.05 STX per kWh
(define-data-var market-fee-percent uint u2) ;; 2% platform fee
(define-data-var green-credit-rate uint u10) ;; 0.01 STX per kWh for renewables
(define-data-var max-trade-duration uint u1440) ;; 10 days in blocks

;; Market statistics
(define-data-var total-energy-traded uint u0) ;; Total kWh traded
(define-data-var total-trade-value uint u0) ;; Total microSTX traded
(define-data-var current-market-price uint u50) ;; Current price per kWh

;; Counters
(define-data-var trade-counter uint u0)
(define-data-var production-record-counter uint u0)
(define-data-var green-credit-counter uint u0)

;; Market status
(define-data-var market-open bool true)
(define-data-var emergency-stop bool false)

;; =============================================================================
;; DATA MAPS
;; =============================================================================

;; Energy trades
(define-map energy-trades
    { id: uint }
    {
        seller: principal,
        buyer: (optional principal),
        energy-kwh: uint,
        price-per-kwh: uint,
        total-price: uint,
        trade-type: uint, ;; 1=spot, 2=future, 3=contract
        delivery-date: uint,
        created-at: uint,
        expires-at: uint,
        completed: bool,
        completed-at: (optional uint),
        cancelled: bool
    }
)

;; Energy production records
(define-map production-records
    { id: uint }
    {
        producer: principal,
        project-id: uint,
        energy-kwh: uint,
        production-date: uint,
        price-earned: uint,
        green-credits: uint,
        verified: bool,
        verification-date: (optional uint)
    }
)

;; Member energy balances
(define-map energy-balances
    { member: principal }
    {
        available-kwh: uint,
        total-produced: uint,
        total-consumed: uint,
        total-traded: uint,
        last-updated: uint,
        net-position: int ;; positive = surplus, negative = deficit
    }
)

;; Green credits (renewable energy certificates)
(define-map green-credits
    { id: uint }
    {
        owner: principal,
        energy-kwh: uint,
        production-source: uint, ;; 1=solar, 2=wind, 3=hydro
        issued-date: uint,
        expiry-date: uint,
        traded: bool,
        trade-price: (optional uint)
    }
)

;; Energy consumption tracking
(define-map consumption-records
    { member: principal, date: uint }
    {
        kwh-consumed: uint,
        cost-ustx: uint,
        source-mix: (list 5 uint), ;; [grid, solar, wind, hydro, storage]
        peak-usage: bool
    }
)

;; Market orders (buy/sell requests)
(define-map market-orders
    { id: uint }
    {
        trader: principal,
        order-type: bool, ;; true = buy, false = sell
        energy-kwh: uint,
        max-price-per-kwh: uint,
        min-price-per-kwh: uint,
        expires-at: uint,
        filled: uint,
        active: bool
    }
)

;; Price history for market analytics
(define-map price-history
    { date: uint }
    {
        average-price: uint,
        volume-traded: uint,
        high-price: uint,
        low-price: uint,
        green-premium: uint
    }
)

;; Member trading statistics
(define-map trading-stats
    { member: principal }
    {
        total-bought: uint,
        total-sold: uint,
        total-spent: uint,
        total-earned: uint,
        green-credits-earned: uint,
        trades-completed: uint,
        average-buy-price: uint,
        average-sell-price: uint
    }
)

;; =============================================================================
;; AUTHORIZATION FUNCTIONS
;; =============================================================================

;; Check if caller is contract admin
(define-private (is-contract-admin)
    (is-eq tx-sender (var-get contract-admin))
)

;; Check if market is open for trading
(define-private (is-market-open)
    (and (var-get market-open) (not (var-get emergency-stop)))
)

;; =============================================================================
;; ENERGY PRODUCTION FUNCTIONS
;; =============================================================================

;; Record energy production
(define-public (record-energy-production
    (project-id uint)
    (energy-kwh uint)
    (production-source uint)
)
    (let
        (
            (record-id (+ (var-get production-record-counter) u1))
            (current-time burn-block-height)
            (green-credits-earned (if (<= production-source u3) ;; renewable sources
                (/ (* energy-kwh (var-get green-credit-rate)) u1000)
                u0
            ))
            (market-price (var-get current-market-price))
            (revenue-earned (* energy-kwh market-price))
            (current-balance (default-to
                { available-kwh: u0, total-produced: u0, total-consumed: u0, 
                  total-traded: u0, last-updated: u0, net-position: 0 }
                (map-get? energy-balances { member: tx-sender })
            ))
        )
        (begin
            ;; Validation
            (asserts! (> energy-kwh u0) ERR-INVALID-ENERGY-AMOUNT)
            (asserts! (and (>= production-source u1) (<= production-source u4)) ERR-INVALID-PARAMS)
            (asserts! (is-market-open) ERR-MARKET-CLOSED)
            
            ;; Record production
            (map-set production-records
                { id: record-id }
                {
                    producer: tx-sender,
                    project-id: project-id,
                    energy-kwh: energy-kwh,
                    production-date: current-time,
                    price-earned: revenue-earned,
                    green-credits: green-credits-earned,
                    verified: false,
                    verification-date: none
                }
            )
            
            ;; Update energy balance
            (map-set energy-balances
                { member: tx-sender }
                {
                    available-kwh: (+ (get available-kwh current-balance) energy-kwh),
                    total-produced: (+ (get total-produced current-balance) energy-kwh),
                    total-consumed: (get total-consumed current-balance),
                    total-traded: (get total-traded current-balance),
                    last-updated: current-time,
                    net-position: (+ (get net-position current-balance) (to-int energy-kwh))
                }
            )
            
            ;; Issue green credits for renewable energy
            (if (> green-credits-earned u0)
                (issue-green-credits tx-sender energy-kwh production-source current-time)
                u0
            )
            
            ;; Update counters
            (var-set production-record-counter record-id)
            
            (ok record-id)
        )
    )
)

;; Verify energy production (admin only)
(define-public (verify-production (record-id uint))
    (let
        (
            (production (unwrap! (map-get? production-records { id: record-id }) ERR-PRODUCER-NOT-FOUND))
            (current-time burn-block-height)
        )
        (begin
            (asserts! (is-contract-admin) ERR-UNAUTHORIZED)
            (asserts! (not (get verified production)) ERR-INVALID-PARAMS)
            
            (map-set production-records
                { id: record-id }
                (merge production {
                    verified: true,
                    verification-date: (some current-time)
                })
            )
            
            (ok true)
        )
    )
)

;; =============================================================================
;; ENERGY TRADING FUNCTIONS
;; =============================================================================

;; Create energy offer (sell order)
(define-public (create-energy-offer
    (energy-kwh uint)
    (price-per-kwh uint)
    (trade-type uint)
    (delivery-date uint)
)
    (let
        (
            (trade-id (+ (var-get trade-counter) u1))
            (current-time burn-block-height)
            (expires-at (+ current-time (var-get max-trade-duration)))
            (total-price (* energy-kwh price-per-kwh))
            (seller-balance (unwrap! (map-get? energy-balances { member: tx-sender }) ERR-MEMBER-NOT-FOUND))
        )
        (begin
            ;; Validation
            (asserts! (is-market-open) ERR-MARKET-CLOSED)
            (asserts! (> energy-kwh u0) ERR-INVALID-ENERGY-AMOUNT)
            (asserts! (> price-per-kwh u0) ERR-INVALID-PARAMS)
            (asserts! (and (>= trade-type u1) (<= trade-type u3)) ERR-INVALID-TRADE-TYPE)
            (asserts! (>= (get available-kwh seller-balance) energy-kwh) ERR-ENERGY-BALANCE-INSUFFICIENT)
            (asserts! (>= delivery-date current-time) ERR-INVALID-PARAMS)
            
            ;; Create trade offer
            (map-set energy-trades
                { id: trade-id }
                {
                    seller: tx-sender,
                    buyer: none,
                    energy-kwh: energy-kwh,
                    price-per-kwh: price-per-kwh,
                    total-price: total-price,
                    trade-type: trade-type,
                    delivery-date: delivery-date,
                    created-at: current-time,
                    expires-at: expires-at,
                    completed: false,
                    completed-at: none,
                    cancelled: false
                }
            )
            
            ;; Reserve energy in seller's balance
            (map-set energy-balances
                { member: tx-sender }
                (merge seller-balance {
                    available-kwh: (- (get available-kwh seller-balance) energy-kwh),
                    last-updated: current-time
                })
            )
            
            ;; Update counter
            (var-set trade-counter trade-id)
            
            (ok trade-id)
        )
    )
)

;; Buy energy from available offer
(define-public (buy-energy (trade-id uint))
    (let
        (
            (trade (unwrap! (map-get? energy-trades { id: trade-id }) ERR-TRADE-NOT-FOUND))
            (current-time burn-block-height)
            (market-fee (/ (* (get total-price trade) (var-get market-fee-percent)) u100))
            (seller-payment (- (get total-price trade) market-fee))
            (buyer-balance (default-to
                { available-kwh: u0, total-produced: u0, total-consumed: u0, 
                  total-traded: u0, last-updated: u0, net-position: 0 }
                (map-get? energy-balances { member: tx-sender })
            ))
        )
        (begin
            ;; Validation
            (asserts! (is-market-open) ERR-MARKET-CLOSED)
            (asserts! (not (get completed trade)) ERR-TRADE-ALREADY-COMPLETED)
            (asserts! (not (get cancelled trade)) ERR-TRADE-NOT-FOUND)
            (asserts! (<= current-time (get expires-at trade)) ERR-TRADE-EXPIRED)
            (asserts! (not (is-eq tx-sender (get seller trade))) ERR-SELF-TRADE-NOT-ALLOWED)
            
            ;; Transfer payment from buyer to seller
            (try! (stx-transfer? seller-payment tx-sender (get seller trade)))
            
            ;; Transfer platform fee to contract
            (try! (stx-transfer? market-fee tx-sender (as-contract tx-sender)))
            
            ;; Update trade as completed
            (map-set energy-trades
                { id: trade-id }
                (merge trade {
                    buyer: (some tx-sender),
                    completed: true,
                    completed-at: (some current-time)
                })
            )
            
            ;; Update buyer's energy balance
            (map-set energy-balances
                { member: tx-sender }
                {
                    available-kwh: (+ (get available-kwh buyer-balance) (get energy-kwh trade)),
                    total-produced: (get total-produced buyer-balance),
                    total-consumed: (get total-consumed buyer-balance),
                    total-traded: (+ (get total-traded buyer-balance) (get energy-kwh trade)),
                    last-updated: current-time,
                    net-position: (+ (get net-position buyer-balance) (to-int (get energy-kwh trade)))
                }
            )
            
            ;; Update trading statistics
            (update-trading-stats tx-sender true (get energy-kwh trade) (get total-price trade))
            (update-trading-stats (get seller trade) false (get energy-kwh trade) seller-payment)
            
            ;; Update market statistics
            (var-set total-energy-traded (+ (var-get total-energy-traded) (get energy-kwh trade)))
            (var-set total-trade-value (+ (var-get total-trade-value) (get total-price trade)))
            
            (ok (get energy-kwh trade))
        )
    )
)

;; Cancel energy offer
(define-public (cancel-energy-offer (trade-id uint))
    (let
        (
            (trade (unwrap! (map-get? energy-trades { id: trade-id }) ERR-TRADE-NOT-FOUND))
            (current-time burn-block-height)
            (seller-balance (unwrap! (map-get? energy-balances { member: tx-sender }) ERR-MEMBER-NOT-FOUND))
        )
        (begin
            ;; Validation
            (asserts! (is-eq tx-sender (get seller trade)) ERR-UNAUTHORIZED)
            (asserts! (not (get completed trade)) ERR-TRADE-ALREADY-COMPLETED)
            (asserts! (not (get cancelled trade)) ERR-INVALID-PARAMS)
            
            ;; Mark trade as cancelled
            (map-set energy-trades
                { id: trade-id }
                (merge trade { cancelled: true })
            )
            
            ;; Return energy to seller's available balance
            (map-set energy-balances
                { member: tx-sender }
                (merge seller-balance {
                    available-kwh: (+ (get available-kwh seller-balance) (get energy-kwh trade)),
                    last-updated: current-time
                })
            )
            
            (ok true)
        )
    )
)

;; =============================================================================
;; GREEN CREDITS FUNCTIONS
;; =============================================================================

;; Issue green credits for renewable energy production
(define-private (issue-green-credits
    (producer principal)
    (energy-kwh uint)
    (source-type uint)
    (issue-date uint)
)
    (let
        (
            (credit-id (+ (var-get green-credit-counter) u1))
            (expiry-date (+ issue-date u52560)) ;; 1 year expiry (~365 days)
        )
        (begin
            (map-set green-credits
                { id: credit-id }
                {
                    owner: producer,
                    energy-kwh: energy-kwh,
                    production-source: source-type,
                    issued-date: issue-date,
                    expiry-date: expiry-date,
                    traded: false,
                    trade-price: none
                }
            )
            
            (var-set green-credit-counter credit-id)
            credit-id
        )
    )
)

;; Trade green credits
(define-public (trade-green-credits (credit-id uint) (price uint) (buyer principal))
    (let
        (
            (credit (unwrap! (map-get? green-credits { id: credit-id }) ERR-TRADE-NOT-FOUND))
            (current-time burn-block-height)
        )
        (begin
            ;; Validation
            (asserts! (is-eq tx-sender (get owner credit)) ERR-UNAUTHORIZED)
            (asserts! (not (get traded credit)) ERR-TRADE-ALREADY-COMPLETED)
            (asserts! (<= current-time (get expiry-date credit)) ERR-TRADE-EXPIRED)
            (asserts! (> price u0) ERR-INVALID-PARAMS)
            
            ;; Transfer payment from buyer to seller
            (try! (stx-transfer? price buyer tx-sender))
            
            ;; Update credit ownership
            (map-set green-credits
                { id: credit-id }
                (merge credit {
                    owner: buyer,
                    traded: true,
                    trade-price: (some price)
                })
            )
            
            (ok true)
        )
    )
)

;; =============================================================================
;; CONSUMPTION TRACKING FUNCTIONS
;; =============================================================================

;; Record energy consumption
(define-public (record-energy-consumption
    (kwh-consumed uint)
    (cost-ustx uint)
    (source-mix (list 5 uint))
    (is-peak-usage bool)
)
    (let
        (
            (current-time burn-block-height)
            (consumption-date (/ current-time u144)) ;; Daily aggregation
            (current-balance (default-to
                { available-kwh: u0, total-produced: u0, total-consumed: u0, 
                  total-traded: u0, last-updated: u0, net-position: 0 }
                (map-get? energy-balances { member: tx-sender })
            ))
        )
        (begin
            ;; Validation
            (asserts! (> kwh-consumed u0) ERR-INVALID-ENERGY-AMOUNT)
            (asserts! (> cost-ustx u0) ERR-INVALID-PARAMS)
            (asserts! (is-eq (len source-mix) u5) ERR-INVALID-PARAMS)
            
            ;; Record consumption
            (map-set consumption-records
                { member: tx-sender, date: consumption-date }
                {
                    kwh-consumed: kwh-consumed,
                    cost-ustx: cost-ustx,
                    source-mix: source-mix,
                    peak-usage: is-peak-usage
                }
            )
            
            ;; Update energy balance
            (map-set energy-balances
                { member: tx-sender }
                (merge current-balance {
                    total-consumed: (+ (get total-consumed current-balance) kwh-consumed),
                    last-updated: current-time,
                    net-position: (- (get net-position current-balance) (to-int kwh-consumed))
                })
            )
            
            (ok true)
        )
    )
)

;; =============================================================================
;; UTILITY FUNCTIONS
;; =============================================================================

;; Update trading statistics for a member
(define-private (update-trading-stats
    (member principal)
    (is-buy bool)
    (energy-amount uint)
    (trade-value uint)
)
    (let
        (
            (current-stats (default-to
                { total-bought: u0, total-sold: u0, total-spent: u0, total-earned: u0,
                  green-credits-earned: u0, trades-completed: u0, average-buy-price: u0,
                  average-sell-price: u0 }
                (map-get? trading-stats { member: member })
            ))
        )
        (if is-buy
            ;; Update buy statistics
            (map-set trading-stats
                { member: member }
                (merge current-stats {
                    total-bought: (+ (get total-bought current-stats) energy-amount),
                    total-spent: (+ (get total-spent current-stats) trade-value),
                    trades-completed: (+ (get trades-completed current-stats) u1),
                    average-buy-price: (if (> (get total-bought current-stats) u0)
                        (/ (get total-spent current-stats) (get total-bought current-stats))
                        u0
                    )
                })
            )
            ;; Update sell statistics
            (map-set trading-stats
                { member: member }
                (merge current-stats {
                    total-sold: (+ (get total-sold current-stats) energy-amount),
                    total-earned: (+ (get total-earned current-stats) trade-value),
                    trades-completed: (+ (get trades-completed current-stats) u1),
                    average-sell-price: (if (> (get total-sold current-stats) u0)
                        (/ (get total-earned current-stats) (get total-sold current-stats))
                        u0
                    )
                })
            )
        )
    )
)

;; Calculate dynamic market price based on supply and demand
(define-public (update-market-price)
    (let
        (
            (base-price (var-get base-energy-price))
            ;; This would use more complex algorithm in production
            ;; For now, keep current price
            (new-price base-price)
        )
        (begin
            (asserts! (is-contract-admin) ERR-UNAUTHORIZED)
            (var-set current-market-price new-price)
            (ok new-price)
        )
    )
)

;; =============================================================================
;; READ-ONLY FUNCTIONS
;; =============================================================================

;; Get energy trade details
(define-read-only (get-energy-trade (trade-id uint))
    (map-get? energy-trades { id: trade-id })
)

;; Get member's energy balance
(define-read-only (get-energy-balance (member principal))
    (map-get? energy-balances { member: member })
)

;; Get production record
(define-read-only (get-production-record (record-id uint))
    (map-get? production-records { id: record-id })
)

;; Get green credit details
(define-read-only (get-green-credit (credit-id uint))
    (map-get? green-credits { id: credit-id })
)

;; Get member's consumption for a date
(define-read-only (get-consumption-record (member principal) (date uint))
    (map-get? consumption-records { member: member, date: date })
)

;; Get trading statistics for member
(define-read-only (get-trading-stats (member principal))
    (map-get? trading-stats { member: member })
)

;; Get current market price
(define-read-only (get-market-price)
    (var-get current-market-price)
)

;; Get market statistics
(define-read-only (get-market-stats)
    {
        total-energy-traded: (var-get total-energy-traded),
        total-trade-value: (var-get total-trade-value),
        current-price: (var-get current-market-price),
        total-trades: (var-get trade-counter),
        total-production-records: (var-get production-record-counter),
        total-green-credits: (var-get green-credit-counter),
        market-open: (var-get market-open)
    }
)

;; Get trading settings
(define-read-only (get-trading-settings)
    {
        base-energy-price: (var-get base-energy-price),
        market-fee-percent: (var-get market-fee-percent),
        green-credit-rate: (var-get green-credit-rate),
        max-trade-duration: (var-get max-trade-duration)
    }
)

;; Get contract admin
(define-read-only (get-contract-admin)
    (var-get contract-admin)
)


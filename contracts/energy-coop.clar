;; EnerDAO - Energy Cooperative Contract
;; Tokenized community energy cooperatives with democratic governance

;; =============================================================================
;; ERROR CONSTANTS
;; =============================================================================

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-PARAMS (err u101))
(define-constant ERR-MEMBER-NOT-FOUND (err u102))
(define-constant ERR-PROJECT-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-INVALID-VOTING-PERIOD (err u105))
(define-constant ERR-PROJECT-NOT-OPERATIONAL (err u106))
(define-constant ERR-MAX-OWNERSHIP-EXCEEDED (err u109))
(define-constant ERR-MIN-INVESTMENT-NOT-MET (err u110))
(define-constant ERR-ALREADY-VOTED (err u111))
(define-constant ERR-VOTING-CLOSED (err u112))
(define-constant ERR-PROJECT-ALREADY-FUNDED (err u113))
(define-constant ERR-INSUFFICIENT-SHARES (err u114))
(define-constant ERR-NO-DIVIDENDS-AVAILABLE (err u115))

;; =============================================================================
;; DATA VARIABLES
;; =============================================================================

;; Contract admin (deployer by default)
(define-data-var contract-admin principal tx-sender)

;; Cooperative settings
(define-data-var min-investment-ustx uint u100000000) ;; 100 STX minimum
(define-data-var max-ownership-percent uint u20) ;; 20% max ownership
(define-data-var voting-period-blocks uint u1008) ;; ~7 days
(define-data-var quorum-percent uint u30) ;; 30% participation required
(define-data-var approval-threshold uint u60) ;; 60% majority required

;; Counters
(define-data-var member-counter uint u0)
(define-data-var project-counter uint u0)
(define-data-var vote-counter uint u0)

;; Financial tracking
(define-data-var total-shares uint u0)
(define-data-var total-investment uint u0)
(define-data-var available-dividends uint u0)
(define-data-var total-energy-revenue uint u0)

;; =============================================================================
;; DATA MAPS
;; =============================================================================

;; Member information
(define-map members
    { wallet: principal }
    {
        id: uint,
        shares: uint,
        investment: uint,
        energy-consumed: uint,
        energy-produced: uint,
        dividends-claimed: uint,
        join-date: uint,
        active: bool
    }
)

;; Energy projects
(define-map projects
    { id: uint }
    {
        name: (string-ascii 100),
        description: (string-ascii 500),
        project-type: uint, ;; 1=solar, 2=wind, 3=hydro, 4=storage
        capacity-kw: uint,
        cost-ustx: uint,
        funding-raised: uint,
        funding-target: uint,
        start-date: uint,
        completion-date: (optional uint),
        operational: bool,
        created-by: principal,
        created-at: uint,
        votes-for: uint,
        votes-against: uint,
        voting-ends: uint,
        approved: bool,
        funded: bool
    }
)

;; Project investments by members
(define-map project-investments
    { project-id: uint, member: principal }
    {
        amount: uint,
        shares-earned: uint,
        investment-date: uint
    }
)

;; Voting records
(define-map votes
    { project-id: uint, voter: principal }
    {
        vote: bool, ;; true = for, false = against
        shares-used: uint,
        vote-date: uint
    }
)

;; Dividend distribution tracking
(define-map dividend-claims
    { member: principal, distribution-id: uint }
    {
        amount: uint,
        claimed-date: uint
    }
)

;; Project performance tracking
(define-map project-performance
    { project-id: uint }
    {
        total-energy-generated: uint, ;; kWh
        total-revenue: uint, ;; microSTX
        last-update: uint,
        roi-percentage: uint
    }
)

;; =============================================================================
;; AUTHORIZATION FUNCTIONS
;; =============================================================================

;; Check if caller is contract admin
(define-private (is-contract-admin)
    (is-eq tx-sender (var-get contract-admin))
)

;; Check if caller is a cooperative member
(define-private (is-member (wallet principal))
    (is-some (map-get? members { wallet: wallet }))
)

;; Check if member is active
(define-private (is-active-member (wallet principal))
    (let
        (
            (member (map-get? members { wallet: wallet }))
        )
        (and (is-some member) (get active (unwrap-panic member)))
    )
)

;; =============================================================================
;; MEMBERSHIP FUNCTIONS
;; =============================================================================

;; Join the cooperative by purchasing shares
(define-public (join-cooperative (investment-amount uint))
    (let
        (
            (existing-member (map-get? members { wallet: tx-sender }))
            (current-time burn-block-height)
            (member-id (+ (var-get member-counter) u1))
            (shares-to-issue (/ investment-amount u1000000)) ;; 1 share per STX
            (current-total-shares (var-get total-shares))
            (max-shares-allowed (/ (* current-total-shares (var-get max-ownership-percent)) u100))
        )
        (begin
            ;; Validation
            (asserts! (is-none existing-member) ERR-INVALID-PARAMS)
            (asserts! (>= investment-amount (var-get min-investment-ustx)) ERR-MIN-INVESTMENT-NOT-MET)
            (asserts! (or (is-eq current-total-shares u0) (<= shares-to-issue max-shares-allowed)) ERR-MAX-OWNERSHIP-EXCEEDED)
            
            ;; Transfer STX from member to contract
            (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
            
            ;; Create member record
            (map-set members
                { wallet: tx-sender }
                {
                    id: member-id,
                    shares: shares-to-issue,
                    investment: investment-amount,
                    energy-consumed: u0,
                    energy-produced: u0,
                    dividends-claimed: u0,
                    join-date: current-time,
                    active: true
                }
            )
            
            ;; Update counters and totals
            (var-set member-counter member-id)
            (var-set total-shares (+ current-total-shares shares-to-issue))
            (var-set total-investment (+ (var-get total-investment) investment-amount))
            
            (ok member-id)
        )
    )
)

;; Additional investment to increase shares
(define-public (invest-additional (investment-amount uint))
    (let
        (
            (member (unwrap! (map-get? members { wallet: tx-sender }) ERR-MEMBER-NOT-FOUND))
            (additional-shares (/ investment-amount u1000000))
            (new-total-shares (+ (get shares member) additional-shares))
            (current-total-shares (var-get total-shares))
            (max-shares-allowed (/ (* current-total-shares (var-get max-ownership-percent)) u100))
        )
        (begin
            ;; Validation
            (asserts! (get active member) ERR-MEMBER-NOT-FOUND)
            (asserts! (> investment-amount u0) ERR-INVALID-PARAMS)
            (asserts! (<= new-total-shares max-shares-allowed) ERR-MAX-OWNERSHIP-EXCEEDED)
            
            ;; Transfer STX
            (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
            
            ;; Update member record
            (map-set members
                { wallet: tx-sender }
                (merge member {
                    shares: new-total-shares,
                    investment: (+ (get investment member) investment-amount)
                })
            )
            
            ;; Update totals
            (var-set total-shares (+ current-total-shares additional-shares))
            (var-set total-investment (+ (var-get total-investment) investment-amount))
            
            (ok new-total-shares)
        )
    )
)

;; =============================================================================
;; PROJECT MANAGEMENT FUNCTIONS
;; =============================================================================

;; Create a new energy project proposal
(define-public (create-project
    (name (string-ascii 100))
    (description (string-ascii 500))
    (project-type uint)
    (capacity-kw uint)
    (cost-ustx uint)
)
    (let
        (
            (project-id (+ (var-get project-counter) u1))
            (current-time burn-block-height)
            (voting-end-time (+ current-time (var-get voting-period-blocks)))
            (member (unwrap! (map-get? members { wallet: tx-sender }) ERR-MEMBER-NOT-FOUND))
            (required-shares-to-propose (/ (* (var-get total-shares) u5) u100)) ;; 5% of total shares
        )
        (begin
            ;; Validation
            (asserts! (get active member) ERR-MEMBER-NOT-FOUND)
            (asserts! (>= (get shares member) required-shares-to-propose) ERR-INSUFFICIENT-SHARES)
            (asserts! (> (len name) u0) ERR-INVALID-PARAMS)
            (asserts! (> (len description) u0) ERR-INVALID-PARAMS)
            (asserts! (and (>= project-type u1) (<= project-type u4)) ERR-INVALID-PARAMS)
            (asserts! (> capacity-kw u0) ERR-INVALID-PARAMS)
            (asserts! (> cost-ustx u0) ERR-INVALID-PARAMS)
            
            ;; Create project
            (map-set projects
                { id: project-id }
                {
                    name: name,
                    description: description,
                    project-type: project-type,
                    capacity-kw: capacity-kw,
                    cost-ustx: cost-ustx,
                    funding-raised: u0,
                    funding-target: cost-ustx,
                    start-date: current-time,
                    completion-date: none,
                    operational: false,
                    created-by: tx-sender,
                    created-at: current-time,
                    votes-for: u0,
                    votes-against: u0,
                    voting-ends: voting-end-time,
                    approved: false,
                    funded: false
                }
            )
            
            ;; Initialize project performance tracking
            (map-set project-performance
                { project-id: project-id }
                {
                    total-energy-generated: u0,
                    total-revenue: u0,
                    last-update: current-time,
                    roi-percentage: u0
                }
            )
            
            ;; Update counter
            (var-set project-counter project-id)
            
            (ok project-id)
        )
    )
)

;; Vote on a project proposal
(define-public (vote-on-project (project-id uint) (vote-for bool))
    (let
        (
            (project (unwrap! (map-get? projects { id: project-id }) ERR-PROJECT-NOT-FOUND))
            (member (unwrap! (map-get? members { wallet: tx-sender }) ERR-MEMBER-NOT-FOUND))
            (existing-vote (map-get? votes { project-id: project-id, voter: tx-sender }))
            (current-time burn-block-height)
            (member-shares (get shares member))
        )
        (begin
            ;; Validation
            (asserts! (get active member) ERR-MEMBER-NOT-FOUND)
            (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
            (asserts! (<= current-time (get voting-ends project)) ERR-VOTING-CLOSED)
            (asserts! (> member-shares u0) ERR-INSUFFICIENT-SHARES)
            
            ;; Record vote
            (map-set votes
                { project-id: project-id, voter: tx-sender }
                {
                    vote: vote-for,
                    shares-used: member-shares,
                    vote-date: current-time
                }
            )
            
            ;; Update project vote counts
            (map-set projects
                { id: project-id }
                (if vote-for
                    (merge project { votes-for: (+ (get votes-for project) member-shares) })
                    (merge project { votes-against: (+ (get votes-against project) member-shares) })
                )
            )
            
            (ok true)
        )
    )
)

;; Execute project vote results
(define-public (execute-project-vote (project-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { id: project-id }) ERR-PROJECT-NOT-FOUND))
            (current-time burn-block-height)
            (total-votes (+ (get votes-for project) (get votes-against project)))
            (total-shares-for-quorum (/ (* (var-get total-shares) (var-get quorum-percent)) u100))
            (votes-needed-to-approve (/ (* total-votes (var-get approval-threshold)) u100))
            (approved (and 
                (>= total-votes total-shares-for-quorum)
                (>= (get votes-for project) votes-needed-to-approve)
            ))
        )
        (begin
            ;; Validation
            (asserts! (> current-time (get voting-ends project)) ERR-INVALID-VOTING-PERIOD)
            (asserts! (not (get approved project)) ERR-INVALID-PARAMS)
            
            ;; Update project with results
            (map-set projects
                { id: project-id }
                (merge project { approved: approved })
            )
            
            (ok approved)
        )
    )
)

;; Fund an approved project
(define-public (fund-project (project-id uint) (funding-amount uint))
    (let
        (
            (project (unwrap! (map-get? projects { id: project-id }) ERR-PROJECT-NOT-FOUND))
            (member (unwrap! (map-get? members { wallet: tx-sender }) ERR-MEMBER-NOT-FOUND))
            (current-time burn-block-height)
            (new-funding-total (+ (get funding-raised project) funding-amount))
            (shares-earned (/ funding-amount u1000000)) ;; 1 share per STX invested
        )
        (begin
            ;; Validation
            (asserts! (get active member) ERR-MEMBER-NOT-FOUND)
            (asserts! (get approved project) ERR-PROJECT-NOT-FOUND)
            (asserts! (not (get funded project)) ERR-PROJECT-ALREADY-FUNDED)
            (asserts! (> funding-amount u0) ERR-INVALID-PARAMS)
            (asserts! (<= new-funding-total (get funding-target project)) ERR-INVALID-PARAMS)
            
            ;; Transfer funds
            (try! (stx-transfer? funding-amount tx-sender (as-contract tx-sender)))
            
            ;; Record investment
            (let
                (
                    (existing-investment (map-get? project-investments { project-id: project-id, member: tx-sender }))
                    (previous-amount (default-to u0 (get amount existing-investment)))
                    (previous-shares (default-to u0 (get shares-earned existing-investment)))
                )
                (map-set project-investments
                    { project-id: project-id, member: tx-sender }
                    {
                        amount: (+ funding-amount previous-amount),
                        shares-earned: (+ shares-earned previous-shares),
                        investment-date: current-time
                    }
                )
            )
            
            ;; Update project funding
            (let ((updated-project (merge project { funding-raised: new-funding-total })))
                ;; Check if fully funded
                (if (is-eq new-funding-total (get funding-target project))
                    (map-set projects
                        { id: project-id }
                        (merge updated-project { funded: true })
                    )
                    (map-set projects { id: project-id } updated-project)
                )
            )
            
            ;; Update member shares
            (map-set members
                { wallet: tx-sender }
                (merge member {
                    shares: (+ (get shares member) shares-earned),
                    investment: (+ (get investment member) funding-amount)
                })
            )
            
            ;; Update totals
            (var-set total-shares (+ (var-get total-shares) shares-earned))
            (var-set total-investment (+ (var-get total-investment) funding-amount))
            
            (ok shares-earned)
        )
    )
)

;; Mark project as operational
(define-public (set-project-operational (project-id uint))
    (let
        (
            (project (unwrap! (map-get? projects { id: project-id }) ERR-PROJECT-NOT-FOUND))
            (current-time burn-block-height)
        )
        (begin
            ;; Only admin can mark operational
            (asserts! (is-contract-admin) ERR-UNAUTHORIZED)
            (asserts! (get funded project) ERR-PROJECT-NOT-OPERATIONAL)
            
            (map-set projects
                { id: project-id }
                (merge project {
                    operational: true,
                    completion-date: (some current-time)
                })
            )
            
            (ok true)
        )
    )
)

;; =============================================================================
;; DIVIDEND FUNCTIONS
;; =============================================================================

;; Distribute energy revenue as dividends
(define-public (distribute-energy-revenue (revenue-amount uint))
    (begin
        ;; Only admin can distribute revenue
        (asserts! (is-contract-admin) ERR-UNAUTHORIZED)
        (asserts! (> revenue-amount u0) ERR-INVALID-PARAMS)
        
        ;; Update available dividends and total revenue
        (var-set available-dividends (+ (var-get available-dividends) revenue-amount))
        (var-set total-energy-revenue (+ (var-get total-energy-revenue) revenue-amount))
        
        (ok revenue-amount)
    )
)

;; Claim dividends based on share ownership
(define-public (claim-dividends)
    (let
        (
            (member (unwrap! (map-get? members { wallet: tx-sender }) ERR-MEMBER-NOT-FOUND))
            (member-shares (get shares member))
            (total-shares-current (var-get total-shares))
            (available-div (var-get available-dividends))
            (member-dividend (if (> total-shares-current u0)
                (/ (* available-div member-shares) total-shares-current)
                u0
            ))
        )
        (begin
            ;; Validation
            (asserts! (get active member) ERR-MEMBER-NOT-FOUND)
            (asserts! (> member-dividend u0) ERR-NO-DIVIDENDS-AVAILABLE)
            
            ;; Transfer dividend
            (try! (as-contract (stx-transfer? member-dividend tx-sender tx-sender)))
            
            ;; Update member dividends claimed
            (map-set members
                { wallet: tx-sender }
                (merge member {
                    dividends-claimed: (+ (get dividends-claimed member) member-dividend)
                })
            )
            
            ;; Reduce available dividends
            (var-set available-dividends (- available-div member-dividend))
            
            (ok member-dividend)
        )
    )
)

;; =============================================================================
;; READ-ONLY FUNCTIONS
;; =============================================================================

;; Get member information
(define-read-only (get-member (wallet principal))
    (map-get? members { wallet: wallet })
)

;; Get project details
(define-read-only (get-project (project-id uint))
    (map-get? projects { id: project-id })
)

;; Get project performance
(define-read-only (get-project-performance (project-id uint))
    (map-get? project-performance { project-id: project-id })
)

;; Get member's investment in specific project
(define-read-only (get-project-investment (project-id uint) (member principal))
    (map-get? project-investments { project-id: project-id, member: member })
)

;; Get voting power for member
(define-read-only (get-voting-power (member principal))
    (let
        (
            (member-data (map-get? members { wallet: member }))
        )
        (if (is-some member-data)
            (get shares (unwrap-panic member-data))
            u0
        )
    )
)

;; Get cooperative statistics
(define-read-only (get-coop-stats)
    {
        total-members: (var-get member-counter),
        total-projects: (var-get project-counter),
        total-shares: (var-get total-shares),
        total-investment: (var-get total-investment),
        available-dividends: (var-get available-dividends),
        total-energy-revenue: (var-get total-energy-revenue)
    }
)

;; Get governance settings
(define-read-only (get-governance-settings)
    {
        min-investment-ustx: (var-get min-investment-ustx),
        max-ownership-percent: (var-get max-ownership-percent),
        voting-period-blocks: (var-get voting-period-blocks),
        quorum-percent: (var-get quorum-percent),
        approval-threshold: (var-get approval-threshold)
    }
)

;; Get contract admin
(define-read-only (get-contract-admin)
    (var-get contract-admin)
)

;; Calculate member's dividend share
(define-read-only (calculate-dividend-share (member principal))
    (let
        (
            (member-data (map-get? members { wallet: member }))
            (member-shares (if (is-some member-data) (get shares (unwrap-panic member-data)) u0))
            (total-shares-current (var-get total-shares))
            (available-div (var-get available-dividends))
        )
        (if (and (> total-shares-current u0) (> member-shares u0))
            (/ (* available-div member-shares) total-shares-current)
            u0
        )
    )
)


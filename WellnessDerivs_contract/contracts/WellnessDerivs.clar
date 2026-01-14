;; title: WellnessDerivs
;; version: 1.0.0
;; summary: Derivatives contract for wellness tokens tracking screen time reduction and digital detox
;; description: Mints wellness derivative tokens based on verified behavior data from oracles,
;;              rewarding users for screen time reduction and digital detox adoption

;; ==========================================
;; TRAITS
;; ==========================================

;; ==========================================
;; TOKEN DEFINITIONS
;; ==========================================

;; Wellness Derivative Token - fungible token representing wellness achievements
(define-fungible-token wellness-token)

;; ==========================================
;; CONSTANTS
;; ==========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ORACLE-NOT-REGISTERED (err u101))
(define-constant ERR-INVALID-DATA (err u102))
(define-constant ERR-ALREADY-CLAIMED (err u103))
(define-constant ERR-INSUFFICIENT-REDUCTION (err u104))
(define-constant ERR-USER-NOT-REGISTERED (err u105))
(define-constant ERR-ORACLE-ALREADY-REGISTERED (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-DERIVATIVE-NOT-FOUND (err u108))
(define-constant ERR-DERIVATIVE-EXPIRED (err u109))
(define-constant ERR-INSUFFICIENT-BALANCE (err u110))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Token reward multipliers (in basis points, 100 = 1x)
(define-constant SCREEN-TIME-MULTIPLIER u150)  ;; 1.5x multiplier for screen time reduction
(define-constant DETOX-STREAK-MULTIPLIER u200) ;; 2x multiplier for detox streaks
(define-constant BASE-REWARD u1000000)         ;; Base reward amount (1 token with 6 decimals)

;; Minimum thresholds
(define-constant MIN-SCREEN-REDUCTION-PERCENT u10)  ;; Minimum 10% screen time reduction
(define-constant MIN-DETOX-HOURS u4)                ;; Minimum 4 hours of digital detox

;; Derivative contract duration (in blocks, ~1 week)
(define-constant DERIVATIVE-DURATION u1008)

;; ==========================================
;; DATA VARIABLES
;; ==========================================

;; Total derivatives issued
(define-data-var derivative-nonce uint u0)

;; Protocol paused state
(define-data-var protocol-paused bool false)

;; Total wellness tokens minted
(define-data-var total-minted uint u0)

;; ==========================================
;; DATA MAPS
;; ==========================================

;; Registered oracles that can submit behavior data
(define-map oracles principal bool)

;; User wellness profiles
(define-map user-profiles
    principal
    {
        registered-at: uint,
        baseline-screen-time: uint,     ;; Daily baseline in minutes
        total-tokens-earned: uint,
        detox-streak-days: uint,
        last-claim-block: uint
    }
)

;; Behavior data submissions from oracles
(define-map behavior-data
    { user: principal, epoch: uint }
    {
        screen-time-minutes: uint,
        detox-hours: uint,
        oracle: principal,
        submitted-at: uint,
        claimed: bool
    }
)

;; Wellness derivative contracts
(define-map derivatives
    uint
    {
        owner: principal,
        created-at: uint,
        expires-at: uint,
        target-reduction: uint,         ;; Target screen time reduction %
        stake-amount: uint,             ;; Tokens staked
        settled: bool,
        payout-multiplier: uint         ;; Payout multiplier if target met (basis points)
    }
)

;; User derivative positions
(define-map user-derivatives
    principal
    (list 20 uint)
)

;; ==========================================
;; PRIVATE FUNCTIONS
;; ==========================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if principal is registered oracle
(define-private (is-oracle (oracle principal))
    (default-to false (map-get? oracles oracle))
)

;; Calculate reward based on screen time reduction
(define-private (calculate-screen-reward (baseline uint) (current uint))
    (let (
        (reduction (if (> baseline current)
                      (- baseline current)
                      u0))
        (reduction-percent (if (> baseline u0)
                              (/ (* reduction u100) baseline)
                              u0))
    )
        (if (>= reduction-percent MIN-SCREEN-REDUCTION-PERCENT)
            (* (/ (* BASE-REWARD reduction-percent) u100) (/ SCREEN-TIME-MULTIPLIER u100))
            u0
        )
    )
)

;; Calculate reward based on detox hours
(define-private (calculate-detox-reward (detox-hours uint) (streak-days uint))
    (let (
        (base-detox-reward (if (>= detox-hours MIN-DETOX-HOURS)
                              (* (/ (* BASE-REWARD detox-hours) u24) (/ DETOX-STREAK-MULTIPLIER u100))
                              u0))
        (streak-bonus (if (> streak-days u0)
                         (/ (* base-detox-reward streak-days) u10)
                         u0))
    )
        (+ base-detox-reward streak-bonus)
    )
)

;; ==========================================
;; PUBLIC FUNCTIONS
;; ==========================================

;; Register a new oracle (admin only)
(define-public (register-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-oracle oracle)) ERR-ORACLE-ALREADY-REGISTERED)
        (ok (map-set oracles oracle true))
    )
)

;; Remove an oracle (admin only)
(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (is-oracle oracle) ERR-ORACLE-NOT-REGISTERED)
        (ok (map-delete oracles oracle))
    )
)

;; Register user with baseline screen time
(define-public (register-user (baseline-screen-time uint))
    (begin
        (asserts! (> baseline-screen-time u0) ERR-INVALID-DATA)
        (asserts! (is-none (map-get? user-profiles tx-sender)) ERR-ORACLE-ALREADY-REGISTERED)
        (ok (map-set user-profiles tx-sender {
            registered-at: stacks-block-height,
            baseline-screen-time: baseline-screen-time,
            total-tokens-earned: u0,
            detox-streak-days: u0,
            last-claim-block: u0
        }))
    )
)

;; Oracle submits behavior data for a user
(define-public (submit-behavior-data
    (user principal)
    (epoch uint)
    (screen-time-minutes uint)
    (detox-hours uint))
    (begin
        (asserts! (is-oracle tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (map-get? user-profiles user)) ERR-USER-NOT-REGISTERED)
        (asserts! (<= detox-hours u24) ERR-INVALID-DATA)
        (ok (map-set behavior-data
            { user: user, epoch: epoch }
            {
                screen-time-minutes: screen-time-minutes,
                detox-hours: detox-hours,
                oracle: tx-sender,
                submitted-at: stacks-block-height,
                claimed: false
            }
        ))
    )
)

;; User claims wellness tokens based on submitted behavior data
(define-public (claim-wellness-tokens (epoch uint))
    (let (
        (user tx-sender)
        (data (unwrap! (map-get? behavior-data { user: user, epoch: epoch }) ERR-INVALID-DATA))
        (profile (unwrap! (map-get? user-profiles user) ERR-USER-NOT-REGISTERED))
        (screen-reward (calculate-screen-reward
            (get baseline-screen-time profile)
            (get screen-time-minutes data)))
        (detox-reward (calculate-detox-reward
            (get detox-hours data)
            (get detox-streak-days profile)))
        (total-reward (+ screen-reward detox-reward))
    )
        (asserts! (not (get claimed data)) ERR-ALREADY-CLAIMED)
        (asserts! (> total-reward u0) ERR-INSUFFICIENT-REDUCTION)

        ;; Update behavior data as claimed
        (map-set behavior-data
            { user: user, epoch: epoch }
            (merge data { claimed: true })
        )

        ;; Update user profile
        (map-set user-profiles user
            (merge profile {
                total-tokens-earned: (+ (get total-tokens-earned profile) total-reward),
                last-claim-block: stacks-block-height,
                detox-streak-days: (if (>= (get detox-hours data) MIN-DETOX-HOURS)
                                      (+ (get detox-streak-days profile) u1)
                                      u0)
            })
        )

        ;; Update total minted
        (var-set total-minted (+ (var-get total-minted) total-reward))

        ;; Mint tokens to user
        (ft-mint? wellness-token total-reward user)
    )
)

;; Create a wellness derivative contract
(define-public (create-derivative (target-reduction uint) (stake-amount uint) (payout-multiplier uint))
    (let (
        (derivative-id (var-get derivative-nonce))
        (user tx-sender)
    )
        (asserts! (not (var-get protocol-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (>= target-reduction MIN-SCREEN-REDUCTION-PERCENT) ERR-INVALID-DATA)
        (asserts! (> stake-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> payout-multiplier u100) ERR-INVALID-DATA)
        (asserts! (is-some (map-get? user-profiles user)) ERR-USER-NOT-REGISTERED)

        ;; Transfer stake from user
        (try! (ft-transfer? wellness-token stake-amount user (as-contract tx-sender)))

        ;; Create derivative
        (map-set derivatives derivative-id {
            owner: user,
            created-at: stacks-block-height,
            expires-at: (+ stacks-block-height DERIVATIVE-DURATION),
            target-reduction: target-reduction,
            stake-amount: stake-amount,
            settled: false,
            payout-multiplier: payout-multiplier
        })

        ;; Update nonce
        (var-set derivative-nonce (+ derivative-id u1))

        (ok derivative-id)
    )
)

;; Settle a derivative contract based on actual behavior
(define-public (settle-derivative (derivative-id uint) (epoch uint))
    (let (
        (derivative (unwrap! (map-get? derivatives derivative-id) ERR-DERIVATIVE-NOT-FOUND))
        (owner (get owner derivative))
        (data (unwrap! (map-get? behavior-data { user: owner, epoch: epoch }) ERR-INVALID-DATA))
        (profile (unwrap! (map-get? user-profiles owner) ERR-USER-NOT-REGISTERED))
        (baseline (get baseline-screen-time profile))
        (current (get screen-time-minutes data))
        (actual-reduction (if (> baseline current)
                            (/ (* (- baseline current) u100) baseline)
                            u0))
        (target-met (>= actual-reduction (get target-reduction derivative)))
    )
        (asserts! (not (get settled derivative)) ERR-ALREADY-CLAIMED)
        (asserts! (>= stacks-block-height (get expires-at derivative)) ERR-DERIVATIVE-EXPIRED)

        ;; Mark as settled
        (map-set derivatives derivative-id
            (merge derivative { settled: true })
        )

        ;; Calculate and transfer payout
        (if target-met
            ;; Target met - user gets stake * multiplier
            (let (
                (payout (/ (* (get stake-amount derivative) (get payout-multiplier derivative)) u100))
            )
                (as-contract (ft-transfer? wellness-token payout tx-sender owner))
            )
            ;; Target not met - stake is burned (not returned)
            (ok true)
        )
    )
)

;; Transfer wellness tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
        (try! (ft-transfer? wellness-token amount sender recipient))
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; Admin: Pause/unpause protocol
(define-public (set-protocol-paused (paused bool))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (ok (var-set protocol-paused paused))
    )
)

;; Update user baseline (admin only, for recalibration)
(define-public (update-user-baseline (user principal) (new-baseline uint))
    (let (
        (profile (unwrap! (map-get? user-profiles user) ERR-USER-NOT-REGISTERED))
    )
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> new-baseline u0) ERR-INVALID-DATA)
        (ok (map-set user-profiles user
            (merge profile { baseline-screen-time: new-baseline })
        ))
    )
)

;; ==========================================
;; READ-ONLY FUNCTIONS
;; ==========================================

;; Get user profile
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles user)
)

;; Get behavior data for user and epoch
(define-read-only (get-behavior-data (user principal) (epoch uint))
    (map-get? behavior-data { user: user, epoch: epoch })
)

;; Get derivative details
(define-read-only (get-derivative (derivative-id uint))
    (map-get? derivatives derivative-id)
)

;; Check if oracle is registered
(define-read-only (is-registered-oracle (oracle principal))
    (is-oracle oracle)
)

;; Get total tokens minted
(define-read-only (get-total-minted)
    (var-get total-minted)
)

;; Get current derivative nonce
(define-read-only (get-derivative-count)
    (var-get derivative-nonce)
)

;; Get protocol paused state
(define-read-only (get-protocol-paused)
    (var-get protocol-paused)
)

;; Get token balance
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance wellness-token account))
)

;; Get token name
(define-read-only (get-name)
    (ok "Wellness Derivative Token")
)

;; Get token symbol
(define-read-only (get-symbol)
    (ok "WDTX")
)

;; Get token decimals
(define-read-only (get-decimals)
    (ok u6)
)

;; Get total supply
(define-read-only (get-total-supply)
    (ok (ft-get-supply wellness-token))
)

;; Calculate potential reward for given behavior
(define-read-only (calculate-potential-reward (user principal) (screen-time uint) (detox-hours uint))
    (match (map-get? user-profiles user)
        profile
        (let (
            (screen-reward (calculate-screen-reward (get baseline-screen-time profile) screen-time))
            (detox-reward (calculate-detox-reward detox-hours (get detox-streak-days profile)))
        )
            (ok (+ screen-reward detox-reward))
        )
        ERR-USER-NOT-REGISTERED
    )
)

;; Check if derivative target was met
(define-read-only (check-derivative-status (derivative-id uint) (epoch uint))
    (match (map-get? derivatives derivative-id)
        derivative
        (match (map-get? behavior-data { user: (get owner derivative), epoch: epoch })
            data
            (match (map-get? user-profiles (get owner derivative))
                profile
                (let (
                    (baseline (get baseline-screen-time profile))
                    (current (get screen-time-minutes data))
                    (actual-reduction (if (> baseline current)
                                        (/ (* (- baseline current) u100) baseline)
                                        u0))
                )
                    (ok {
                        target-reduction: (get target-reduction derivative),
                        actual-reduction: actual-reduction,
                        target-met: (>= actual-reduction (get target-reduction derivative)),
                        settled: (get settled derivative)
                    })
                )
                ERR-USER-NOT-REGISTERED
            )
            ERR-INVALID-DATA
        )
        ERR-DERIVATIVE-NOT-FOUND
    )
)

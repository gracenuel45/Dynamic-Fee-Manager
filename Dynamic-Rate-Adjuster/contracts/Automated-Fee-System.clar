;; Dynamic Fee Adjustment Mechanism Smart Contract
;; This contract implements a dynamic fee system that adjusts based on network activity
;; and transaction volume, providing automated fee optimization

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-FEE (err u101))
(define-constant ERR-INVALID-MULTIPLIER (err u102))
(define-constant ERR-INVALID-BOUNDS (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-PERIOD (err u105))
(define-constant ERR-CALCULATION-OVERFLOW (err u106))
(define-constant ERR-ZERO-VOLUME (err u107))
(define-constant ERR-INVALID-PERCENTAGE (err u108))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Fee parameters (in basis points, 1 bp = 0.01%)
(define-data-var base-fee uint u100) ;; 1% base fee
(define-data-var min-fee uint u10) ;; 0.1% minimum fee
(define-data-var max-fee uint u500) ;; 5% maximum fee
(define-data-var adjustment-multiplier uint u50) ;; 0.5% adjustment rate

;; Volume tracking for fee adjustment
(define-data-var total-volume uint u0)
(define-data-var transaction-count uint u0)
(define-data-var last-adjustment-block uint u0)
(define-data-var adjustment-period uint u144) ;; Approximately 1 day in blocks

;; Fee tier structure for volume-based discounts
(define-map fee-tiers
  uint
  {
    volume-threshold: uint,
    discount-percentage: uint
  }
)

;; User-specific volume tracking
(define-map user-volume
  principal
  {
    total-volume: uint,
    last-transaction-block: uint
  }
)

;; Transaction history for analysis
(define-map transaction-history
  uint
  {
    user: principal,
    amount: uint,
    fee-charged: uint,
    block-height: uint
  }
)

;; Fee history for tracking adjustments
(define-map fee-adjustment-history
  uint
  {
    old-fee: uint,
    new-fee: uint,
    trigger-volume: uint,
    adjustment-block: uint
  }
)

(define-data-var transaction-counter uint u0)
(define-data-var adjustment-counter uint u0)

;; Initialize default fee tiers
(map-set fee-tiers u1 { volume-threshold: u1000000, discount-percentage: u500 }) ;; 5% discount
(map-set fee-tiers u2 { volume-threshold: u5000000, discount-percentage: u1000 }) ;; 10% discount
(map-set fee-tiers u3 { volume-threshold: u10000000, discount-percentage: u1500 }) ;; 15% discount

;; Read-only functions

;; Get current base fee
(define-read-only (get-base-fee)
  (ok (var-get base-fee))
)

;; Get current fee bounds
(define-read-only (get-fee-bounds)
  (ok {
    min: (var-get min-fee),
    max: (var-get max-fee)
  })
)

;; Get adjustment parameters
(define-read-only (get-adjustment-params)
  (ok {
    multiplier: (var-get adjustment-multiplier),
    period: (var-get adjustment-period),
    last-adjustment: (var-get last-adjustment-block)
  })
)

;; Get total network statistics
(define-read-only (get-network-stats)
  (ok {
    total-volume: (var-get total-volume),
    transaction-count: (var-get transaction-count)
  })
)

;; Get user volume data
(define-read-only (get-user-volume (user principal))
  (ok (default-to 
    { total-volume: u0, last-transaction-block: u0 }
    (map-get? user-volume user)
  ))
)

;; Get fee tier information
(define-read-only (get-fee-tier (tier-id uint))
  (ok (map-get? fee-tiers tier-id))
)

;; Calculate fee for a given amount
(define-read-only (calculate-fee (amount uint) (user principal))
  (let
    (
      (current-fee (var-get base-fee))
      (user-data (default-to 
        { total-volume: u0, last-transaction-block: u0 }
        (map-get? user-volume user)
      ))
      (discount (get-volume-discount (get total-volume user-data)))
      (fee-before-discount (/ (* amount current-fee) u10000))
      (discount-amount (/ (* fee-before-discount discount) u10000))
      (final-fee (- fee-before-discount discount-amount))
    )
    (ok final-fee)
  )
)

;; Get applicable volume discount percentage
(define-read-only (get-volume-discount (volume uint))
  (if (>= volume u10000000)
    u1500
    (if (>= volume u5000000)
      u1000
      (if (>= volume u1000000)
        u500
        u0
      )
    )
  )
)

;; Check if fee adjustment is needed
(define-read-only (should-adjust-fee)
  (let
    (
      (blocks-since-adjustment (- block-height (var-get last-adjustment-block)))
      (period (var-get adjustment-period))
    )
    (ok (>= blocks-since-adjustment period))
  )
)

;; Get transaction history entry
(define-read-only (get-transaction-history (tx-id uint))
  (ok (map-get? transaction-history tx-id))
)

;; Get fee adjustment history entry
(define-read-only (get-adjustment-history (adjustment-id uint))
  (ok (map-get? fee-adjustment-history adjustment-id))
)

;; Private functions

;; Update base fee with bounds checking
(define-private (update-base-fee (new-fee uint))
  (let
    (
      (min-bound (var-get min-fee))
      (max-bound (var-get max-fee))
      (bounded-fee (if (< new-fee min-bound)
        min-bound
        (if (> new-fee max-bound)
          max-bound
          new-fee
        )
      ))
    )
    (var-set base-fee bounded-fee)
    bounded-fee
  )
)

;; Calculate new fee based on volume
(define-private (calculate-adjusted-fee)
  (let
    (
      (current-fee (var-get base-fee))
      (volume (var-get total-volume))
      (tx-count (var-get transaction-count))
      (multiplier (var-get adjustment-multiplier))
    )
    (if (is-eq tx-count u0)
      current-fee
      (let
        (
          (avg-tx-size (/ volume tx-count))
          (adjustment (if (> avg-tx-size u100000)
            (/ (* current-fee multiplier) u10000)
            (- u0 (/ (* current-fee multiplier) u10000))
          ))
          (new-fee (if (> avg-tx-size u100000)
            (+ current-fee adjustment)
            (if (> current-fee adjustment)
              (- current-fee adjustment)
              current-fee
            )
          ))
        )
        new-fee
      )
    )
  )
)

;; Record transaction in history
(define-private (record-transaction (user principal) (amount uint) (fee uint))
  (let
    (
      (tx-id (+ (var-get transaction-counter) u1))
    )
    (begin
      (map-set transaction-history tx-id {
        user: user,
        amount: amount,
        fee-charged: fee,
        block-height: block-height
      })
      (var-set transaction-counter tx-id)
      tx-id
    )
  )
)

;; Record fee adjustment in history
(define-private (record-adjustment (old-fee uint) (new-fee uint))
  (let
    (
      (adjustment-id (+ (var-get adjustment-counter) u1))
    )
    (begin
      (map-set fee-adjustment-history adjustment-id {
        old-fee: old-fee,
        new-fee: new-fee,
        trigger-volume: (var-get total-volume),
        adjustment-block: block-height
      })
      (var-set adjustment-counter adjustment-id)
      adjustment-id
    )
  )
)

;; Public functions

;; Process transaction with dynamic fee
(define-public (process-transaction (amount uint))
  (let
    (
      (user tx-sender)
      (fee-result (unwrap! (calculate-fee amount user) ERR-CALCULATION-OVERFLOW))
      (user-data (default-to 
        { total-volume: u0, last-transaction-block: u0 }
        (map-get? user-volume user)
      ))
      (new-user-volume (+ (get total-volume user-data) amount))
      (tx-id (record-transaction user amount fee-result))
    )
    (asserts! (> amount u0) ERR-ZERO-VOLUME)
    (map-set user-volume user {
      total-volume: new-user-volume,
      last-transaction-block: block-height
    })
    (var-set total-volume (+ (var-get total-volume) amount))
    (var-set transaction-count (+ (var-get transaction-count) u1))
    (ok {
      amount: amount,
      fee: fee-result,
      total: (+ amount fee-result)
    })
  )
)

;; Trigger fee adjustment based on current metrics
(define-public (adjust-fee)
  (let
    (
      (blocks-since (- block-height (var-get last-adjustment-block)))
      (period (var-get adjustment-period))
      (old-fee (var-get base-fee))
      (new-fee (calculate-adjusted-fee))
    )
    (asserts! (>= blocks-since period) ERR-INVALID-PERIOD)
    (update-base-fee new-fee)
    (var-set last-adjustment-block block-height)
    (record-adjustment old-fee new-fee)
    (ok {
      old-fee: old-fee,
      new-fee: new-fee,
      adjustment-block: block-height
    })
  )
)

;; Admin function to set base fee
(define-public (set-base-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (and (>= new-fee (var-get min-fee)) (<= new-fee (var-get max-fee))) ERR-INVALID-FEE)
    (var-set base-fee new-fee)
    (ok new-fee)
  )
)

;; Admin function to set fee bounds
(define-public (set-fee-bounds (new-min uint) (new-max uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (< new-min new-max) ERR-INVALID-BOUNDS)
    (asserts! (> new-min u0) ERR-INVALID-FEE)
    (var-set min-fee new-min)
    (var-set max-fee new-max)
    (ok { min: new-min, max: new-max })
  )
)

;; Admin function to set adjustment multiplier
(define-public (set-adjustment-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (and (> new-multiplier u0) (<= new-multiplier u1000)) ERR-INVALID-MULTIPLIER)
    (var-set adjustment-multiplier new-multiplier)
    (ok new-multiplier)
  )
)

;; Admin function to set adjustment period
(define-public (set-adjustment-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> new-period u0) ERR-INVALID-PERIOD)
    (var-set adjustment-period new-period)
    (ok new-period)
  )
)

;; Admin function to update fee tier
(define-public (update-fee-tier (tier-id uint) (threshold uint) (discount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> tier-id u0) ERR-INVALID-FEE)
    (asserts! (<= tier-id u100) ERR-INVALID-FEE)
    (asserts! (> threshold u0) ERR-ZERO-VOLUME)
    (asserts! (<= discount u10000) ERR-INVALID-PERCENTAGE)
    (map-set fee-tiers tier-id {
      volume-threshold: threshold,
      discount-percentage: discount
    })
    (ok { tier: tier-id, threshold: threshold, discount: discount })
  )
)

;; Reset network statistics (admin only, use with caution)
(define-public (reset-statistics)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (var-set total-volume u0)
    (var-set transaction-count u0)
    (ok true)
  )
)
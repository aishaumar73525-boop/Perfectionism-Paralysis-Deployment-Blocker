;; Imaginary Scale Preparation Coefficient Contract
;; Measures infrastructure built for 10M users when you have zero beta testers

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-ALREADY-EXISTS (err u203))
(define-constant ERR-CALCULATION-ERROR (err u204))
(define-constant ERR-THRESHOLD-EXCEEDED (err u205))

;; Scale factor for precise calculations (1000 = 1.0)
(define-constant SCALE-FACTOR u1000)
(define-constant CRITICAL-RATIO u10000)

;; Data Variables
(define-data-var investment-counter uint u0)
(define-data-var total-systems uint u0)
(define-data-var alert-threshold uint u5000)

;; Data Maps
(define-map infrastructure-investments
  uint
  {
    system-id: (string-ascii 50),
    investment-type: (string-ascii 100),
    amount: uint,
    planned-capacity: uint,
    actual-users: uint,
    timestamp: uint,
    submitter: principal,
    notes: (string-ascii 500)
  }
)

(define-map system-registry
  (string-ascii 50)
  {
    name: (string-ascii 100),
    owner: principal,
    created-at: uint,
    total-investment: uint,
    current-users: uint,
    target-users: uint,
    is-active: bool
  }
)

(define-map system-metrics
  (string-ascii 50)
  {
    over-engineering-ratio: uint,
    wasted-capacity-percentage: uint,
    total-investments: uint,
    last-updated: uint
  }
)

(define-map user-investment-total
  principal
  uint
)

(define-map feature-registry
  { system-id: (string-ascii 50), feature-id: uint }
  {
    name: (string-ascii 100),
    cost: uint,
    target-user-count: uint,
    actual-user-count: uint,
    added-at: uint
  }
)

(define-map system-feature-count
  (string-ascii 50)
  uint
)

;; Read-only functions
(define-read-only (get-investment (investment-id uint))
  (ok (map-get? infrastructure-investments investment-id))
)

(define-read-only (get-system-info (system-id (string-ascii 50)))
  (ok (map-get? system-registry system-id))
)

(define-read-only (get-system-metrics (system-id (string-ascii 50)))
  (ok (map-get? system-metrics system-id))
)

(define-read-only (get-user-investment-total (user principal))
  (ok (default-to u0 (map-get? user-investment-total user)))
)

(define-read-only (get-total-systems)
  (ok (var-get total-systems))
)

(define-read-only (get-total-investments)
  (ok (var-get investment-counter))
)

(define-read-only (get-alert-threshold)
  (ok (var-get alert-threshold))
)

(define-read-only (calculate-over-engineering-ratio (planned-capacity uint) (actual-users uint))
  (if (is-eq actual-users u0)
    (ok CRITICAL-RATIO)
    (let
      (
        (ratio (/ (* planned-capacity SCALE-FACTOR) actual-users))
      )
      (ok ratio)
    )
  )
)

(define-read-only (calculate-waste-percentage (system-id (string-ascii 50)))
  (let
    (
      (system (map-get? system-registry system-id))
    )
    (match system
      sys-data
        (let
          (
            (target (get target-users sys-data))
            (current (get current-users sys-data))
          )
          (if (is-eq target u0)
            (ok u0)
            (if (>= current target)
              (ok u0)
              (let
                (
                  (unused (- target current))
                  (waste-pct (/ (* unused u100) target))
                )
                (ok waste-pct)
              )
            )
          )
        )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (is-critically-over-engineered (system-id (string-ascii 50)))
  (let
    (
      (metrics (map-get? system-metrics system-id))
    )
    (match metrics
      metric-data
        (ok (>= (get over-engineering-ratio metric-data) (var-get alert-threshold)))
      (ok false)
    )
  )
)

(define-read-only (get-feature (system-id (string-ascii 50)) (feature-id uint))
  (ok (map-get? feature-registry { system-id: system-id, feature-id: feature-id }))
)

(define-read-only (get-system-feature-count (system-id (string-ascii 50)))
  (ok (default-to u0 (map-get? system-feature-count system-id)))
)

;; Public functions
(define-public (register-system (system-id (string-ascii 50)) (system-name (string-ascii 100)) (target-users uint))
  (let
    (
      (existing-system (map-get? system-registry system-id))
    )
    (asserts! (is-none existing-system) ERR-ALREADY-EXISTS)
    (asserts! (> (len system-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len system-name) u0) ERR-INVALID-INPUT)
    (ok (begin
      (map-set system-registry
        system-id
        {
          name: system-name,
          owner: tx-sender,
          created-at: stacks-block-height,
          total-investment: u0,
          current-users: u0,
          target-users: target-users,
          is-active: true
        }
      )
      (map-set system-metrics
        system-id
        {
          over-engineering-ratio: u0,
          wasted-capacity-percentage: u0,
          total-investments: u0,
          last-updated: stacks-block-height
        }
      )
      (var-set total-systems (+ (var-get total-systems) u1))
      true
    ))
  )
)

(define-public (record-investment
  (system-id (string-ascii 50))
  (investment-type (string-ascii 100))
  (amount uint)
  (planned-capacity uint)
  (actual-users uint)
  (notes (string-ascii 500))
)
  (let
    (
      (investment-id (var-get investment-counter))
      (system (unwrap! (map-get? system-registry system-id) ERR-NOT-FOUND))
      (user-total (default-to u0 (map-get? user-investment-total tx-sender)))
      (new-total-investment (+ (get total-investment system) amount))
    )
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    (asserts! (> planned-capacity u0) ERR-INVALID-INPUT)
    (asserts! (> (len investment-type) u0) ERR-INVALID-INPUT)
    
    (map-set infrastructure-investments
      investment-id
      {
        system-id: system-id,
        investment-type: investment-type,
        amount: amount,
        planned-capacity: planned-capacity,
        actual-users: actual-users,
        timestamp: stacks-block-height,
        submitter: tx-sender,
        notes: notes
      }
    )
    
    (map-set system-registry
      system-id
      (merge system {
        total-investment: new-total-investment,
        current-users: actual-users
      })
    )
    
    (map-set user-investment-total tx-sender (+ user-total amount))
    
    (var-set investment-counter (+ investment-id u1))
    
    (try! (update-system-metrics system-id planned-capacity actual-users))
    
    (ok investment-id)
  )
)

(define-public (update-system-metrics (system-id (string-ascii 50)) (planned-capacity uint) (actual-users uint))
  (let
    (
      (system (unwrap! (map-get? system-registry system-id) ERR-NOT-FOUND))
      (current-metrics (default-to 
        { over-engineering-ratio: u0, wasted-capacity-percentage: u0, total-investments: u0, last-updated: u0 }
        (map-get? system-metrics system-id)
      ))
      (ratio (if (is-eq actual-users u0)
        CRITICAL-RATIO
        (/ (* planned-capacity SCALE-FACTOR) actual-users)
      ))
      (waste-pct (if (is-eq planned-capacity u0)
        u0
        (if (<= actual-users planned-capacity)
          (/ (* (- planned-capacity actual-users) u100) planned-capacity)
          u0
        )
      ))
    )
    (ok (map-set system-metrics
      system-id
      {
        over-engineering-ratio: ratio,
        wasted-capacity-percentage: waste-pct,
        total-investments: (+ (get total-investments current-metrics) u1),
        last-updated: stacks-block-height
      }
    ))
  )
)

(define-public (add-feature
  (system-id (string-ascii 50))
  (feature-name (string-ascii 100))
  (cost uint)
  (target-user-count uint)
  (actual-user-count uint)
)
  (let
    (
      (system (unwrap! (map-get? system-registry system-id) ERR-NOT-FOUND))
      (feature-count (default-to u0 (map-get? system-feature-count system-id)))
    )
    (asserts! (> (len feature-name) u0) ERR-INVALID-INPUT)
    (asserts! (> cost u0) ERR-INVALID-INPUT)
    
    (map-set feature-registry
      { system-id: system-id, feature-id: feature-count }
      {
        name: feature-name,
        cost: cost,
        target-user-count: target-user-count,
        actual-user-count: actual-user-count,
        added-at: stacks-block-height
      }
    )
    
    (map-set system-feature-count system-id (+ feature-count u1))
    
    (ok feature-count)
  )
)

(define-public (update-alert-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> new-threshold u0) ERR-INVALID-INPUT)
    (ok (var-set alert-threshold new-threshold))
  )
)

(define-public (deactivate-system (system-id (string-ascii 50)))
  (let
    (
      (system (unwrap! (map-get? system-registry system-id) ERR-NOT-FOUND))
    )
    (asserts! (or (is-eq tx-sender (get owner system)) (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    (ok (map-set system-registry
      system-id
      (merge system { is-active: false })
    ))
  )
)

;; Initialize contract
(begin
  (var-set investment-counter u0)
  (var-set total-systems u0)
  (var-set alert-threshold u5000)
)



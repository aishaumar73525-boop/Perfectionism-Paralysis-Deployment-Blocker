;; Pre-Launch Pixel Pushing Iterations Contract
;; Tracks trivial CSS and design tweaks that delay deployment

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-THRESHOLD-EXCEEDED (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))

;; Data Variables
(define-data-var iteration-counter uint u0)
(define-data-var excessive-tweak-threshold uint u10)
(define-data-var total-projects uint u0)

;; Data Maps
(define-map iterations
  uint
  {
    project-id: (string-ascii 50),
    element: (string-ascii 100),
    description: (string-ascii 500),
    timestamp: uint,
    submitter: principal,
    severity: uint
  }
)

(define-map project-iteration-count
  (string-ascii 50)
  uint
)

(define-map element-tweak-count
  { project-id: (string-ascii 50), element: (string-ascii 100) }
  uint
)

(define-map project-registry
  (string-ascii 50)
  {
    name: (string-ascii 100),
    owner: principal,
    created-at: uint,
    total-iterations: uint,
    is-active: bool
  }
)

(define-map user-iteration-count
  principal
  uint
)

;; Read-only functions
(define-read-only (get-iteration (iteration-id uint))
  (ok (map-get? iterations iteration-id))
)

(define-read-only (get-project-iteration-count (project-id (string-ascii 50)))
  (ok (default-to u0 (map-get? project-iteration-count project-id)))
)

(define-read-only (get-element-tweak-count (project-id (string-ascii 50)) (element (string-ascii 100)))
  (ok (default-to u0 (map-get? element-tweak-count { project-id: project-id, element: element })))
)

(define-read-only (get-project-info (project-id (string-ascii 50)))
  (ok (map-get? project-registry project-id))
)

(define-read-only (get-user-iteration-count (user principal))
  (ok (default-to u0 (map-get? user-iteration-count user)))
)

(define-read-only (get-total-iterations)
  (ok (var-get iteration-counter))
)

(define-read-only (get-total-projects)
  (ok (var-get total-projects))
)

(define-read-only (get-excessive-threshold)
  (ok (var-get excessive-tweak-threshold))
)

(define-read-only (is-excessive-tweaking (project-id (string-ascii 50)) (element (string-ascii 100)))
  (let
    (
      (tweak-count (default-to u0 (map-get? element-tweak-count { project-id: project-id, element: element })))
      (threshold (var-get excessive-tweak-threshold))
    )
    (ok (>= tweak-count threshold))
  )
)

;; Public functions
(define-public (register-project (project-id (string-ascii 50)) (project-name (string-ascii 100)))
  (let
    (
      (existing-project (map-get? project-registry project-id))
    )
    (asserts! (is-none existing-project) ERR-ALREADY-EXISTS)
    (ok (begin
      (map-set project-registry
        project-id
        {
          name: project-name,
          owner: tx-sender,
          created-at: stacks-block-height,
          total-iterations: u0,
          is-active: true
        }
      )
      (var-set total-projects (+ (var-get total-projects) u1))
      true
    ))
  )
)

(define-public (record-iteration 
  (project-id (string-ascii 50))
  (element (string-ascii 100))
  (description (string-ascii 500))
  (severity uint)
)
  (let
    (
      (iteration-id (var-get iteration-counter))
      (project-count (default-to u0 (map-get? project-iteration-count project-id)))
      (element-count (default-to u0 (map-get? element-tweak-count { project-id: project-id, element: element })))
      (user-count (default-to u0 (map-get? user-iteration-count tx-sender)))
      (project (map-get? project-registry project-id))
    )
    (asserts! (is-some project) ERR-NOT-FOUND)
    (asserts! (> (len element) u0) ERR-INVALID-INPUT)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= severity u1) (<= severity u5)) ERR-INVALID-INPUT)
    
    (map-set iterations
      iteration-id
      {
        project-id: project-id,
        element: element,
        description: description,
        timestamp: stacks-block-height,
        submitter: tx-sender,
        severity: severity
      }
    )
    
    (map-set project-iteration-count project-id (+ project-count u1))
    (map-set element-tweak-count { project-id: project-id, element: element } (+ element-count u1))
    (map-set user-iteration-count tx-sender (+ user-count u1))
    
    (var-set iteration-counter (+ iteration-id u1))
    
    (ok iteration-id)
  )
)

(define-public (update-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> new-threshold u0) ERR-INVALID-INPUT)
    (ok (var-set excessive-tweak-threshold new-threshold))
  )
)

(define-public (deactivate-project (project-id (string-ascii 50)))
  (let
    (
      (project (unwrap! (map-get? project-registry project-id) ERR-NOT-FOUND))
    )
    (asserts! (or (is-eq tx-sender (get owner project)) (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    (ok (map-set project-registry
      project-id
      (merge project { is-active: false })
    ))
  )
)

(define-public (reactivate-project (project-id (string-ascii 50)))
  (let
    (
      (project (unwrap! (map-get? project-registry project-id) ERR-NOT-FOUND))
    )
    (asserts! (or (is-eq tx-sender (get owner project)) (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    (ok (map-set project-registry
      project-id
      (merge project { is-active: true })
    ))
  )
)

;; Initialize contract
(begin
  (var-set iteration-counter u0)
  (var-set excessive-tweak-threshold u10)
  (var-set total-projects u0)
)



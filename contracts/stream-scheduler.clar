;; title: stream-scheduler
;; version: 1.0.0
;; summary: Configures per-second salary streams with start/end dates and rates
;; description: Manages the creation, updating, and lifecycle of employee salary streams

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-stream-ended (err u104))
(define-constant err-stream-not-started (err u105))
(define-constant err-already-exists (err u106))
(define-constant seconds-per-hour u3600)

;; data vars
(define-data-var stream-nonce uint u0)

;; data maps
(define-map streams
  { stream-id: uint }
  {
    employer: principal,
    employee: principal,
    rate-per-second: uint,
    start-time: uint,
    end-time: uint,
    total-deposited: uint,
    total-withdrawn: uint,
    is-active: bool,
    created-at: uint
  }
)

(define-map employee-stream-ids
  { employee: principal }
  { stream-ids: (list 100 uint) }
)

(define-map employer-stream-ids
  { employer: principal }
  { stream-ids: (list 100 uint) }
)

;; public functions

(define-public (create-stream 
  (employee principal)
  (rate-per-second uint)
  (start-time uint)
  (end-time uint)
  (initial-deposit uint))
  (let
    (
      (stream-id (+ (var-get stream-nonce) u1))
      (current-block stacks-block-height)
    )
    ;; Validate parameters
    (asserts! (> rate-per-second u0) err-invalid-params)
    (asserts! (< start-time end-time) err-invalid-params)
    (asserts! (> initial-deposit u0) err-invalid-params)
    
    ;; Create stream
    (map-set streams
      { stream-id: stream-id }
      {
        employer: tx-sender,
        employee: employee,
        rate-per-second: rate-per-second,
        start-time: start-time,
        end-time: end-time,
        total-deposited: initial-deposit,
        total-withdrawn: u0,
        is-active: true,
        created-at: current-block
      }
    )
    
    ;; Update stream-id lists
    (add-stream-to-employee employee stream-id)
    (add-stream-to-employer tx-sender stream-id)
    
    ;; Increment nonce
    (var-set stream-nonce stream-id)
    
    (ok stream-id)
  )
)

(define-public (deposit-to-stream (stream-id uint) (amount uint))
  (let
    (
      (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
    )
    ;; Only employer can deposit
    (asserts! (is-eq tx-sender (get employer stream)) err-unauthorized)
    (asserts! (> amount u0) err-invalid-params)
    
    ;; Update deposited amount
    (map-set streams
      { stream-id: stream-id }
      (merge stream { total-deposited: (+ (get total-deposited stream) amount) })
    )
    
    (ok true)
  )
)

(define-public (pause-stream (stream-id uint))
  (let
    (
      (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
    )
    ;; Only employer can pause
    (asserts! (is-eq tx-sender (get employer stream)) err-unauthorized)
    (asserts! (get is-active stream) err-invalid-params)
    
    ;; Pause stream
    (map-set streams
      { stream-id: stream-id }
      (merge stream { is-active: false })
    )
    
    (ok true)
  )
)

(define-public (resume-stream (stream-id uint))
  (let
    (
      (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
    )
    ;; Only employer can resume
    (asserts! (is-eq tx-sender (get employer stream)) err-unauthorized)
    (asserts! (not (get is-active stream)) err-invalid-params)
    
    ;; Resume stream
    (map-set streams
      { stream-id: stream-id }
      (merge stream { is-active: true })
    )
    
    (ok true)
  )
)

(define-public (update-withdrawal (stream-id uint) (amount uint))
  (let
    (
      (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
    )
    ;; Only employee can update withdrawal (called from withdrawal-vault)
    (asserts! (is-eq tx-sender (get employee stream)) err-unauthorized)
    
    ;; Update withdrawn amount
    (map-set streams
      { stream-id: stream-id }
      (merge stream { total-withdrawn: (+ (get total-withdrawn stream) amount) })
    )
    
    (ok true)
  )
)

;; read only functions

(define-read-only (get-stream (stream-id uint))
  (map-get? streams { stream-id: stream-id })
)

(define-read-only (calculate-accrued-balance (stream-id uint) (current-time uint))
  (let
    (
      (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
      (start (get start-time stream))
      (end (get end-time stream))
      (rate (get rate-per-second stream))
      (withdrawn (get total-withdrawn stream))
    )
    (if (get is-active stream)
      (let
        (
          (effective-time (if (< current-time start)
                            u0
                            (if (> current-time end)
                              (- end start)
                              (- current-time start))))
          (total-earned (* effective-time rate))
          (available (if (> total-earned withdrawn) (- total-earned withdrawn) u0))
        )
        (ok available)
      )
      (ok u0)
    )
  )
)

(define-read-only (get-employee-streams (employee principal))
  (default-to 
    { stream-ids: (list) }
    (map-get? employee-stream-ids { employee: employee })
  )
)

(define-read-only (get-employer-streams (employer principal))
  (default-to 
    { stream-ids: (list) }
    (map-get? employer-stream-ids { employer: employer })
  )
)

(define-read-only (get-stream-status (stream-id uint) (current-time uint))
  (let
    (
      (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-not-found))
    )
    (ok {
      is-active: (get is-active stream),
      has-started: (>= current-time (get start-time stream)),
      has-ended: (>= current-time (get end-time stream)),
      employer: (get employer stream),
      employee: (get employee stream),
      rate: (get rate-per-second stream)
    })
  )
)

;; private functions

(define-private (add-stream-to-employee (employee principal) (stream-id uint))
  (let
    (
      (current-list (default-to { stream-ids: (list) } 
                     (map-get? employee-stream-ids { employee: employee })))
      (stream-ids (get stream-ids current-list))
    )
    (map-set employee-stream-ids
      { employee: employee }
      { stream-ids: (unwrap-panic (as-max-len? (append stream-ids stream-id) u100)) }
    )
  )
)

(define-private (add-stream-to-employer (employer principal) (stream-id uint))
  (let
    (
      (current-list (default-to { stream-ids: (list) } 
                     (map-get? employer-stream-ids { employer: employer })))
      (stream-ids (get stream-ids current-list))
    )
    (map-set employer-stream-ids
      { employer: employer }
      { stream-ids: (unwrap-panic (as-max-len? (append stream-ids stream-id) u100)) }
    )
  )
)


;; Travel Delay Compensation Smart Contract
;; Handles flight delay compensation claims with automated processing

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-FLIGHT (err u101))
(define-constant ERR-CLAIM-EXISTS (err u102))
(define-constant ERR-CLAIM-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-INVALID-DELAY (err u105))
(define-constant ERR-CLAIM-EXPIRED (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-ALREADY-PROCESSED (err u108))
(define-constant ERR-INVALID-STATUS (err u109))
(define-constant ERR-INVALID-INPUT (err u110))
(define-constant ERR-INVALID-FLIGHT-ID (err u111))
(define-constant ERR-INVALID-AIRLINE (err u112))
(define-constant ERR-INVALID-ROUTE (err u113))
(define-constant ERR-INVALID-EVIDENCE (err u114))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-DELAY-HOURS u2)
(define-constant MAX-DELAY-HOURS u24)
(define-constant CLAIM-EXPIRY-BLOCKS u144000) ;; ~100 days
(define-constant BASE-COMPENSATION u100) ;; Base compensation in STX

;; Data structures
(define-map flights
  { flight-id: (string-ascii 20) }
  {
    airline: (string-ascii 50),
    departure-time: uint,
    arrival-time: uint,
    route: (string-ascii 100),
    is-active: bool
  }
)

(define-map claims
  { claim-id: uint }
  {
    passenger: principal,
    flight-id: (string-ascii 20),
    delay-hours: uint,
    compensation-amount: uint,
    claim-time: uint,
    status: (string-ascii 20), ;; pending, approved, rejected, paid
    evidence-hash: (string-ascii 64)
  }
)

(define-map passenger-claims
  { passenger: principal, flight-id: (string-ascii 20) }
  { claim-id: uint }
)

(define-map airline-operators
  { airline: (string-ascii 50) }
  { operator: principal, is-active: bool }
)

;; Data variables
(define-data-var next-claim-id uint u1)
(define-data-var contract-balance uint u0)
(define-data-var total-claims-paid uint u0)
(define-data-var paused bool false)

;; Input validation functions

(define-private (is-valid-flight-id (flight-id (string-ascii 20)))
  (let ((flight-len (len flight-id)))
    (and (> flight-len u0) (<= flight-len u20))
  )
)

(define-private (is-valid-airline (airline (string-ascii 50)))
  (let ((airline-len (len airline)))
    (and (> airline-len u0) (<= airline-len u50))
  )
)

(define-private (is-valid-route (route (string-ascii 100)))
  (let ((route-len (len route)))
    (and (> route-len u0) (<= route-len u100))
  )
)

(define-private (is-valid-evidence-hash (evidence-hash (string-ascii 64)))
  (let ((hash-len (len evidence-hash)))
    (and (> hash-len u0) (<= hash-len u64))
  )
)

(define-private (is-valid-principal (addr principal))
  (not (is-eq addr 'SP000000000000000000002Q6VF78))
)

;; Read-only functions

(define-read-only (get-flight-info (flight-id (string-ascii 20)))
  (map-get? flights { flight-id: flight-id })
)

(define-read-only (get-claim-info (claim-id uint))
  (map-get? claims { claim-id: claim-id })
)

(define-read-only (get-passenger-claim (passenger principal) (flight-id (string-ascii 20)))
  (map-get? passenger-claims { passenger: passenger, flight-id: flight-id })
)

(define-read-only (calculate-compensation (delay-hours uint))
  (begin
    (asserts! (>= delay-hours MIN-DELAY-HOURS) ERR-INVALID-DELAY)
    (ok (* BASE-COMPENSATION delay-hours))
  )
)

(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

(define-read-only (get-total-claims-paid)
  (var-get total-claims-paid)
)

(define-read-only (is-claim-expired (claim-time uint))
  (> (- stacks-block-height claim-time) CLAIM-EXPIRY-BLOCKS)
)

(define-read-only (is-airline-operator (airline (string-ascii 50)) (operator principal))
  (match (map-get? airline-operators { airline: airline })
    operator-info (and (get is-active operator-info) (is-eq (get operator operator-info) operator))
    false
  )
)

;; Private functions

(define-private (is-valid-delay (delay-hours uint))
  (and (>= delay-hours MIN-DELAY-HOURS) (<= delay-hours MAX-DELAY-HOURS))
)

(define-private (is-valid-status (status (string-ascii 20)))
  (or (is-eq status "pending")
      (is-eq status "approved")
      (is-eq status "rejected")
      (is-eq status "paid"))
)

;; Admin functions

(define-public (register-flight 
  (flight-id (string-ascii 20))
  (airline (string-ascii 50))
  (departure-time uint)
  (arrival-time uint)
  (route (string-ascii 100)))
  (begin
    ;; Input validation
    (asserts! (is-valid-flight-id flight-id) ERR-INVALID-FLIGHT-ID)
    (asserts! (is-valid-airline airline) ERR-INVALID-AIRLINE)
    (asserts! (is-valid-route route) ERR-INVALID-ROUTE)
    
    ;; Authorization check
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) 
                  (is-airline-operator airline tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (> arrival-time departure-time) ERR-INVALID-FLIGHT)
    (asserts! (not (var-get paused)) ERR-NOT-AUTHORIZED)
    
    (ok (map-set flights 
      { flight-id: flight-id }
      {
        airline: airline,
        departure-time: departure-time,
        arrival-time: arrival-time,
        route: route,
        is-active: true
      }))
  )
)

(define-public (register-airline-operator (airline (string-ascii 50)) (operator principal))
  (begin
    ;; Input validation
    (asserts! (is-valid-airline airline) ERR-INVALID-AIRLINE)
    (asserts! (is-valid-principal operator) ERR-INVALID-INPUT)
    
    ;; Authorization check
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    (ok (map-set airline-operators 
      { airline: airline }
      { operator: operator, is-active: true }))
  )
)

(define-public (deactivate-airline-operator (airline (string-ascii 50)))
  (begin
    ;; Input validation
    (asserts! (is-valid-airline airline) ERR-INVALID-AIRLINE)
    
    ;; Authorization check
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    (match (map-get? airline-operators { airline: airline })
      operator-info (ok (map-set airline-operators 
                          { airline: airline }
                          (merge operator-info { is-active: false })))
      ERR-NOT-AUTHORIZED)
  )
)

(define-public (fund-contract (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok amount)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set paused (not (var-get paused)))
    (ok (var-get paused))
  )
)

;; Core claim functions

(define-public (submit-claim 
  (flight-id (string-ascii 20))
  (delay-hours uint)
  (evidence-hash (string-ascii 64)))
  (let (
    (claim-id (var-get next-claim-id))
    (compensation (try! (calculate-compensation delay-hours)))
  )
    ;; Input validation
    (asserts! (is-valid-flight-id flight-id) ERR-INVALID-FLIGHT-ID)
    (asserts! (is-valid-evidence-hash evidence-hash) ERR-INVALID-EVIDENCE)
    
    ;; Contract state checks
    (asserts! (not (var-get paused)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (get-flight-info flight-id)) ERR-INVALID-FLIGHT)
    (asserts! (is-valid-delay delay-hours) ERR-INVALID-DELAY)
    (asserts! (is-none (get-passenger-claim tx-sender flight-id)) ERR-CLAIM-EXISTS)
    
    ;; Create claim record
    (map-set claims
      { claim-id: claim-id }
      {
        passenger: tx-sender,
        flight-id: flight-id,
        delay-hours: delay-hours,
        compensation-amount: compensation,
        claim-time: burn-block-height,
        status: "pending",
        evidence-hash: evidence-hash
      })
    
    ;; Link passenger to claim
    (map-set passenger-claims
      { passenger: tx-sender, flight-id: flight-id }
      { claim-id: claim-id })
    
    ;; Increment claim counter
    (var-set next-claim-id (+ claim-id u1))
    
    (ok claim-id)
  )
)

(define-public (approve-claim (claim-id uint))
  (let (
    (claim-info (unwrap! (get-claim-info claim-id) ERR-CLAIM-NOT-FOUND))
    (flight-info (unwrap! (get-flight-info (get flight-id claim-info)) ERR-INVALID-FLIGHT))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                  (is-airline-operator (get airline flight-info) tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status claim-info) "pending") ERR-ALREADY-PROCESSED)
    (asserts! (not (is-claim-expired (get claim-time claim-info))) ERR-CLAIM-EXPIRED)
    
    (ok (map-set claims 
      { claim-id: claim-id }
      (merge claim-info { status: "approved" })))
  )
)

(define-public (reject-claim (claim-id uint))
  (let (
    (claim-info (unwrap! (get-claim-info claim-id) ERR-CLAIM-NOT-FOUND))
    (flight-info (unwrap! (get-flight-info (get flight-id claim-info)) ERR-INVALID-FLIGHT))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                  (is-airline-operator (get airline flight-info) tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status claim-info) "pending") ERR-ALREADY-PROCESSED)
    (asserts! (not (is-claim-expired (get claim-time claim-info))) ERR-CLAIM-EXPIRED)
    
    (ok (map-set claims 
      { claim-id: claim-id }
      (merge claim-info { status: "rejected" })))
  )
)

(define-public (process-payment (claim-id uint))
  (let (
    (claim-info (unwrap! (get-claim-info claim-id) ERR-CLAIM-NOT-FOUND))
    (compensation-amount (get compensation-amount claim-info))
    (passenger (get passenger claim-info))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status claim-info) "approved") ERR-INVALID-STATUS)
    (asserts! (>= (var-get contract-balance) compensation-amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer compensation to passenger
    (try! (as-contract (stx-transfer? compensation-amount tx-sender passenger)))
    
    ;; Update contract balance and total paid
    (var-set contract-balance (- (var-get contract-balance) compensation-amount))
    (var-set total-claims-paid (+ (var-get total-claims-paid) compensation-amount))
    
    ;; Update claim status
    (map-set claims 
      { claim-id: claim-id }
      (merge claim-info { status: "paid" }))
    
    (ok compensation-amount)
  )
)

;; Batch processing function
(define-public (process-multiple-payments (claim-ids (list 20 uint)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map process-payment claim-ids))
  )
)

;; Emergency functions
(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= amount (var-get contract-balance)) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
    (var-set contract-balance (- (var-get contract-balance) amount))
    
    (ok amount)
  )
)

;; Utility functions for frontend integration
(define-read-only (get-claims-by-status (status (string-ascii 20)) (limit uint))
  (let (
    (current-claim-id (var-get next-claim-id))
    (max-claims (if (> limit u50) u50 limit))
  )
    ;; This is a simplified version - in practice, you'd want to implement
    ;; proper pagination and filtering
    (ok max-claims)
  )
)

(define-read-only (get-passenger-claims-count (passenger principal))
  ;; In a real implementation, you'd maintain a counter for each passenger
  (ok u0)
)

;; Contract initialization check
(define-read-only (get-contract-info)
  (ok {
    owner: CONTRACT-OWNER,
    balance: (var-get contract-balance),
    total-claims: (- (var-get next-claim-id) u1),
    total-paid: (var-get total-claims-paid),
    is-paused: (var-get paused)
  })
)
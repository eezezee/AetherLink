;; AetherLink Smart Contract
;; Ethereal networks where signal weavers synchronize harmonic patterns and harvest resonant STX crystals

;; ===========================================
;; AETHER CONSTANTS
;; ===========================================

(define-constant nexus-sovereign tx-sender)
(define-constant err-sovereign-only (err u100))
(define-constant err-signal-not-found (err u101))
(define-constant err-already-woven (err u102))
(define-constant err-signal-expired (err u103))
(define-constant err-insufficient-resonance (err u104))
(define-constant err-signal-not-terminated (err u105))
(define-constant err-invalid-signal (err u106))
(define-constant err-no-crystals-to-harvest (err u107))
;; Constants for additional aether errors
(define-constant err-invalid-harmonic (err u400))
(define-constant err-invalid-pattern (err u401))
(define-constant err-invalid-sync-time (err u402))
(define-constant err-empty-pattern (err u403))
(define-constant err-already-terminated (err u404))
(define-constant err-pattern-already-calibrated (err u405))
(define-constant err-invalid-resonance-cost (err u406))
(define-constant err-insufficient-nexus-core (err u407))

;; ===========================================
;; AETHERLINK VARIABLES
;; ===========================================

(define-data-var next-signal-id uint u1)
(define-data-var resonance-cost uint u1000000) ;; 1 STX resonance cost in microSTX
(define-data-var nexus-core uint u0)

;; ===========================================
;; AETHERLINK MAPS
;; ===========================================

(define-map ethereal-signals 
  { signal-id: uint }
  {
    harmonic-code: (string-ascii 200),
    prime-pattern: (string-ascii 100),
    signal-orchestrator: principal,
    transmission-block: uint,
    termination-block: uint,
    crystal-field: uint,
    active-weavers: uint,
    synchronized-nodes: uint,
    is-terminated: bool,
    is-harmonized: bool
  }
)

(define-map weaver-patterns
  { signal-id: uint, weaver: principal }
  { 
    pattern-stream: (string-ascii 100),
    woven-at: uint,
    is-synchronized: (optional bool),
    crystals-harvested: bool
  }
)

(define-map aether-adepts
  { signal-id: uint }
  { 
    nodes: (list 100 principal),
    crystals-per-node: uint
  }
)

(define-map signal-weavers
  { weaver: principal }
  {
    signals-attempted: uint,
    signals-synchronized: uint,
    total-crystals: uint,
    harmony-flow: uint,
    transcendent-flow: uint
  }
)

;; ===========================================
;; AETHERLINK READ-ONLY FUNCTIONS
;; ===========================================

(define-read-only (get-ethereal-signal (signal-id uint))
  (map-get? ethereal-signals { signal-id: signal-id })
)

(define-read-only (get-signal-blueprint (signal-id uint))
  (match (get-ethereal-signal signal-id)
    signal-data (some {
      harmonic-code: (get harmonic-code signal-data),
      signal-orchestrator: (get signal-orchestrator signal-data),
      termination-block: (get termination-block signal-data),
      crystal-field: (get crystal-field signal-data),
      active-weavers: (get active-weavers signal-data),
      is-terminated: (get is-terminated signal-data)
    })
    none
  )
)

(define-read-only (get-weaver-pattern (signal-id uint) (weaver principal))
  (map-get? weaver-patterns { signal-id: signal-id, weaver: weaver })
)

(define-read-only (get-aether-adepts (signal-id uint))
  (map-get? aether-adepts { signal-id: signal-id })
)

(define-read-only (get-signal-weaver (weaver principal))
  (default-to 
    { signals-attempted: u0, signals-synchronized: u0, total-crystals: u0, harmony-flow: u0, transcendent-flow: u0 }
    (map-get? signal-weavers { weaver: weaver })
  )
)

(define-read-only (get-current-signal-id)
  (- (var-get next-signal-id) u1)
)

(define-read-only (get-next-signal-id)
  (var-get next-signal-id)
)

(define-read-only (get-resonance-cost)
  (var-get resonance-cost)
)

(define-read-only (get-nexus-core)
  (stx-get-balance (as-contract tx-sender))
)

(define-read-only (is-signal-active (signal-id uint))
  (match (get-ethereal-signal signal-id)
    signal-data (and 
      (>= block-height (get transmission-block signal-data))
      (< block-height (get termination-block signal-data))
      (not (get is-terminated signal-data))
    )
    false
  )
)

(define-read-only (can-harvest-crystals (signal-id uint) (weaver principal))
  (match (get-weaver-pattern signal-id weaver)
    pattern-data (and
      (is-some (get is-synchronized pattern-data))
      (is-eq (unwrap-panic (get is-synchronized pattern-data)) true)
      (not (get crystals-harvested pattern-data))
    )
    false
  )
)

;; ===========================================
;; AETHERLINK PRIVATE FUNCTIONS
;; ===========================================

(define-private (update-signal-weaver (weaver principal) (synchronized bool) (crystals uint))
  (let ((current-record (get-signal-weaver weaver)))
    (let ((new-flow (if synchronized (+ (get harmony-flow current-record) u1) u0)))
      (map-set signal-weavers
        { weaver: weaver }
        {
          signals-attempted: (+ (get signals-attempted current-record) u1),
          signals-synchronized: (if synchronized (+ (get signals-synchronized current-record) u1) (get signals-synchronized current-record)),
          total-crystals: (+ (get total-crystals current-record) crystals),
          harmony-flow: new-flow,
          transcendent-flow: (if (> new-flow (get transcendent-flow current-record)) 
                         new-flow 
                         (get transcendent-flow current-record))
        }
      )
    )
  )
)

(define-private (calculate-aether-adepts (signal-id uint))
  (match (get-ethereal-signal signal-id)
    signal-data (begin
      (map-set ethereal-signals
        { signal-id: signal-id }
        (merge signal-data { is-harmonized: true })
      )
      true
    )
    false
  )
)

(define-private (pattern-matches (pat1 (string-ascii 100)) (pat2 (string-ascii 100)))
  (is-eq pat1 pat2)
)

;; ===========================================
;; AETHERLINK PUBLIC FUNCTIONS
;; ===========================================

(define-public (broadcast-ethereal-signal (harmonic-code (string-ascii 200)) (prime-pattern (string-ascii 100)) (sync-duration-blocks uint))
  (let ((signal-id (var-get next-signal-id)))
    (asserts! (> sync-duration-blocks u0) err-invalid-sync-time)
    (asserts! (> (len harmonic-code) u0) err-invalid-harmonic)
    (asserts! (> (len prime-pattern) u0) err-invalid-pattern)
    
    ;; Signal orchestrator pays initial resonance
    (try! (stx-transfer? (var-get resonance-cost) tx-sender (as-contract tx-sender)))
    
    ;; Broadcast the ethereal signal
    (map-set ethereal-signals
      { signal-id: signal-id }
      {
        harmonic-code: harmonic-code,
        prime-pattern: prime-pattern,
        signal-orchestrator: tx-sender,
        transmission-block: block-height,
        termination-block: (+ block-height sync-duration-blocks),
        crystal-field: (var-get resonance-cost),
        active-weavers: u0,
        synchronized-nodes: u0,
        is-terminated: false,
        is-harmonized: false
      }
    )
    
    ;; Increment signal counter
    (var-set next-signal-id (+ signal-id u1))
    
    (ok signal-id)
  )
)

(define-public (weave-signal-pattern (signal-id uint) (pattern-stream (string-ascii 100)))
  (let ((signal-data (unwrap! (get-ethereal-signal signal-id) err-signal-not-found)))
    ;; Validate signal is active
    (asserts! (is-signal-active signal-id) err-signal-expired)
    (asserts! (is-none (get-weaver-pattern signal-id tx-sender)) err-already-woven)
    (asserts! (> (len pattern-stream) u0) err-empty-pattern)
    
    ;; Weaver pays resonance cost
    (try! (stx-transfer? (var-get resonance-cost) tx-sender (as-contract tx-sender)))
    
    ;; Update signal crystal field and weaver count
    (map-set ethereal-signals
      { signal-id: signal-id }
      (merge signal-data { 
        crystal-field: (+ (get crystal-field signal-data) (var-get resonance-cost)),
        active-weavers: (+ (get active-weavers signal-data) u1)
      })
    )
    
    ;; Record weaver's pattern
    (map-set weaver-patterns
      { signal-id: signal-id, weaver: tx-sender }
      { 
        pattern-stream: pattern-stream, 
        woven-at: block-height,
        is-synchronized: none,
        crystals-harvested: false
      }
    )
    
    (ok true)
  )
)

(define-public (terminate-ethereal-signal (signal-id uint))
  (let ((signal-data (unwrap! (get-ethereal-signal signal-id) err-signal-not-found)))
    (asserts! (>= block-height (get termination-block signal-data)) err-signal-not-terminated)
    (asserts! (not (get is-terminated signal-data)) err-signal-expired)
    
    ;; Mark ethereal signal as terminated
    (map-set ethereal-signals
      { signal-id: signal-id }
      (merge signal-data { is-terminated: true })
    )
    
    ;; Calculate aether adepts
    (calculate-aether-adepts signal-id)
    
    (ok true)
  )
)

(define-public (harmonize-ethereal-signal (signal-id uint))
  (let ((signal-data (unwrap! (get-ethereal-signal signal-id) err-signal-not-found)))
    (asserts! (get is-terminated signal-data) err-signal-not-terminated)
    (asserts! (not (get is-harmonized signal-data)) err-already-terminated)
    
    (map-set ethereal-signals
      { signal-id: signal-id }
      (merge signal-data { is-harmonized: true })
    )
    
    (ok true)
  )
)

(define-public (calibrate-pattern-sync (signal-id uint) (weaver principal))
  (let (
    (signal-data (unwrap! (get-ethereal-signal signal-id) err-signal-not-found))
    (pattern-data (unwrap! (get-weaver-pattern signal-id weaver) err-signal-not-found))
  )
    (asserts! (get is-terminated signal-data) err-signal-not-terminated)
    (asserts! (is-none (get is-synchronized pattern-data)) err-pattern-already-calibrated)
    
    ;; Calibrate if pattern is synchronized
    (let ((is-synchronized (pattern-matches (get pattern-stream pattern-data) (get prime-pattern signal-data))))
      ;; Update pattern record with sync status
      (map-set weaver-patterns
        { signal-id: signal-id, weaver: weaver }
        (merge pattern-data { is-synchronized: (some is-synchronized) })
      )
      
      ;; Update signal weaver record
      (update-signal-weaver weaver is-synchronized u0)
      
      (ok is-synchronized)
    )
  )
)

(define-public (harvest-resonant-crystals (signal-id uint))
  (let (
    (signal-data (unwrap! (get-ethereal-signal signal-id) err-signal-not-found))
    (pattern-data (unwrap! (get-weaver-pattern signal-id tx-sender) err-signal-not-found))
  )
    (asserts! (get is-harmonized signal-data) err-signal-not-terminated)
    (asserts! (can-harvest-crystals signal-id tx-sender) err-no-crystals-to-harvest)
    
    ;; Calculate crystal amount
    (let (
      (total-crystals (get crystal-field signal-data))
      (weavers (get active-weavers signal-data))
      (crystal-amount (if (> weavers u0) (/ total-crystals u2) u0))
    )
      
      ;; Transfer crystals to synchronized node
      (try! (as-contract (stx-transfer? crystal-amount tx-sender tx-sender)))
      
      ;; Mark crystals as harvested
      (map-set weaver-patterns
        { signal-id: signal-id, weaver: tx-sender }
        (merge pattern-data { crystals-harvested: true })
      )
      
      ;; Update signal weaver record with crystals
      (let ((current-record (get-signal-weaver tx-sender)))
        (map-set signal-weavers
          { weaver: tx-sender }
          (merge current-record { 
            total-crystals: (+ (get total-crystals current-record) crystal-amount) 
          })
        )
      )
      
      (ok crystal-amount)
    )
  )
)

;; ===========================================
;; AETHERLINK SOVEREIGN FUNCTIONS
;; ===========================================

(define-public (set-aether-resonance-cost (new-cost uint))
  (begin
    (asserts! (is-eq tx-sender nexus-sovereign) err-sovereign-only)
    (asserts! (> new-cost u0) err-invalid-resonance-cost)
    (var-set resonance-cost new-cost)
    (ok true)
  )
)

(define-public (emergency-terminate-signal (signal-id uint))
  (begin
    (asserts! (is-eq tx-sender nexus-sovereign) err-sovereign-only)
    (asserts! (> signal-id u0) err-invalid-signal)
    (asserts! (< signal-id (var-get next-signal-id)) err-signal-not-found)
    (let ((signal-data (unwrap! (get-ethereal-signal signal-id) err-signal-not-found)))
      (begin
        (map-set ethereal-signals
          { signal-id: signal-id }
          (merge signal-data { is-terminated: true, is-harmonized: true })
        )
        (ok true)
      )
    )
  )
)

(define-public (withdraw-nexus-core (amount uint))
  (begin
    (asserts! (is-eq tx-sender nexus-sovereign) err-sovereign-only)
    (let ((current-core (stx-get-balance (as-contract tx-sender))))
      (asserts! (<= amount current-core) err-insufficient-nexus-core)
      (try! (as-contract (stx-transfer? amount tx-sender nexus-sovereign)))
      (ok amount)
    )
  )
)
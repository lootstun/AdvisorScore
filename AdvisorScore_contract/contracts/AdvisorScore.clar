;; title: AdvisorScore
;; version: 1.0.0
;; summary: Advisory specialist reputation oracle measuring project success rates, client satisfaction, and industry expertise
;; description: A decentralized reputation system for advisory specialists with portfolio-backed scoring and time-decay updates

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ADVISOR-NOT-FOUND (err u101))
(define-constant ERR-ADVISOR-ALREADY-EXISTS (err u102))
(define-constant ERR-PROJECT-NOT-FOUND (err u103))
(define-constant ERR-INVALID-RATING (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-PROJECT-ALREADY-RATED (err u106))
(define-constant ERR-ALREADY-REGISTERED (err u107))

;; Time decay constants (in blocks - approximately 1 block = 10 minutes on Stacks)
(define-constant BLOCKS-PER-MONTH u4320) ;; ~30 days
(define-constant DECAY-RATE u95) ;; 95% retention per month (5% decay)

;; data vars
(define-data-var advisor-count uint u0)
(define-data-var project-count uint u0)

;; data maps

;; Advisor profile data
(define-map advisors
    principal
    {
        registered-at: uint,
        expertise-areas: (string-ascii 256),
        total-projects: uint,
        successful-projects: uint,
        total-rating-points: uint,
        rating-count: uint,
        active: bool
    }
)

;; Project records
(define-map projects
    uint ;; project-id
    {
        advisor: principal,
        client: principal,
        created-at: uint,
        completed-at: (optional uint),
        success: bool,
        rating: (optional uint), ;; 1-5 scale
        description: (string-ascii 256),
        has-been-rated: bool
    }
)

;; Track projects per advisor
(define-map advisor-projects
    principal
    (list 100 uint) ;; list of project IDs
)

;; Client ratings for advisors (prevents duplicate ratings)
(define-map client-advisor-ratings
    { client: principal, advisor: principal }
    (list 10 uint) ;; list of project IDs they've rated
)

;; Reputation scores (cached with block height for decay calculation)
(define-map reputation-scores
    principal
    {
        score: uint, ;; Base score out of 10000 (for precision)
        last-updated: uint,
        success-rate: uint, ;; Percentage (0-100)
        avg-rating: uint ;; Average rating * 100 (0-500)
    }
)

;; public functions

;; Register as an advisor
(define-public (register-advisor (expertise (string-ascii 256)))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (> (len expertise) u0) ERR-INVALID-PARAMETERS)
        (asserts! (is-none (map-get? advisors caller)) ERR-ALREADY-REGISTERED)

        (map-set advisors caller {
            registered-at: burn-block-height,
            expertise-areas: expertise,
            total-projects: u0,
            successful-projects: u0,
            total-rating-points: u0,
            rating-count: u0,
            active: true
        })

        (map-set advisor-projects caller (list))

        (var-set advisor-count (+ (var-get advisor-count) u1))
        (ok true)
    )
)

;; Update advisor expertise
(define-public (update-expertise (expertise (string-ascii 256)))
    (let
        (
            (caller tx-sender)
            (advisor-data (unwrap! (map-get? advisors caller) ERR-ADVISOR-NOT-FOUND))
        )
        (asserts! (> (len expertise) u0) ERR-INVALID-PARAMETERS)

        (map-set advisors caller (merge advisor-data { expertise-areas: expertise }))
        (ok true)
    )
)

;; Create a new project
(define-public (create-project (advisor principal) (description (string-ascii 256)))
    (let
        (
            (caller tx-sender)
            (project-id (+ (var-get project-count) u1))
            (advisor-data (unwrap! (map-get? advisors advisor) ERR-ADVISOR-NOT-FOUND))
            (current-projects (default-to (list) (map-get? advisor-projects advisor)))
        )
        (asserts! (> (len description) u0) ERR-INVALID-PARAMETERS)
        (asserts! (get active advisor-data) ERR-ADVISOR-NOT-FOUND)

        ;; Create project record
        (map-set projects project-id {
            advisor: advisor,
            client: caller,
            created-at: burn-block-height,
            completed-at: none,
            success: false,
            rating: none,
            description: description,
            has-been-rated: false
        })

        ;; Add project to advisor's list
        (map-set advisor-projects advisor (unwrap-panic (as-max-len? (append current-projects project-id) u100)))

        (var-set project-count project-id)
        (ok project-id)
    )
)

;; Complete a project and mark success status
(define-public (complete-project (project-id uint) (success bool))
    (let
        (
            (project-data (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Only the advisor or client can mark completion
        (asserts! (or (is-eq caller (get advisor project-data))
                     (is-eq caller (get client project-data)))
                 ERR-NOT-AUTHORIZED)
        (asserts! (is-none (get completed-at project-data)) ERR-INVALID-PARAMETERS)

        ;; Update project
        (map-set projects project-id (merge project-data {
            completed-at: (some burn-block-height),
            success: success
        }))

        ;; Update advisor stats
        (try! (update-advisor-stats (get advisor project-data) success))

        (ok true)
    )
)

;; Rate an advisor for a completed project
(define-public (rate-advisor (project-id uint) (rating uint))
    (let
        (
            (project-data (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
            (caller tx-sender)
            (advisor (get advisor project-data))
            (advisor-data (unwrap! (map-get? advisors advisor) ERR-ADVISOR-NOT-FOUND))
        )
        ;; Validate rating (1-5 scale)
        (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
        ;; Only the client can rate
        (asserts! (is-eq caller (get client project-data)) ERR-NOT-AUTHORIZED)
        ;; Project must be completed
        (asserts! (is-some (get completed-at project-data)) ERR-INVALID-PARAMETERS)
        ;; Project must not already be rated
        (asserts! (not (get has-been-rated project-data)) ERR-PROJECT-ALREADY-RATED)

        ;; Update project with rating
        (map-set projects project-id (merge project-data {
            rating: (some rating),
            has-been-rated: true
        }))

        ;; Update advisor rating stats
        (map-set advisors advisor (merge advisor-data {
            total-rating-points: (+ (get total-rating-points advisor-data) rating),
            rating-count: (+ (get rating-count advisor-data) u1)
        }))

        ;; Update reputation score
        (try! (calculate-reputation-score advisor))

        (ok true)
    )
)

;; Deactivate advisor account
(define-public (deactivate-advisor)
    (let
        (
            (caller tx-sender)
            (advisor-data (unwrap! (map-get? advisors caller) ERR-ADVISOR-NOT-FOUND))
        )
        (map-set advisors caller (merge advisor-data { active: false }))
        (ok true)
    )
)

;; Reactivate advisor account
(define-public (reactivate-advisor)
    (let
        (
            (caller tx-sender)
            (advisor-data (unwrap! (map-get? advisors caller) ERR-ADVISOR-NOT-FOUND))
        )
        (map-set advisors caller (merge advisor-data { active: true }))
        (ok true)
    )
)

;; read only functions

;; Get advisor profile
(define-read-only (get-advisor (advisor principal))
    (map-get? advisors advisor)
)

;; Get project details
(define-read-only (get-project (project-id uint))
    (map-get? projects project-id)
)

;; Get advisor's projects
(define-read-only (get-advisor-projects (advisor principal))
    (map-get? advisor-projects advisor)
)

;; Get current reputation score with time decay applied
(define-read-only (get-reputation-score (advisor principal))
    (match (map-get? reputation-scores advisor)
        score-data
            (let
                (
                    (blocks-elapsed (- burn-block-height (get last-updated score-data)))
                    (months-elapsed (/ blocks-elapsed BLOCKS-PER-MONTH))
                    (decay-factor (calculate-decay-factor months-elapsed))
                    (decayed-score (/ (* (get score score-data) decay-factor) u100))
                )
                (some {
                    score: decayed-score,
                    success-rate: (get success-rate score-data),
                    avg-rating: (get avg-rating score-data),
                    last-updated: (get last-updated score-data)
                })
            )
        none
    )
)

;; Get total number of advisors
(define-read-only (get-advisor-count)
    (ok (var-get advisor-count))
)

;; Get total number of projects
(define-read-only (get-project-count)
    (ok (var-get project-count))
)

;; Get advisor success rate
(define-read-only (get-success-rate (advisor principal))
    (match (map-get? advisors advisor)
        advisor-data
            (if (> (get total-projects advisor-data) u0)
                (ok (/ (* (get successful-projects advisor-data) u100) (get total-projects advisor-data)))
                (ok u0)
            )
        ERR-ADVISOR-NOT-FOUND
    )
)

;; Get advisor average rating
(define-read-only (get-average-rating (advisor principal))
    (match (map-get? advisors advisor)
        advisor-data
            (if (> (get rating-count advisor-data) u0)
                (ok (/ (* (get total-rating-points advisor-data) u100) (get rating-count advisor-data)))
                (ok u0)
            )
        ERR-ADVISOR-NOT-FOUND
    )
)

;; private functions

;; Update advisor project statistics
(define-private (update-advisor-stats (advisor principal) (success bool))
    (let
        (
            (advisor-data (unwrap! (map-get? advisors advisor) ERR-ADVISOR-NOT-FOUND))
        )
        (map-set advisors advisor (merge advisor-data {
            total-projects: (+ (get total-projects advisor-data) u1),
            successful-projects: (if success
                                    (+ (get successful-projects advisor-data) u1)
                                    (get successful-projects advisor-data))
        }))

        ;; Recalculate reputation score
        (calculate-reputation-score advisor)
    )
)

;; Calculate comprehensive reputation score
(define-private (calculate-reputation-score (advisor principal))
    (let
        (
            (advisor-data (unwrap! (map-get? advisors advisor) ERR-ADVISOR-NOT-FOUND))
            (total-projects (get total-projects advisor-data))
            (successful-projects (get successful-projects advisor-data))
            (rating-count (get rating-count advisor-data))
            (total-rating-points (get total-rating-points advisor-data))

            ;; Calculate success rate (0-100)
            (success-rate (if (> total-projects u0)
                            (/ (* successful-projects u100) total-projects)
                            u0))

            ;; Calculate average rating * 100 (0-500 for 1-5 scale)
            (avg-rating (if (> rating-count u0)
                          (/ (* total-rating-points u100) rating-count)
                          u0))

            ;; Calculate composite score (out of 10000 for precision)
            ;; Formula: (success-rate * 50) + (avg-rating * 20) = max 10000
            ;; Success rate contributes 50%, rating contributes 50%
            (score (+ (* success-rate u50) (* avg-rating u20)))
        )

        (map-set reputation-scores advisor {
            score: score,
            last-updated: burn-block-height,
            success-rate: success-rate,
            avg-rating: avg-rating
        })

        (ok score)
    )
)

;; Calculate time decay factor (returns percentage 0-100)
(define-private (calculate-decay-factor (months-elapsed uint))
    (if (<= months-elapsed u0)
        u100
        (if (is-eq months-elapsed u1)
            DECAY-RATE
            (if (is-eq months-elapsed u2)
                (/ (* DECAY-RATE DECAY-RATE) u100)
                (if (is-eq months-elapsed u3)
                    (/ (* (/ (* DECAY-RATE DECAY-RATE) u100) DECAY-RATE) u100)
                    ;; After 3+ months, use minimum decay
                    (/ (* (/ (* DECAY-RATE DECAY-RATE) u100) DECAY-RATE) u100)
                )
            )
        )
    )
)

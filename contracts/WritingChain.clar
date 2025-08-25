;; WritingChain: Creative Writing and Authorship Reward System
;; Version: 1.0.0

;; Constants
(define-constant LIBRARY_CAPACITY u3000000)
(define-constant BASE_WRITING_REWARD u35)
(define-constant LITERARY_BONUS u16)
(define-constant MAX_AUTHOR_LEVEL u20)
(define-constant ERR_INVALID_WRITING_ACTIVITY u1)
(define-constant ERR_NO_WRITING_TOKENS u2)
(define-constant ERR_LIBRARY_CAPACITY_EXCEEDED u3)
(define-constant BLOCKS_PER_WRITING_SEASON u2592)
(define-constant MANUSCRIPT_PRESERVATION_MULTIPLIER u8)
(define-constant MIN_PRESERVATION_PERIOD u1296)
(define-constant EARLY_WRITING_PENALTY u22)

;; Data Variables
(define-data-var total-writing-tokens-distributed uint u0)
(define-data-var total-writing-activities uint u0)
(define-data-var library-supervisor principal tx-sender)

;; Data Maps
(define-map author-activities principal uint)
(define-map author-writing-tokens principal uint)
(define-map writing-session-start-time principal uint)
(define-map author-literary-level principal uint)
(define-map author-last-activity principal uint)
(define-map author-preserved-manuscripts principal uint)
(define-map author-preservation-start-block principal uint)
(define-map writing-genre-focus principal uint)
(define-map author-published-works principal uint)
(define-map narrative-skill-mastery principal uint)

;; Public Functions
(define-public (start-writing-session (genre-type uint) (word-count-target uint))
  (let
    (
      (author tx-sender)
    )
    (asserts! (and (> genre-type u0) (> word-count-target u0) (<= word-count-target u50000)) (err ERR_INVALID_WRITING_ACTIVITY))
    (map-set writing-session-start-time author burn-block-height)
    (map-set writing-genre-focus author genre-type)
    (ok true)
  ))

(define-public (complete-writing-piece (word-count-target uint) (quality-score uint))
  (let
    (
      (author tx-sender)
      (start-block (default-to u0 (map-get? writing-session-start-time author)))
      (blocks-writing (- burn-block-height start-block))
      (last-activity-block (default-to u0 (map-get? author-last-activity author)))
      (literary-level (default-to u0 (map-get? author-literary-level author)))
      (capped-literary (if (<= literary-level MAX_AUTHOR_LEVEL) literary-level MAX_AUTHOR_LEVEL))
      (narrative-bonus (default-to u0 (map-get? narrative-skill-mastery author)))
      (quality-bonus (/ (* quality-score u12) u100))
      (word-count-bonus (/ word-count-target u1000))
      (writing-reward (+ BASE_WRITING_REWARD (* capped-literary LITERARY_BONUS) narrative-bonus quality-bonus word-count-bonus))
    )
    (asserts! (and (> start-block u0) (>= blocks-writing (/ word-count-target u100)) (<= quality-score u100)) (err ERR_INVALID_WRITING_ACTIVITY))
    
    (map-set author-activities author (+ (default-to u0 (map-get? author-activities author)) u1))
    (map-set author-writing-tokens author (+ (default-to u0 (map-get? author-writing-tokens author)) writing-reward))
    
    (if (< (- burn-block-height last-activity-block) BLOCKS_PER_WRITING_SEASON)
      (map-set author-literary-level author (+ literary-level u1))
      (map-set author-literary-level author u1)
    )
    
    (if (>= quality-score u90)
      (begin
        (map-set author-published-works author (+ (default-to u0 (map-get? author-published-works author)) u1))
        (map-set narrative-skill-mastery author (+ narrative-bonus u8))
      )
      true
    )
    
    (map-set author-last-activity author burn-block-height)
    (var-set total-writing-activities (+ (var-get total-writing-activities) u1))
    (var-set total-writing-tokens-distributed (+ (var-get total-writing-tokens-distributed) writing-reward))
    
    (asserts! (<= (var-get total-writing-tokens-distributed) LIBRARY_CAPACITY) (err ERR_LIBRARY_CAPACITY_EXCEEDED))
    (ok writing-reward)
  ))

(define-public (claim-writing-rewards)
  (let
    (
      (author tx-sender)
      (token-balance (default-to u0 (map-get? author-writing-tokens author)))
    )
    (asserts! (> token-balance u0) (err ERR_NO_WRITING_TOKENS))
    (map-set author-writing-tokens author u0)
    (ok token-balance)
  ))

;; Manuscript Preservation Features
(define-public (preserve-manuscripts (amount uint))
  (let
    (
      (author tx-sender)
    )
    (asserts! (> amount u0) (err ERR_INVALID_WRITING_ACTIVITY))
    (asserts! (>= (var-get total-writing-tokens-distributed) amount) (err ERR_LIBRARY_CAPACITY_EXCEEDED))
    
    (map-set author-preserved-manuscripts author amount)
    (map-set author-preservation-start-block author burn-block-height)
    (var-set total-writing-tokens-distributed (- (var-get total-writing-tokens-distributed) amount))
    (ok amount)
  ))

(define-public (release-preserved-manuscripts)
  (let
    (
      (author tx-sender)
      (preserved-amount (default-to u0 (map-get? author-preserved-manuscripts author)))
      (preservation-start-block (default-to u0 (map-get? author-preservation-start-block author)))
      (blocks-preserved (- burn-block-height preservation-start-block))
      (penalty (if (< blocks-preserved MIN_PRESERVATION_PERIOD) (/ (* preserved-amount EARLY_WRITING_PENALTY) u100) u0))
      (preservation-bonus (if (>= blocks-preserved MIN_PRESERVATION_PERIOD) (/ (* preserved-amount MANUSCRIPT_PRESERVATION_MULTIPLIER) u100) u0))
      (final-amount (+ (- preserved-amount penalty) preservation-bonus))
    )
    (asserts! (> preserved-amount u0) (err ERR_NO_WRITING_TOKENS))
    
    (map-set author-preserved-manuscripts author u0)
    (map-set author-preservation-start-block author u0)
    (var-set total-writing-tokens-distributed (+ (var-get total-writing-tokens-distributed) final-amount))
    (ok final-amount)
  ))

(define-public (publish-novel (novel-title (string-utf8 128)) (chapter-count uint))
  (let
    (
      (author tx-sender)
      (literary-level (default-to u0 (map-get? author-literary-level author)))
      (published-works (default-to u0 (map-get? author-published-works author)))
      (novel-bonus (+ (* chapter-count u50) (* published-works u20) (* literary-level u15)))
    )
    (asserts! (and (> (len novel-title) u0) (>= literary-level u12) (> chapter-count u0)) (err ERR_INVALID_WRITING_ACTIVITY))
    
    (map-set author-writing-tokens author (+ (default-to u0 (map-get? author-writing-tokens author)) novel-bonus))
    (var-set total-writing-tokens-distributed (+ (var-get total-writing-tokens-distributed) novel-bonus))
    
    (ok novel-bonus)
  ))

(define-public (host-writing-workshop (attendee-count uint) (workshop-hours uint))
  (let
    (
      (author tx-sender)
      (literary-level (default-to u0 (map-get? author-literary-level author)))
      (narrative-mastery (default-to u0 (map-get? narrative-skill-mastery author)))
      (workshop-bonus (+ (* attendee-count u35) (* workshop-hours u10) (* narrative-mastery u4)))
    )
    (asserts! (and (> attendee-count u0) (> workshop-hours u0) (>= literary-level u14)) (err ERR_INVALID_WRITING_ACTIVITY))
    
    (map-set author-writing-tokens author (+ (default-to u0 (map-get? author-writing-tokens author)) workshop-bonus))
    (var-set total-writing-tokens-distributed (+ (var-get total-writing-tokens-distributed) workshop-bonus))
    
    (ok workshop-bonus)
  ))

(define-public (enter-writing-contest (contest-level uint) (submission-fee uint))
  (let
    (
      (author tx-sender)
      (literary-level (default-to u0 (map-get? author-literary-level author)))
      (published-works (default-to u0 (map-get? author-published-works author)))
      (contest-bonus (+ (* contest-level u45) (* published-works u12)))
    )
    (asserts! (and (> contest-level u0) (>= literary-level u8) (> submission-fee u0)) (err ERR_INVALID_WRITING_ACTIVITY))
    (asserts! (>= (var-get total-writing-tokens-distributed) submission-fee) (err ERR_LIBRARY_CAPACITY_EXCEEDED))
    
    (map-set author-writing-tokens author (+ (default-to u0 (map-get? author-writing-tokens author)) contest-bonus))
    (var-set total-writing-tokens-distributed (+ (- (var-get total-writing-tokens-distributed) submission-fee) contest-bonus))
    
    (ok contest-bonus)
  ))

;; Read-Only Functions
(define-read-only (get-writing-activity-count (user principal))
  (default-to u0 (map-get? author-activities user)))

(define-read-only (get-writing-token-balance (user principal))
  (default-to u0 (map-get? author-writing-tokens user)))

(define-read-only (get-literary-level (user principal))
  (default-to u0 (map-get? author-literary-level user)))

(define-read-only (get-published-works (user principal))
  (default-to u0 (map-get? author-published-works user)))

(define-read-only (get-preserved-manuscripts (user principal))
  (default-to u0 (map-get? author-preserved-manuscripts user)))

(define-read-only (get-narrative-mastery (user principal))
  (default-to u0 (map-get? narrative-skill-mastery user)))

(define-read-only (get-library-stats)
  {
    total-writing-activities: (var-get total-writing-activities),
    total-writing-tokens-distributed: (var-get total-writing-tokens-distributed),
    library-capacity: LIBRARY_CAPACITY
  })

(define-read-only (calculate-writing-reward (literary-level uint) (quality-score uint) (narrative-bonus uint) (word-count uint))
  (let
    (
      (capped-literary (if (<= literary-level MAX_AUTHOR_LEVEL) literary-level MAX_AUTHOR_LEVEL))
      (quality-bonus (/ (* quality-score u12) u100))
      (word-count-bonus (/ word-count u1000))
    )
    (+ BASE_WRITING_REWARD (* capped-literary LITERARY_BONUS) narrative-bonus quality-bonus word-count-bonus)
  ))

;; Private Functions
(define-private (is-library-supervisor)
  (is-eq tx-sender (var-get library-supervisor)))

(define-private (validate-writing-parameters (word-count-target uint) (quality-score uint))
  (and (> word-count-target u0) (<= quality-score u100)))
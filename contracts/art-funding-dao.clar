;; Art Funding DAO - Tokenized Public Art Funding System
;; A decentralized platform where artists propose projects and receive funding through community governance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-proposal-not-active (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-voting-period-active (err u106))
(define-constant err-insufficient-tokens (err u107))
(define-constant err-invalid-recipient (err u108))
(define-constant err-transfer-failed (err u109))
(define-constant err-quorum-not-met (err u110))
(define-constant err-insufficient-treasury (err u111))

;; Token configuration
(define-constant token-name "Art Funding DAO Token")
(define-constant token-symbol "ARTDAO")
(define-constant token-decimals u6)
(define-constant total-supply u1000000000000) ;; 1 million tokens with 6 decimals

;; Governance parameters
(define-constant quorum-percentage u30) ;; 30% of tokens must participate
(define-constant approval-threshold u66) ;; 66% approval required
(define-constant default-voting-period u1440) ;; ~10 days in blocks
(define-constant min-proposal-amount u1000000) ;; 1 STX minimum

;; Data Variables
(define-data-var proposal-count uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var total-contributions uint u0)

;; Data Maps

;; Token balances for governance
(define-map token-balances principal uint)

;; Proposal storage
(define-map proposals
  uint
  {
    artist: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    funding-amount: uint,
    votes-for: uint,
    votes-against: uint,
    start-block: uint,
    end-block: uint,
    status: (string-ascii 20),
    total-voters: uint,
    duration-days: uint
  }
)

;; Track who voted on which proposal
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, weight: uint }
)

;; Track voter participation per proposal
(define-map proposal-voters
  { proposal-id: uint, voter: principal }
  bool
)

;; Treasury contributors tracking
(define-map contributors principal uint)

;; Token allowances for transfers
(define-map allowances
  { owner: principal, spender: principal }
  uint
)

;; Initialize contract with token distribution
(define-private (initialize)
  (begin
    (map-set token-balances contract-owner total-supply)
    (ok true)
  )
)

;; Token Functions

;; Get token balance for an address
(define-read-only (get-token-balance (account principal))
  (default-to u0 (map-get? token-balances account))
)

;; Transfer tokens between addresses
(define-public (transfer-tokens (amount uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) err-owner-only)
    (asserts! (not (is-eq recipient sender)) err-invalid-recipient)
    (let
      (
        (sender-balance (get-token-balance sender))
      )
      (asserts! (>= sender-balance amount) err-insufficient-tokens)
      (map-set token-balances sender (- sender-balance amount))
      (map-set token-balances recipient (+ (get-token-balance recipient) amount))
      (ok true)
    )
  )
)

;; Proposal Functions

;; Submit a new art project proposal
(define-public (submit-proposal 
    (title (string-ascii 100))
    (description (string-utf8 500))
    (funding-amount uint)
    (duration-days uint)
  )
  (let
    (
      (proposal-id (+ (var-get proposal-count) u1))
      (start-block stacks-block-height)
      (voting-blocks (* duration-days u144)) ;; Approximate blocks per day
      (end-block (+ stacks-block-height voting-blocks))
    )
    (asserts! (>= funding-amount min-proposal-amount) err-invalid-amount)
    (asserts! (> duration-days u0) err-invalid-amount)
    
    (map-set proposals proposal-id {
      artist: tx-sender,
      title: title,
      description: description,
      funding-amount: funding-amount,
      votes-for: u0,
      votes-against: u0,
      start-block: start-block,
      end-block: end-block,
      status: "active",
      total-voters: u0,
      duration-days: duration-days
    })
    
    (var-set proposal-count proposal-id)
    (ok proposal-id)
  )
)

;; Vote on an active proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (voter-balance (get-token-balance tx-sender))
      (current-votes-for (get votes-for proposal))
      (current-votes-against (get votes-against proposal))
      (current-voters (get total-voters proposal))
    )
    (asserts! (> voter-balance u0) err-insufficient-tokens)
    (asserts! (is-eq (get status proposal) "active") err-proposal-not-active)
    (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-not-active)
    (asserts! (is-none (map-get? proposal-voters { proposal-id: proposal-id, voter: tx-sender })) err-already-voted)
    
    ;; Record vote
    (map-set votes 
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote-for, weight: voter-balance }
    )
    
    ;; Mark voter as having participated
    (map-set proposal-voters { proposal-id: proposal-id, voter: tx-sender } true)
    
    ;; Update vote counts
    (if vote-for
      (map-set proposals proposal-id (merge proposal { 
        votes-for: (+ current-votes-for voter-balance),
        total-voters: (+ current-voters u1)
      }))
      (map-set proposals proposal-id (merge proposal { 
        votes-against: (+ current-votes-against voter-balance),
        total-voters: (+ current-voters u1)
      }))
    )
    
    (ok true)
  )
)

;; Finalize proposal after voting period
(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (votes-for (get votes-for proposal))
      (votes-against (get votes-against proposal))
      (total-votes (+ votes-for votes-against))
      (funding-amount (get funding-amount proposal))
      (artist (get artist proposal))
      (current-treasury (var-get treasury-balance))
    )
    (asserts! (is-eq (get status proposal) "active") err-proposal-not-active)
    (asserts! (> stacks-block-height (get end-block proposal)) err-voting-period-active)
    
    ;; Calculate if quorum is met (30% of total supply)
    (let
      (
        (quorum-required (/ (* total-supply quorum-percentage) u100))
        (approval-votes-needed (/ (* total-votes approval-threshold) u100))
      )
      
      (if (and 
            (>= total-votes quorum-required)
            (>= votes-for approval-votes-needed)
            (>= current-treasury funding-amount)
          )
        ;; Proposal passed - distribute funds
        (begin
          (map-set proposals proposal-id (merge proposal { status: "passed" }))
          (var-set treasury-balance (- current-treasury funding-amount))
          (try! (as-contract (stx-transfer? funding-amount tx-sender artist)))
          (ok "passed")
        )
        ;; Proposal failed
        (begin
          (if (< total-votes quorum-required)
            (map-set proposals proposal-id (merge proposal { status: "expired" }))
            (map-set proposals proposal-id (merge proposal { status: "rejected" }))
          )
          (ok "failed")
        )
      )
    )
  )
)

;; Treasury Functions

;; Contribute STX to the treasury
(define-public (contribute-to-treasury (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (var-set total-contributions (+ (var-get total-contributions) amount))
    (map-set contributors tx-sender 
      (+ (default-to u0 (map-get? contributors tx-sender)) amount)
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get proposal status
(define-read-only (get-proposal-status (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (ok (get status proposal))
    err-not-found
  )
)

;; Get vote counts for a proposal
(define-read-only (get-vote-count (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (ok {
      votes-for: (get votes-for proposal),
      votes-against: (get votes-against proposal),
      total-voters: (get total-voters proposal)
    })
    err-not-found
  )
)

;; Check if address has voted on proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? proposal-voters { proposal-id: proposal-id, voter: voter }))
)

;; Get voter's vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
  (ok (var-get treasury-balance))
)

;; Get total contributions received
(define-read-only (get-total-contributions)
  (ok (var-get total-contributions))
)

;; Get contributor's total contribution
(define-read-only (get-contributor-amount (contributor principal))
  (ok (default-to u0 (map-get? contributors contributor)))
)

;; Get total proposal count
(define-read-only (get-proposal-count)
  (ok (var-get proposal-count))
)

;; Get token info
(define-read-only (get-token-info)
  (ok {
    name: token-name,
    symbol: token-symbol,
    decimals: token-decimals,
    total-supply: total-supply
  })
)

;; Check if proposal is active and can be voted on
(define-read-only (is-proposal-active (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (ok (and 
      (is-eq (get status proposal) "active")
      (<= stacks-block-height (get end-block proposal))
    ))
    err-not-found
  )
)

;; Calculate current voting results
(define-read-only (get-voting-results (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (let
        (
          (votes-for (get votes-for proposal))
          (votes-against (get votes-against proposal))
          (total-votes (+ votes-for votes-against))
          (quorum-required (/ (* total-supply quorum-percentage) u100))
        )
        (ok {
          votes-for: votes-for,
          votes-against: votes-against,
          total-votes: total-votes,
          quorum-met: (>= total-votes quorum-required),
          approval-percentage: (if (> total-votes u0) 
            (/ (* votes-for u100) total-votes)
            u0
          ),
          blocks-remaining: (if (> (get end-block proposal) stacks-block-height)
            (- (get end-block proposal) stacks-block-height)
            u0
          )
        })
      )
    err-not-found
  )
)

;; Get all proposals by artist
(define-read-only (get-artist-proposal-count (artist principal))
  (ok (fold count-artist-proposals (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) { artist: artist, count: u0 }))
)

;; Helper function to count artist proposals
(define-private (count-artist-proposals (proposal-id uint) (data { artist: principal, count: uint }))
  (match (map-get? proposals proposal-id)
    proposal
      (if (is-eq (get artist proposal) (get artist data))
        { artist: (get artist data), count: (+ (get count data) u1) }
        data
      )
    data
  )
)

;; Administrative Functions

;; Distribute initial tokens to early supporters
(define-public (distribute-tokens (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (transfer-tokens amount contract-owner recipient))
    (ok true)
  )
)

;; Get contract information
(define-read-only (get-contract-info)
  (ok {
    owner: contract-owner,
    proposal-count: (var-get proposal-count),
    treasury-balance: (var-get treasury-balance),
    total-contributions: (var-get total-contributions),
    quorum-percentage: quorum-percentage,
    approval-threshold: approval-threshold,
    min-proposal-amount: min-proposal-amount
  })
)

;; Initialize the contract on deployment
(initialize)

;; title: art-funding-dao
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;


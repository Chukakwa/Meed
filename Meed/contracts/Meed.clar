;; Meed - Reward Distribution and Recompense Management
;; A subsidiary smart contract for automated reward distribution and user recompense
;; Integrates with AutoStake platform for enhanced reward optimization

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_INSUFFICIENT_BALANCE (err u402))
(define-constant ERR_INVALID_PERCENTAGE (err u403))
(define-constant ERR_REWARD_LOCKED (err u405))
(define-constant ERR_INVALID_TOKEN (err u406))
(define-constant ERR_COOLDOWN_ACTIVE (err u407))
(define-constant ERR_DISTRIBUTION_FAILED (err u408))
(define-constant ERR_INVALID_PERIOD (err u409))
(define-constant ERR_ALREADY_CLAIMED (err u410))
(define-constant ERR_VESTING_ACTIVE (err u411))

;; Data Variables
(define-data-var total-rewards-distributed uint u0)
(define-data-var next-reward-pool-id uint u1)
(define-data-var distribution-fee-bps uint u50) ;; 0.5% in basis points
(define-data-var min-claim-threshold uint u100000) ;; Minimum amount for claims
(define-data-var vesting-enabled bool true)
(define-data-var emergency-pause bool false)

;; Data Maps

;; Reward pools for different tokens/strategies
(define-map reward-pools
  { pool-id: uint }
  {
    token: principal,
    strategy-id: uint,
    total-allocated: uint,
    total-distributed: uint,
    rewards-per-block: uint,
    start-block: uint,
    end-block: uint,
    active: bool,
    created-by: principal,
    last-update: uint
  }
)

;; User reward balances and claims
(define-map user-rewards
  { user: principal, pool-id: uint }
  {
    earned: uint,
    claimed: uint,
    last-claim-block: uint,
    multiplier: uint, ;; Bonus multiplier in basis points (10000 = 1x)
    locked-until: uint,
    vesting-schedule: uint ;; Blocks for vesting period
  }
)

;; Reward distribution snapshots for historical tracking
(define-map reward-snapshots
  { pool-id: uint, block-height: uint }
  {
    total-participants: uint,
    reward-rate: uint,
    cumulative-rewards: uint,
    timestamp: uint
  }
)

;; User staking positions for reward calculations
(define-map user-stakes
  { user: principal, pool-id: uint }
  {
    amount: uint,
    stake-block: uint,
    weight: uint, ;; Staking weight for reward calculation
    boost-factor: uint, ;; Additional boost from loyalty/time
    last-reward-update: uint
  }
)

;; Recompense claims for specific events (slashing, bugs, etc.)
(define-map recompense-claims
  { claim-id: uint }
  {
    user: principal,
    amount: uint,
    reason: (string-ascii 128),
    approved: bool,
    claimed: bool,
    submitted-at: uint,
    approved-at: uint,
    expires-at: uint
  }
)

;; Vesting schedules for long-term rewards
(define-map vesting-schedules
  { user: principal, schedule-id: uint }
  {
    total-amount: uint,
    vested-amount: uint,
    start-block: uint,
    cliff-blocks: uint,
    vesting-blocks: uint,
    last-vest-block: uint
  }
)

;; Private Functions

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (calculate-reward-share 
  (user-stake uint) 
  (total-stake uint) 
  (pool-rewards uint))
  (if (> total-stake u0)
    (/ (* user-stake pool-rewards) total-stake)
    u0
  )
)

(define-private (apply-multiplier (amount uint) (multiplier uint))
  (/ (* amount multiplier) u10000)
)

(define-private (calculate-time-boost (stake-blocks uint))
  (let 
    (
      (weeks-staked (/ stake-blocks u1008)) ;; Assuming ~10min blocks, 1008 blocks/week
    )
    (if (>= weeks-staked u52) ;; 1 year
      u12000 ;; 20% boost
      (if (>= weeks-staked u26) ;; 6 months
        u11000 ;; 10% boost
        (if (>= weeks-staked u12) ;; 3 months
          u10500 ;; 5% boost
          u10000 ;; No boost
        )
      )
    )
  )
)

(define-private (is-reward-claimable (pool-id uint) (user principal))
  (let 
    (
      (user-reward (default-to 
        { earned: u0, claimed: u0, last-claim-block: u0, multiplier: u10000, locked-until: u0, vesting-schedule: u0 }
        (map-get? user-rewards { user: user, pool-id: pool-id })))
      (claimable-amount (- (get earned user-reward) (get claimed user-reward)))
    )
    (and 
      (> claimable-amount (var-get min-claim-threshold))
      (<= (get locked-until user-reward) stacks-block-height)
      (not (var-get emergency-pause))
    )
  )
)

(define-private (update-reward-snapshot (pool-id uint) (participants uint) (rate uint))
  (map-set reward-snapshots
    { pool-id: pool-id, block-height: stacks-block-height }
    {
      total-participants: participants,
      reward-rate: rate,
      cumulative-rewards: (+ 
        (default-to u0 (get cumulative-rewards 
          (map-get? reward-snapshots { pool-id: pool-id, block-height: (- stacks-block-height u1) })))
        rate),
      timestamp: stacks-block-height
    }
  )
)

(define-private (calculate-vested-amount 
  (total-amount uint) 
  (start-block uint) 
  (cliff-blocks uint) 
  (vesting-blocks uint))
  (let 
    (
      (current-block stacks-block-height)
      (elapsed-blocks (- current-block start-block))
    )
    (if (< elapsed-blocks cliff-blocks)
      u0
      (if (>= elapsed-blocks (+ cliff-blocks vesting-blocks))
        total-amount
        (let 
          (
            (vesting-elapsed (- elapsed-blocks cliff-blocks))
            (vesting-progress (/ (* vesting-elapsed u10000) vesting-blocks))
          )
          (/ (* total-amount vesting-progress) u10000)
        )
      )
    )
  )
)

;; Public Functions - Pool Management

(define-public (create-reward-pool 
  (token principal)
  (strategy-id uint)
  (total-allocation uint)
  (rewards-per-block uint)
  (duration-blocks uint))
  (let 
    (
      (pool-id (var-get next-reward-pool-id))
      (start-block stacks-block-height)
      (end-block (+ start-block duration-blocks))
    )
    (asserts! (> total-allocation u0) ERR_INVALID_AMOUNT)
    (asserts! (> rewards-per-block u0) ERR_INVALID_AMOUNT)
    (asserts! (> duration-blocks u144) ERR_INVALID_PERIOD) ;; At least 24 hours
    (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
    
    ;; Create reward pool
    (map-set reward-pools
      { pool-id: pool-id }
      {
        token: token,
        strategy-id: strategy-id,
        total-allocated: total-allocation,
        total-distributed: u0,
        rewards-per-block: rewards-per-block,
        start-block: start-block,
        end-block: end-block,
        active: true,
        created-by: tx-sender,
        last-update: start-block
      }
    )
    
    ;; Increment pool counter
    (var-set next-reward-pool-id (+ pool-id u1))
    
    ;; Create initial snapshot
    (update-reward-snapshot pool-id u0 rewards-per-block)
    
    (ok pool-id)
  )
)

(define-public (stake-for-rewards (pool-id uint) (amount uint))
  (let 
    (
      (pool (unwrap! (map-get? reward-pools { pool-id: pool-id }) ERR_NOT_FOUND))
      (current-stake (default-to 
        { amount: u0, stake-block: u0, weight: u0, boost-factor: u10000, last-reward-update: u0 }
        (map-get? user-stakes { user: tx-sender, pool-id: pool-id })))
    )
    (asserts! (get active pool) ERR_REWARD_LOCKED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= stacks-block-height (get end-block pool)) ERR_INVALID_PERIOD)
    (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
    
    ;; Update user stake
    (map-set user-stakes
      { user: tx-sender, pool-id: pool-id }
      {
        amount: (+ (get amount current-stake) amount),
        stake-block: (if (is-eq (get amount current-stake) u0) 
                       stacks-block-height 
                       (get stake-block current-stake)),
        weight: (+ (get weight current-stake) amount),
        boost-factor: (calculate-time-boost 
          (- stacks-block-height 
             (if (is-eq (get amount current-stake) u0) 
               stacks-block-height 
               (get stake-block current-stake)))),
        last-reward-update: stacks-block-height
      }
    )
    
    ;; Initialize user rewards if first time
    (if (is-eq (get amount current-stake) u0)
      (map-set user-rewards
        { user: tx-sender, pool-id: pool-id }
        {
          earned: u0,
          claimed: u0,
          last-claim-block: stacks-block-height,
          multiplier: u10000,
          locked-until: u0,
          vesting-schedule: u0
        }
      )
      true
    )
    
    (ok amount)
  )
)

(define-public (unstake-from-rewards (pool-id uint) (amount uint))
  (let 
    (
      (pool (unwrap! (map-get? reward-pools { pool-id: pool-id }) ERR_NOT_FOUND))
      (user-stake (unwrap! (map-get? user-stakes { user: tx-sender, pool-id: pool-id }) ERR_NOT_FOUND))
    )
    (asserts! (>= (get amount user-stake) amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Update rewards before unstaking
    (try! (update-user-rewards pool-id tx-sender))
    
    ;; Update user stake
    (map-set user-stakes
      { user: tx-sender, pool-id: pool-id }
      (merge user-stake {
        amount: (- (get amount user-stake) amount),
        weight: (- (get weight user-stake) amount),
        last-reward-update: stacks-block-height
      })
    )
    
    (ok amount)
  )
)

;; Public Functions - Reward Distribution

(define-public (update-user-rewards (pool-id uint) (user principal))
  (let 
    (
      (pool (unwrap! (map-get? reward-pools { pool-id: pool-id }) ERR_NOT_FOUND))
      (user-stake (unwrap! (map-get? user-stakes { user: user, pool-id: pool-id }) ERR_NOT_FOUND))
      (user-reward (default-to 
        { earned: u0, claimed: u0, last-claim-block: u0, multiplier: u10000, locked-until: u0, vesting-schedule: u0 }
        (map-get? user-rewards { user: user, pool-id: pool-id })))
      (blocks-since-update (- stacks-block-height (get last-reward-update user-stake)))
      (base-rewards (* blocks-since-update (get rewards-per-block pool)))
      (user-share (calculate-reward-share 
        (get weight user-stake) 
        (get total-allocated pool) 
        base-rewards))
      (boosted-rewards (apply-multiplier user-share (get boost-factor user-stake)))
      (final-rewards (apply-multiplier boosted-rewards (get multiplier user-reward)))
    )
    (asserts! (get active pool) ERR_REWARD_LOCKED)
    (asserts! (<= stacks-block-height (get end-block pool)) ERR_INVALID_PERIOD)
    
    ;; Update user rewards
    (map-set user-rewards
      { user: user, pool-id: pool-id }
      (merge user-reward {
        earned: (+ (get earned user-reward) final-rewards)
      })
    )
    
    ;; Update user stake timestamp
    (map-set user-stakes
      { user: user, pool-id: pool-id }
      (merge user-stake {
        last-reward-update: stacks-block-height
      })
    )
    
    ;; Update pool distribution
    (map-set reward-pools
      { pool-id: pool-id }
      (merge pool {
        total-distributed: (+ (get total-distributed pool) final-rewards),
        last-update: stacks-block-height
      })
    )
    
    (ok final-rewards)
  )
)

(define-public (claim-rewards (pool-id uint))
  (let 
    (
      (user-reward (unwrap! (map-get? user-rewards { user: tx-sender, pool-id: pool-id }) ERR_NOT_FOUND))
      (claimable-amount (- (get earned user-reward) (get claimed user-reward)))
      (distribution-fee (/ (* claimable-amount (var-get distribution-fee-bps)) u10000))
      (net-amount (- claimable-amount distribution-fee))
    )
    (asserts! (is-reward-claimable pool-id tx-sender) ERR_REWARD_LOCKED)
    (asserts! (> claimable-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Update user rewards
    (map-set user-rewards
      { user: tx-sender, pool-id: pool-id }
      (merge user-reward {
        claimed: (get earned user-reward),
        last-claim-block: stacks-block-height
      })
    )
    
    ;; Update total distributed
    (var-set total-rewards-distributed 
      (+ (var-get total-rewards-distributed) claimable-amount))
    
    (ok net-amount)
  )
)

(define-public (batch-update-rewards (pool-id uint) (users (list 20 principal)))
  (let 
    (
      (pool (unwrap! (map-get? reward-pools { pool-id: pool-id }) ERR_NOT_FOUND))
      (total-users (len users))
    )
    (asserts! (get active pool) ERR_REWARD_LOCKED)
    (asserts! (or (is-contract-owner) (is-eq tx-sender (get created-by pool))) ERR_UNAUTHORIZED)
    (asserts! (> total-users u0) ERR_INVALID_AMOUNT)
    
    ;; Return success with number of users to be processed
    ;; Individual reward updates should be called separately for each user
    (ok total-users)
  )
)

;; Remove the helper functions that were causing issues

;; Public Functions - Recompense Management

(define-public (submit-recompense-claim 
  (amount uint) 
  (reason (string-ascii 128)))
  (let 
    (
      (claim-id (+ (var-get next-reward-pool-id) u1000000)) ;; Offset to avoid conflicts
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> (len reason) u0) ERR_INVALID_AMOUNT)
    (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
    
    ;; Create recompense claim
    (map-set recompense-claims
      { claim-id: claim-id }
      {
        user: tx-sender,
        amount: amount,
        reason: reason,
        approved: false,
        claimed: false,
        submitted-at: stacks-block-height,
        approved-at: u0,
        expires-at: (+ stacks-block-height u4320) ;; 30 days expiry
      }
    )
    
    (ok claim-id)
  )
)

(define-public (approve-recompense-claim (claim-id uint))
  (let 
    (
      (claim (unwrap! (map-get? recompense-claims { claim-id: claim-id }) ERR_NOT_FOUND))
    )
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (not (get approved claim)) ERR_ALREADY_EXISTS)
    (asserts! (not (get claimed claim)) ERR_ALREADY_CLAIMED)
    (asserts! (< stacks-block-height (get expires-at claim)) ERR_INVALID_PERIOD)
    
    ;; Approve the claim
    (map-set recompense-claims
      { claim-id: claim-id }
      (merge claim {
        approved: true,
        approved-at: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (claim-recompense (claim-id uint))
  (let 
    (
      (claim (unwrap! (map-get? recompense-claims { claim-id: claim-id }) ERR_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get user claim)) ERR_UNAUTHORIZED)
    (asserts! (get approved claim) ERR_UNAUTHORIZED)
    (asserts! (not (get claimed claim)) ERR_ALREADY_CLAIMED)
    (asserts! (< stacks-block-height (get expires-at claim)) ERR_INVALID_PERIOD)
    
    ;; Mark as claimed
    (map-set recompense-claims
      { claim-id: claim-id }
      (merge claim { claimed: true })
    )
    
    (ok (get amount claim))
  )
)

;; Public Functions - Vesting

(define-public (create-vesting-schedule 
  (user principal)
  (total-amount uint)
  (cliff-blocks uint)
  (vesting-blocks uint))
  (let 
    (
      (schedule-id stacks-block-height) ;; Use block height as unique ID
    )
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> vesting-blocks u0) ERR_INVALID_PERIOD)
    (asserts! (var-get vesting-enabled) ERR_VESTING_ACTIVE)
    
    ;; Create vesting schedule
    (map-set vesting-schedules
      { user: user, schedule-id: schedule-id }
      {
        total-amount: total-amount,
        vested-amount: u0,
        start-block: stacks-block-height,
        cliff-blocks: cliff-blocks,
        vesting-blocks: vesting-blocks,
        last-vest-block: stacks-block-height
      }
    )
    
    (ok schedule-id)
  )
)

(define-public (claim-vested-rewards (schedule-id uint))
  (let 
    (
      (schedule (unwrap! (map-get? vesting-schedules { user: tx-sender, schedule-id: schedule-id }) ERR_NOT_FOUND))
      (vested-amount (calculate-vested-amount 
        (get total-amount schedule)
        (get start-block schedule)
        (get cliff-blocks schedule)
        (get vesting-blocks schedule)))
      (claimable-amount (- vested-amount (get vested-amount schedule)))
    )
    (asserts! (> claimable-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (var-get vesting-enabled) ERR_VESTING_ACTIVE)
    
    ;; Update vesting schedule
    (map-set vesting-schedules
      { user: tx-sender, schedule-id: schedule-id }
      (merge schedule {
        vested-amount: vested-amount,
        last-vest-block: stacks-block-height
      })
    )
    
    (ok claimable-amount)
  )
)

;; Read-only Functions

(define-read-only (get-reward-pool (pool-id uint))
  (map-get? reward-pools { pool-id: pool-id })
)

(define-read-only (get-user-rewards (user principal) (pool-id uint))
  (map-get? user-rewards { user: user, pool-id: pool-id })
)

(define-read-only (get-user-stake (user principal) (pool-id uint))
  (map-get? user-stakes { user: user, pool-id: pool-id })
)

(define-read-only (get-claimable-rewards (user principal) (pool-id uint))
  (let 
    (
      (user-reward (default-to 
        { earned: u0, claimed: u0, last-claim-block: u0, multiplier: u10000, locked-until: u0, vesting-schedule: u0 }
        (map-get? user-rewards { user: user, pool-id: pool-id })))
    )
    (ok (- (get earned user-reward) (get claimed user-reward)))
  )
)

(define-read-only (get-recompense-claim (claim-id uint))
  (map-get? recompense-claims { claim-id: claim-id })
)

(define-read-only (get-vesting-schedule (user principal) (schedule-id uint))
  (map-get? vesting-schedules { user: user, schedule-id: schedule-id })
)

(define-read-only (get-vested-amount (user principal) (schedule-id uint))
  (let 
    (
      (schedule (unwrap! (map-get? vesting-schedules { user: user, schedule-id: schedule-id }) ERR_NOT_FOUND))
    )
    (ok (calculate-vested-amount 
      (get total-amount schedule)
      (get start-block schedule)
      (get cliff-blocks schedule)
      (get vesting-blocks schedule)))
  )
)

(define-read-only (get-reward-snapshot (pool-id uint) (target-block uint))
  (map-get? reward-snapshots { pool-id: pool-id, block-height: target-block })
)

;; Admin Functions

(define-public (set-distribution-fee (new-fee-bps uint))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (<= new-fee-bps u1000) ERR_INVALID_PERCENTAGE) ;; Max 10%
    (var-set distribution-fee-bps new-fee-bps)
    (ok true)
  )
)

(define-public (set-min-claim-threshold (threshold uint))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (> threshold u0) ERR_INVALID_AMOUNT)
    (var-set min-claim-threshold threshold)
    (ok true)
  )
)

(define-public (toggle-emergency-pause)
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (var-set emergency-pause (not (var-get emergency-pause)))
    (ok (var-get emergency-pause))
  )
)

(define-public (toggle-vesting-enabled)
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (var-set vesting-enabled (not (var-get vesting-enabled)))
    (ok (var-get vesting-enabled))
  )
)

(define-public (deactivate-reward-pool (pool-id uint))
  (let 
    (
      (pool (unwrap! (map-get? reward-pools { pool-id: pool-id }) ERR_NOT_FOUND))
    )
    (asserts! (or (is-contract-owner) (is-eq tx-sender (get created-by pool))) ERR_UNAUTHORIZED)
    
    (map-set reward-pools
      { pool-id: pool-id }
      (merge pool { active: false })
    )
    
    (ok true)
  )
)
;; Festival Vendor Permitting System
;; A blockchain-based vendor permit management system using NFTs
;; Vendors register, pay fees, and receive verifiable digital permits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-payment (err u102))
(define-constant err-permit-expired (err u103))
(define-constant err-permit-revoked (err u104))
(define-constant err-invalid-vendor (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-expiration (err u107))
(define-constant err-transfer-failed (err u108))
(define-constant err-not-permit-owner (err u109))
(define-constant err-invalid-fee (err u110))

;; Data Variables
(define-data-var vendor-id-nonce uint u0)
(define-data-var permit-id-nonce uint u0)
(define-data-var permit-fee uint u1000000) ;; 1 STX default fee
(define-data-var total-fees-collected uint u0)
(define-data-var permit-uri (string-ascii 256) "https://festival-permits.io/metadata/")

;; NFT Definition
(define-non-fungible-token vendor-permit uint)

;; Data Maps

;; Vendor registration data
(define-map vendors
  uint
  {
    business-name: (string-ascii 100),
    vendor-category: (string-ascii 50),
    contact-info: (string-ascii 100),
    owner: principal,
    registration-timestamp: uint,
    is-active: bool
  }
)

;; Permit details
(define-map permits
  uint
  {
    vendor-id: uint,
    issue-date: uint,
    expiration-date: uint,
    is-active: bool,
    permit-owner: principal
  }
)

;; Track vendors by principal
(define-map vendor-registrations
  principal
  (list 10 uint)
)

;; Track permits by vendor
(define-map vendor-permits
  uint
  (list 10 uint)
)

;; Track permit ownership
(define-map permit-owners
  uint
  principal
)

;; Permit validation history
(define-map permit-validations
  uint
  {
    last-validated: uint,
    validation-count: uint
  }
)

;; Private Functions

;; Generate next vendor ID
(define-private (get-next-vendor-id)
  (let ((current-id (var-get vendor-id-nonce)))
    (var-set vendor-id-nonce (+ current-id u1))
    current-id
  )
)

;; Generate next permit ID
(define-private (get-next-permit-id)
  (let ((current-id (var-get permit-id-nonce)))
    (var-set permit-id-nonce (+ current-id u1))
    current-id
  )
)


;; Add vendor ID to principal's registration list
(define-private (add-vendor-to-principal (vendor-owner principal) (vendor-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? vendor-registrations vendor-owner)))
    )
    (map-set vendor-registrations vendor-owner (unwrap-panic (as-max-len? (append current-list vendor-id) u10)))
  )
)

;; Add permit to vendor's permit list
(define-private (add-permit-to-vendor (vendor-id uint) (permit-id uint))
  (let
    (
      (current-permits (default-to (list) (map-get? vendor-permits vendor-id)))
    )
    (map-set vendor-permits vendor-id (unwrap-panic (as-max-len? (append current-permits permit-id) u10)))
  )
)

;; Calculate expiration date (90 days from now)
(define-private (calculate-expiration (current-block uint))
  (+ current-block u12960) ;; Approximately 90 days in blocks (144 blocks per day)
)

;; Read-Only Functions

;; Get vendor details by ID
(define-read-only (get-vendor-details (vendor-id uint))
  (map-get? vendors vendor-id)
)

;; Get permit information
(define-read-only (get-permit-info (permit-id uint))
  (map-get? permits permit-id)
)

;; Get all vendor registrations for a principal
(define-read-only (get-vendor-registrations (vendor-owner principal))
  (default-to (list) (map-get? vendor-registrations vendor-owner))
)

;; Get all permits for a vendor
(define-read-only (get-vendor-permits-list (vendor-id uint))
  (default-to (list) (map-get? vendor-permits vendor-id))
)

;; Get current permit fee
(define-read-only (get-permit-fee)
  (ok (var-get permit-fee))
)

;; Get total fees collected
(define-read-only (get-total-fees)
  (ok (var-get total-fees-collected))
)

;; Check if vendor exists
(define-read-only (vendor-exists (vendor-id uint))
  (is-some (map-get? vendors vendor-id))
)

;; Check permit validity
(define-read-only (is-permit-valid (permit-id uint))
  (match (map-get? permits permit-id)
    permit-data
      (ok (and
        (get is-active permit-data)
        (< stacks-block-height (get expiration-date permit-data))
      ))
    (ok false)
  )
)

;; Get permit owner
(define-read-only (get-permit-owner (permit-id uint))
  (ok (nft-get-owner? vendor-permit permit-id))
)

;; Get NFT token URI
(define-read-only (get-token-uri (token-id uint))
  (ok (some (var-get permit-uri)))
)

;; Get last permit ID issued
(define-read-only (get-last-permit-id)
  (ok (var-get permit-id-nonce))
)

;; Get last vendor ID issued
(define-read-only (get-last-vendor-id)
  (ok (var-get vendor-id-nonce))
)

;; Get permit validation history
(define-read-only (get-permit-validation-history (permit-id uint))
  (map-get? permit-validations permit-id)
)

;; Check if principal owns specific permit
(define-read-only (check-permit-ownership (permit-id uint) (owner principal))
  (match (nft-get-owner? vendor-permit permit-id)
    permit-owner (ok (is-eq permit-owner owner))
    (ok false)
  )
)

;; Public Functions

;; Register a new vendor
(define-public (register-vendor (business-name (string-ascii 100)) (vendor-category (string-ascii 50)) (contact-info (string-ascii 100)))
  (let
    (
      (new-vendor-id (get-next-vendor-id))
      (vendor-owner tx-sender)
    )
    (asserts! (> (len business-name) u0) err-invalid-vendor)
    (asserts! (> (len vendor-category) u0) err-invalid-vendor)
    
    (map-set vendors new-vendor-id
      {
        business-name: business-name,
        vendor-category: vendor-category,
        contact-info: contact-info,
        owner: vendor-owner,
        registration-timestamp: stacks-block-height,
        is-active: true
      }
    )
    
    (add-vendor-to-principal vendor-owner new-vendor-id)
    (ok new-vendor-id)
  )
)

;; Purchase a permit for registered vendor
(define-public (purchase-permit (vendor-id uint))
  (let
    (
      (permit-cost (var-get permit-fee))
      (new-permit-id (get-next-permit-id))
      (permit-owner tx-sender)
      (vendor-data (unwrap! (map-get? vendors vendor-id) err-invalid-vendor))
    )
    ;; Validate vendor exists and is active
    (asserts! (get is-active vendor-data) err-invalid-vendor)
    
    ;; Transfer payment
    (unwrap! (stx-transfer? permit-cost tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Mint NFT permit
    (unwrap! (nft-mint? vendor-permit new-permit-id permit-owner) err-transfer-failed)
    
    ;; Store permit details
    (map-set permits new-permit-id
      {
        vendor-id: vendor-id,
        issue-date: stacks-block-height,
        expiration-date: (calculate-expiration stacks-block-height),
        is-active: true,
        permit-owner: permit-owner
      }
    )
    
    ;; Update tracking maps
    (map-set permit-owners new-permit-id permit-owner)
    (add-permit-to-vendor vendor-id new-permit-id)
    
    ;; Update total fees collected
    (var-set total-fees-collected (+ (var-get total-fees-collected) permit-cost))
    
    (ok new-permit-id)
  )
)

;; Validate permit on-site
(define-public (validate-permit (permit-id uint))
  (let
    (
      (permit-data (unwrap! (map-get? permits permit-id) err-not-found))
      (validation-data (default-to {last-validated: u0, validation-count: u0} (map-get? permit-validations permit-id)))
    )
    ;; Check if permit is active
    (asserts! (get is-active permit-data) err-permit-revoked)
    
    ;; Check if permit is expired
    (asserts! (< stacks-block-height (get expiration-date permit-data)) err-permit-expired)
    
    ;; Update validation history
    (map-set permit-validations permit-id
      {
        last-validated: stacks-block-height,
        validation-count: (+ (get validation-count validation-data) u1)
      }
    )
    
    (ok true)
  )
)

;; Transfer permit to another principal
(define-public (transfer-permit (permit-id uint) (recipient principal))
  (let
    (
      (permit-data (unwrap! (map-get? permits permit-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get permit-owner permit-data)) err-not-permit-owner)
    
    ;; Transfer NFT
    (unwrap! (nft-transfer? vendor-permit permit-id tx-sender recipient) err-transfer-failed)
    
    ;; Update permit owner in map
    (map-set permits permit-id (merge permit-data {permit-owner: recipient}))
    (map-set permit-owners permit-id recipient)
    
    (ok true)
  )
)

;; Update vendor information
(define-public (update-vendor-info (vendor-id uint) (business-name (string-ascii 100)) (contact-info (string-ascii 100)))
  (let
    (
      (vendor-data (unwrap! (map-get? vendors vendor-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get owner vendor-data)) err-not-permit-owner)
    
    ;; Update vendor information
    (map-set vendors vendor-id (merge vendor-data 
      {
        business-name: business-name,
        contact-info: contact-info
      }
    ))
    
    (ok true)
  )
)

;; Deactivate vendor registration
(define-public (deactivate-vendor (vendor-id uint))
  (let
    (
      (vendor-data (unwrap! (map-get? vendors vendor-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get owner vendor-data)) err-not-permit-owner)
    
    ;; Deactivate vendor
    (map-set vendors vendor-id (merge vendor-data {is-active: false}))
    
    (ok true)
  )
)

;; Admin Functions

;; Set permit fee (owner only)
(define-public (set-permit-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-fee u0) err-invalid-fee)
    (var-set permit-fee new-fee)
    (ok true)
  )
)

;; Revoke a permit (owner only)
(define-public (revoke-permit (permit-id uint))
  (let
    (
      (permit-data (unwrap! (map-get? permits permit-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    ;; Mark permit as inactive
    (map-set permits permit-id (merge permit-data {is-active: false}))
    
    (ok true)
  )
)

;; Withdraw collected fees (owner only)
(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get total-fees-collected)) err-insufficient-payment)
    
    (unwrap! (as-contract (stx-transfer? amount tx-sender contract-owner)) err-transfer-failed)
    (var-set total-fees-collected (- (var-get total-fees-collected) amount))
    
    (ok true)
  )
)

;; Update permit URI (owner only)
(define-public (set-permit-uri (new-uri (string-ascii 256)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set permit-uri new-uri)
    (ok true)
  )
)

;; Extend permit expiration (owner only)
(define-public (extend-permit-expiration (permit-id uint) (additional-blocks uint))
  (let
    (
      (permit-data (unwrap! (map-get? permits permit-id) err-not-found))
      (new-expiration (+ (get expiration-date permit-data) additional-blocks))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    ;; Update expiration date
    (map-set permits permit-id (merge permit-data {expiration-date: new-expiration}))
    
    (ok true)
  )
)

;; title: festival-vendor-permit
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


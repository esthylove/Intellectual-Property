;; Intellectual Property & Digital Rights Management Smart Contract
;; Manages copyright, licensing, royalties, and digital rights on blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-invalid-price (err u204))
(define-constant err-insufficient-payment (err u205))
(define-constant err-license-expired (err u206))
(define-constant err-transfer-failed (err u207))
(define-constant err-invalid-royalty (err u208))
(define-constant err-not-for-sale (err u209))
(define-constant err-invalid-duration (err u210))

;; Data Variables
(define-data-var ip-counter uint u0)
(define-data-var license-counter uint u0)

;; IP Asset Types
;; 1 = Copyright (books, articles, etc)
;; 2 = Patent
;; 3 = Trademark
;; 4 = Digital Art
;; 5 = Music
;; 6 = Software
;; 7 = Video/Film

;; IP Asset Registry
(define-map intellectual-property
    { ip-id: uint }
    {
        title: (string-ascii 200),
        description: (string-ascii 1000),
        creator: principal,
        ip-type: uint,
        creation-timestamp: uint,
        metadata-hash: (buff 32),
        royalty-percentage: uint,
        is-transferable: bool,
        current-owner: principal
    }
)

;; License Registry
(define-map licenses
    { license-id: uint }
    {
        ip-id: uint,
        licensee: principal,
        licensor: principal,
        license-type: (string-ascii 50),
        start-timestamp: uint,
        end-timestamp: uint,
        price-paid: uint,
        is-active: bool,
        terms-hash: (buff 32)
    }
)

;; IP Marketplace - For Sale Listings
(define-map marketplace-listings
    { ip-id: uint }
    {
        seller: principal,
        price: uint,
        is-for-sale: bool,
        listed-timestamp: uint
    }
)

;; License Templates
(define-map license-templates
    { template-id: uint }
    {
        name: (string-ascii 100),
        description: (string-ascii 500),
        default-duration: uint,
        base-price: uint,
        creator: principal
    }
)

;; Royalty Payments Tracking
(define-map royalty-payments
    { ip-id: uint, payment-id: uint }
    {
        payer: principal,
        amount: uint,
        timestamp: uint,
        purpose: (string-ascii 100)
    }
)

;; Track royalty payment count per IP
(define-map royalty-payment-count
    { ip-id: uint }
    { count: uint }
)

;; IP Access Control - Who can use what
(define-map ip-access-rights
    { ip-id: uint, user: principal }
    {
        can-view: bool,
        can-modify: bool,
        can-distribute: bool,
        granted-timestamp: uint,
        granted-by: principal
    }
)

;; Dispute Records
(define-map disputes
    { dispute-id: uint, ip-id: uint }
    {
        plaintiff: principal,
        defendant: principal,
        description: (string-ascii 500),
        filed-timestamp: uint,
        status: (string-ascii 20),
        resolver: (optional principal)
    }
)

;; Co-ownership tracking
(define-map co-owners
    { ip-id: uint, owner: principal }
    {
        ownership-percentage: uint,
        added-timestamp: uint
    }
)

;; Read-only functions

(define-read-only (get-ip-asset (ip-id uint))
    (map-get? intellectual-property { ip-id: ip-id })
)

(define-read-only (get-license (license-id uint))
    (map-get? licenses { license-id: license-id })
)

(define-read-only (get-marketplace-listing (ip-id uint))
    (map-get? marketplace-listings { ip-id: ip-id })
)

(define-read-only (get-access-rights (ip-id uint) (user principal))
    (map-get? ip-access-rights { ip-id: ip-id, user: user })
)

(define-read-only (get-co-owner-share (ip-id uint) (owner principal))
    (map-get? co-owners { ip-id: ip-id, owner: owner })
)

(define-read-only (is-ip-owner (ip-id uint) (user principal))
    (match (get-ip-asset ip-id)
        ip-data (is-eq (get current-owner ip-data) user)
        false
    )
)

(define-read-only (is-license-valid (license-id uint) (current-timestamp uint))
    (match (get-license license-id)
        license-data
            (and
                (get is-active license-data)
                (>= current-timestamp (get start-timestamp license-data))
                (<= current-timestamp (get end-timestamp license-data)))
        false
    )
)

(define-read-only (calculate-royalty-amount (ip-id uint) (sale-price uint))
    (match (get-ip-asset ip-id)
        ip-data
            (ok (/ (* sale-price (get royalty-percentage ip-data)) u100))
        err-not-found
    )
)

(define-read-only (get-total-royalties-paid (ip-id uint))
    (ok (default-to u0
        (get count (map-get? royalty-payment-count { ip-id: ip-id }))))
)

;; Private functions

(define-private (is-valid-royalty (percentage uint))
    (and (>= percentage u0) (<= percentage u100))
)

;; Public functions

;; Register new intellectual property
(define-public (register-ip
    (title (string-ascii 200))
    (description (string-ascii 1000))
    (ip-type uint)
    (creation-timestamp uint)
    (metadata-hash (buff 32))
    (royalty-percentage uint))
    (let
        (
            (new-ip-id (+ (var-get ip-counter) u1))
        )
        (asserts! (is-valid-royalty royalty-percentage) err-invalid-royalty)
        
        (map-set intellectual-property
            { ip-id: new-ip-id }
            {
                title: title,
                description: description,
                creator: tx-sender,
                ip-type: ip-type,
                creation-timestamp: creation-timestamp,
                metadata-hash: metadata-hash,
                royalty-percentage: royalty-percentage,
                is-transferable: true,
                current-owner: tx-sender
            }
        )
        
        ;; Grant full access rights to creator
        (map-set ip-access-rights
            { ip-id: new-ip-id, user: tx-sender }
            {
                can-view: true,
                can-modify: true,
                can-distribute: true,
                granted-timestamp: creation-timestamp,
                granted-by: tx-sender
            }
        )
        
        (var-set ip-counter new-ip-id)
        (ok new-ip-id)
    )
)

;; Create a license for IP usage
(define-public (create-license
    (ip-id uint)
    (licensee principal)
    (license-type (string-ascii 50))
    (start-timestamp uint)
    (duration uint)
    (price uint)
    (terms-hash (buff 32)))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
            (new-license-id (+ (var-get license-counter) u1))
            (end-timestamp (+ start-timestamp duration))
        )
        (asserts! (is-ip-owner ip-id tx-sender) err-unauthorized)
        (asserts! (> duration u0) err-invalid-duration)
        
        (map-set licenses
            { license-id: new-license-id }
            {
                ip-id: ip-id,
                licensee: licensee,
                licensor: tx-sender,
                license-type: license-type,
                start-timestamp: start-timestamp,
                end-timestamp: end-timestamp,
                price-paid: price,
                is-active: true,
                terms-hash: terms-hash
            }
        )
        
        ;; Grant view access to licensee
        (map-set ip-access-rights
            { ip-id: ip-id, user: licensee }
            {
                can-view: true,
                can-modify: false,
                can-distribute: false,
                granted-timestamp: start-timestamp,
                granted-by: tx-sender
            }
        )
        
        (var-set license-counter new-license-id)
        (ok new-license-id)
    )
)

;; Purchase a license with STX payment
(define-public (purchase-license
    (ip-id uint)
    (license-type (string-ascii 50))
    (start-timestamp uint)
    (duration uint)
    (terms-hash (buff 32)))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
            (listing (unwrap! (get-marketplace-listing ip-id) err-not-found))
            (price (get price listing))
            (owner (get current-owner ip-data))
            (royalty-amount (unwrap! (calculate-royalty-amount ip-id price) err-not-found))
            (owner-payment (- price royalty-amount))
            (new-license-id (+ (var-get license-counter) u1))
            (end-timestamp (+ start-timestamp duration))
        )
        (asserts! (get is-for-sale listing) err-not-for-sale)
        
        ;; Transfer payment to owner
        (unwrap! (stx-transfer? owner-payment tx-sender owner) err-transfer-failed)
        
        ;; Transfer royalty to creator
        (unwrap! (stx-transfer? royalty-amount tx-sender (get creator ip-data)) err-transfer-failed)
        
        ;; Create license
        (map-set licenses
            { license-id: new-license-id }
            {
                ip-id: ip-id,
                licensee: tx-sender,
                licensor: owner,
                license-type: license-type,
                start-timestamp: start-timestamp,
                end-timestamp: end-timestamp,
                price-paid: price,
                is-active: true,
                terms-hash: terms-hash
            }
        )
        
        ;; Record royalty payment
        (let
            (
                (payment-count (default-to u0 
                    (get count (map-get? royalty-payment-count { ip-id: ip-id }))))
                (new-payment-id (+ payment-count u1))
            )
            (map-set royalty-payments
                { ip-id: ip-id, payment-id: new-payment-id }
                {
                    payer: tx-sender,
                    amount: royalty-amount,
                    timestamp: start-timestamp,
                    purpose: "License purchase royalty"
                }
            )
            
            (map-set royalty-payment-count
                { ip-id: ip-id }
                { count: new-payment-id }
            )
        )
        
        ;; Grant access rights
        (map-set ip-access-rights
            { ip-id: ip-id, user: tx-sender }
            {
                can-view: true,
                can-modify: false,
                can-distribute: false,
                granted-timestamp: start-timestamp,
                granted-by: owner
            }
        )
        
        (var-set license-counter new-license-id)
        (ok new-license-id)
    )
)

;; List IP for sale on marketplace
(define-public (list-ip-for-sale (ip-id uint) (price uint) (current-timestamp uint))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
        )
        (asserts! (is-ip-owner ip-id tx-sender) err-unauthorized)
        (asserts! (> price u0) err-invalid-price)
        (asserts! (get is-transferable ip-data) err-unauthorized)
        
        (map-set marketplace-listings
            { ip-id: ip-id }
            {
                seller: tx-sender,
                price: price,
                is-for-sale: true,
                listed-timestamp: current-timestamp
            }
        )
        
        (ok true)
    )
)

;; Remove IP from marketplace
(define-public (unlist-ip-from-sale (ip-id uint))
    (let
        (
            (listing (unwrap! (get-marketplace-listing ip-id) err-not-found))
        )
        (asserts! (is-eq (get seller listing) tx-sender) err-unauthorized)
        
        (map-set marketplace-listings
            { ip-id: ip-id }
            (merge listing { is-for-sale: false })
        )
        
        (ok true)
    )
)

;; Transfer IP ownership
(define-public (transfer-ip-ownership (ip-id uint) (new-owner principal) (current-timestamp uint))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
        )
        (asserts! (is-ip-owner ip-id tx-sender) err-unauthorized)
        (asserts! (get is-transferable ip-data) err-unauthorized)
        
        (map-set intellectual-property
            { ip-id: ip-id }
            (merge ip-data { current-owner: new-owner })
        )
        
        ;; Grant full access to new owner
        (map-set ip-access-rights
            { ip-id: ip-id, user: new-owner }
            {
                can-view: true,
                can-modify: true,
                can-distribute: true,
                granted-timestamp: current-timestamp,
                granted-by: tx-sender
            }
        )
        
        (ok true)
    )
)

;; Purchase IP ownership from marketplace
(define-public (purchase-ip-ownership (ip-id uint))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
            (listing (unwrap! (get-marketplace-listing ip-id) err-not-found))
            (price (get price listing))
            (seller (get seller listing))
            (royalty-amount (unwrap! (calculate-royalty-amount ip-id price) err-not-found))
            (seller-payment (- price royalty-amount))
        )
        (asserts! (get is-for-sale listing) err-not-for-sale)
        (asserts! (get is-transferable ip-data) err-unauthorized)
        
        ;; Transfer payment to seller
        (unwrap! (stx-transfer? seller-payment tx-sender seller) err-transfer-failed)
        
        ;; Transfer royalty to original creator
        (unwrap! (stx-transfer? royalty-amount tx-sender (get creator ip-data)) err-transfer-failed)
        
        ;; Transfer ownership
        (map-set intellectual-property
            { ip-id: ip-id }
            (merge ip-data { current-owner: tx-sender })
        )
        
        ;; Remove from marketplace
        (map-set marketplace-listings
            { ip-id: ip-id }
            (merge listing { is-for-sale: false })
        )
        
        ;; Grant full access to new owner
        (map-set ip-access-rights
            { ip-id: ip-id, user: tx-sender }
            {
                can-view: true,
                can-modify: true,
                can-distribute: true,
                granted-timestamp: u0,
                granted-by: seller
            }
        )
        
        (ok true)
    )
)

;; Revoke a license
(define-public (revoke-license (license-id uint))
    (let
        (
            (license-data (unwrap! (get-license license-id) err-not-found))
        )
        (asserts! (is-eq (get licensor license-data) tx-sender) err-unauthorized)
        
        (map-set licenses
            { license-id: license-id }
            (merge license-data { is-active: false })
        )
        
        (ok true)
    )
)

;; Add co-owner to IP
(define-public (add-co-owner 
    (ip-id uint) 
    (co-owner principal) 
    (ownership-percentage uint)
    (current-timestamp uint))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
        )
        (asserts! (is-ip-owner ip-id tx-sender) err-unauthorized)
        (asserts! (<= ownership-percentage u100) err-invalid-royalty)
        
        (map-set co-owners
            { ip-id: ip-id, owner: co-owner }
            {
                ownership-percentage: ownership-percentage,
                added-timestamp: current-timestamp
            }
        )
        
        (ok true)
    )
)

;; Grant specific access rights
(define-public (grant-access-rights
    (ip-id uint)
    (user principal)
    (can-view bool)
    (can-modify bool)
    (can-distribute bool)
    (current-timestamp uint))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
        )
        (asserts! (is-ip-owner ip-id tx-sender) err-unauthorized)
        
        (map-set ip-access-rights
            { ip-id: ip-id, user: user }
            {
                can-view: can-view,
                can-modify: can-modify,
                can-distribute: can-distribute,
                granted-timestamp: current-timestamp,
                granted-by: tx-sender
            }
        )
        
        (ok true)
    )
)

;; Update IP metadata
(define-public (update-ip-metadata 
    (ip-id uint) 
    (new-description (string-ascii 1000))
    (new-metadata-hash (buff 32)))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
        )
        (asserts! (is-ip-owner ip-id tx-sender) err-unauthorized)
        
        (map-set intellectual-property
            { ip-id: ip-id }
            (merge ip-data 
                { 
                    description: new-description,
                    metadata-hash: new-metadata-hash
                })
        )
        
        (ok true)
    )
)

;; Record royalty payment manually
(define-public (record-royalty-payment
    (ip-id uint)
    (amount uint)
    (current-timestamp uint)
    (purpose (string-ascii 100)))
    (let
        (
            (ip-data (unwrap! (get-ip-asset ip-id) err-not-found))
            (payment-count (default-to u0 
                (get count (map-get? royalty-payment-count { ip-id: ip-id }))))
            (new-payment-id (+ payment-count u1))
        )
        ;; Transfer royalty to creator
        (unwrap! (stx-transfer? amount tx-sender (get creator ip-data)) err-transfer-failed)
        
        (map-set royalty-payments
            { ip-id: ip-id, payment-id: new-payment-id }
            {
                payer: tx-sender,
                amount: amount,
                timestamp: current-timestamp,
                purpose: purpose
            }
        )
        
        (map-set royalty-payment-count
            { ip-id: ip-id }
            { count: new-payment-id }
        )
        
        (ok new-payment-id)
    )
)
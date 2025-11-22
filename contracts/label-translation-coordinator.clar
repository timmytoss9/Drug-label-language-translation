;; Label Translation Coordinator Smart Contract
;; Manages medication label translations, verification, and patient comprehension improvement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-already-verified (err u105))
(define-constant err-not-verified (err u106))

;; Translation status constants
(define-constant status-pending u0)
(define-constant status-in-review u1)
(define-constant status-verified u2)
(define-constant status-rejected u3)
(define-constant status-active u4)
(define-constant status-archived u5)

;; Verification level constants
(define-constant verification-translator u0)
(define-constant verification-medical u1)
(define-constant verification-pharmacist u2)
(define-constant verification-final u3)

;; Data Variables
(define-data-var medication-nonce uint u0)
(define-data-var translation-nonce uint u0)
(define-data-var verification-nonce uint u0)
(define-data-var language-preference-nonce uint u0)
(define-data-var error-report-nonce uint u0)

;; Data Maps

;; Medication Labels (base/original)
(define-map medications
  { medication-id: uint }
  {
    medication-name: (string-ascii 100),
    generic-name: (string-ascii 100),
    base-language: (string-ascii 20),
    dosage-info: (string-ascii 200),
    administration: (string-ascii 200),
    warnings: (string-ascii 300),
    side-effects: (string-ascii 300),
    created-by: principal,
    created-at: uint,
    is-active: bool
  }
)

;; Translation Records
(define-map translations
  { translation-id: uint }
  {
    medication-id: uint,
    target-language: (string-ascii 20),
    translated-name: (string-ascii 100),
    translated-dosage: (string-ascii 200),
    translated-administration: (string-ascii 200),
    translated-warnings: (string-ascii 300),
    translated-side-effects: (string-ascii 300),
    translator: principal,
    status: uint,
    created-at: uint,
    updated-at: uint,
    version: uint
  }
)

;; Verification Records
(define-map verifications
  { verification-id: uint }
  {
    translation-id: uint,
    verifier: principal,
    verification-level: uint,
    is-approved: bool,
    notes: (string-ascii 300),
    verified-at: uint
  }
)

;; Language Preferences
(define-map language-preferences
  { preference-id: uint }
  {
    community-identifier: (string-ascii 100),
    primary-language: (string-ascii 20),
    secondary-languages: (string-ascii 100),
    usage-count: uint,
    priority-level: uint,
    recorded-by: principal,
    recorded-at: uint
  }
)

;; Error Reports
(define-map error-reports
  { report-id: uint }
  {
    translation-id: uint,
    reported-by: principal,
    error-type: (string-ascii 50),
    error-description: (string-ascii 300),
    reported-at: uint,
    is-resolved: bool,
    resolved-at: (optional uint)
  }
)

;; Medication-Translation Mapping
(define-map medication-translations
  { medication-id: uint, language: (string-ascii 20) }
  { translation-id: uint }
)

;; Translation Usage Statistics
(define-map translation-usage
  { translation-id: uint }
  { usage-count: uint, last-used: uint }
)

;; Verified Translators
(define-map verified-translators
  { translator: principal }
  { is-verified: bool, languages: (string-ascii 200), verified-at: uint }
)

;; Read-only functions

(define-read-only (get-medication (medication-id uint))
  (map-get? medications { medication-id: medication-id })
)

(define-read-only (get-translation (translation-id uint))
  (map-get? translations { translation-id: translation-id })
)

(define-read-only (get-verification (verification-id uint))
  (map-get? verifications { verification-id: verification-id })
)

(define-read-only (get-language-preference (preference-id uint))
  (map-get? language-preferences { preference-id: preference-id })
)

(define-read-only (get-error-report (report-id uint))
  (map-get? error-reports { report-id: report-id })
)

(define-read-only (get-medication-translation (medication-id uint) (language (string-ascii 20)))
  (map-get? medication-translations { medication-id: medication-id, language: language })
)

(define-read-only (get-translation-usage (translation-id uint))
  (default-to { usage-count: u0, last-used: u0 } 
    (map-get? translation-usage { translation-id: translation-id }))
)

(define-read-only (is-translator-verified (translator principal))
  (match (map-get? verified-translators { translator: translator })
    record (get is-verified record)
    false
  )
)

(define-read-only (is-translation-verified (translation-id uint))
  (match (get-translation translation-id)
    translation (is-eq (get status translation) status-verified)
    false
  )
)

(define-read-only (get-translation-by-medication-language (medication-id uint) (language (string-ascii 20)))
  (match (get-medication-translation medication-id language)
    mapping (get-translation (get translation-id mapping))
    none
  )
)

;; Public functions

;; Register new medication label
(define-public (register-medication
  (medication-name (string-ascii 100))
  (generic-name (string-ascii 100))
  (base-language (string-ascii 20))
  (dosage-info (string-ascii 200))
  (administration (string-ascii 200))
  (warnings (string-ascii 300))
  (side-effects (string-ascii 300))
  (created-at uint))
  (let
    (
      (medication-id (+ (var-get medication-nonce) u1))
    )
    (asserts! (> (len medication-name) u0) err-invalid-data)
    (asserts! (> (len base-language) u0) err-invalid-data)
    
    (map-set medications
      { medication-id: medication-id }
      {
        medication-name: medication-name,
        generic-name: generic-name,
        base-language: base-language,
        dosage-info: dosage-info,
        administration: administration,
        warnings: warnings,
        side-effects: side-effects,
        created-by: tx-sender,
        created-at: created-at,
        is-active: true
      }
    )
    
    (var-set medication-nonce medication-id)
    (ok medication-id)
  )
)

;; Register verified translator
(define-public (register-translator
  (translator principal)
  (languages (string-ascii 200))
  (verified-at uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len languages) u0) err-invalid-data)
    
    (map-set verified-translators
      { translator: translator }
      { is-verified: true, languages: languages, verified-at: verified-at }
    )
    (ok true)
  )
)

;; Submit translation
(define-public (submit-translation
  (medication-id uint)
  (target-language (string-ascii 20))
  (translated-name (string-ascii 100))
  (translated-dosage (string-ascii 200))
  (translated-administration (string-ascii 200))
  (translated-warnings (string-ascii 300))
  (translated-side-effects (string-ascii 300))
  (created-at uint))
  (let
    (
      (translation-id (+ (var-get translation-nonce) u1))
      (medication (unwrap! (get-medication medication-id) err-not-found))
    )
    (asserts! (is-translator-verified tx-sender) err-unauthorized)
    (asserts! (get is-active medication) err-invalid-status)
    (asserts! (> (len target-language) u0) err-invalid-data)
    (asserts! (> (len translated-name) u0) err-invalid-data)
    
    (map-set translations
      { translation-id: translation-id }
      {
        medication-id: medication-id,
        target-language: target-language,
        translated-name: translated-name,
        translated-dosage: translated-dosage,
        translated-administration: translated-administration,
        translated-warnings: translated-warnings,
        translated-side-effects: translated-side-effects,
        translator: tx-sender,
        status: status-pending,
        created-at: created-at,
        updated-at: created-at,
        version: u1
      }
    )
    
    (var-set translation-nonce translation-id)
    (ok translation-id)
  )
)

;; Submit verification
(define-public (submit-verification
  (translation-id uint)
  (verification-level uint)
  (is-approved bool)
  (notes (string-ascii 300))
  (verified-at uint))
  (let
    (
      (verification-id (+ (var-get verification-nonce) u1))
      (translation (unwrap! (get-translation translation-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-translator-verified tx-sender)) err-unauthorized)
    (asserts! (not (is-eq (get status translation) status-verified)) err-already-verified)
    
    (map-set verifications
      { verification-id: verification-id }
      {
        translation-id: translation-id,
        verifier: tx-sender,
        verification-level: verification-level,
        is-approved: is-approved,
        notes: notes,
        verified-at: verified-at
      }
    )
    
    ;; Update translation status
    (if is-approved
      (if (is-eq verification-level verification-final)
        (map-set translations
          { translation-id: translation-id }
          (merge translation { status: status-verified, updated-at: verified-at })
        )
        (map-set translations
          { translation-id: translation-id }
          (merge translation { status: status-in-review, updated-at: verified-at })
        )
      )
      (map-set translations
        { translation-id: translation-id }
        (merge translation { status: status-rejected, updated-at: verified-at })
      )
    )
    
    (var-set verification-nonce verification-id)
    (ok verification-id)
  )
)

;; Activate verified translation
(define-public (activate-translation (translation-id uint) (activation-date uint))
  (let
    (
      (translation (unwrap! (get-translation translation-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status translation) status-verified) err-not-verified)
    
    ;; Update translation status to active
    (map-set translations
      { translation-id: translation-id }
      (merge translation { status: status-active, updated-at: activation-date })
    )
    
    ;; Link translation to medication
    (map-set medication-translations
      { medication-id: (get medication-id translation), language: (get target-language translation) }
      { translation-id: translation-id }
    )
    
    (ok true)
  )
)

;; Record language preference
(define-public (record-language-preference
  (community-identifier (string-ascii 100))
  (primary-language (string-ascii 20))
  (secondary-languages (string-ascii 100))
  (priority-level uint)
  (recorded-at uint))
  (let
    (
      (preference-id (+ (var-get language-preference-nonce) u1))
    )
    (asserts! (> (len community-identifier) u0) err-invalid-data)
    (asserts! (> (len primary-language) u0) err-invalid-data)
    
    (map-set language-preferences
      { preference-id: preference-id }
      {
        community-identifier: community-identifier,
        primary-language: primary-language,
        secondary-languages: secondary-languages,
        usage-count: u0,
        priority-level: priority-level,
        recorded-by: tx-sender,
        recorded-at: recorded-at
      }
    )
    
    (var-set language-preference-nonce preference-id)
    (ok preference-id)
  )
)

;; Track translation usage
(define-public (track-translation-usage (translation-id uint) (used-at uint))
  (let
    (
      (translation (unwrap! (get-translation translation-id) err-not-found))
      (current-usage (get-translation-usage translation-id))
    )
    (asserts! (is-eq (get status translation) status-active) err-invalid-status)
    
    (map-set translation-usage
      { translation-id: translation-id }
      {
        usage-count: (+ (get usage-count current-usage) u1),
        last-used: used-at
      }
    )
    (ok true)
  )
)

;; Report translation error
(define-public (report-error
  (translation-id uint)
  (error-type (string-ascii 50))
  (error-description (string-ascii 300))
  (reported-at uint))
  (let
    (
      (report-id (+ (var-get error-report-nonce) u1))
      (translation (unwrap! (get-translation translation-id) err-not-found))
    )
    (asserts! (> (len error-type) u0) err-invalid-data)
    (asserts! (> (len error-description) u0) err-invalid-data)
    
    (map-set error-reports
      { report-id: report-id }
      {
        translation-id: translation-id,
        reported-by: tx-sender,
        error-type: error-type,
        error-description: error-description,
        reported-at: reported-at,
        is-resolved: false,
        resolved-at: none
      }
    )
    
    (var-set error-report-nonce report-id)
    (ok report-id)
  )
)

;; Resolve error report
(define-public (resolve-error-report (report-id uint) (resolved-at uint))
  (let
    (
      (report (unwrap! (get-error-report report-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get is-resolved report)) err-invalid-status)
    
    (map-set error-reports
      { report-id: report-id }
      (merge report { is-resolved: true, resolved-at: (some resolved-at) })
    )
    (ok true)
  )
)

;; Update translation (create new version)
(define-public (update-translation
  (translation-id uint)
  (translated-name (string-ascii 100))
  (translated-dosage (string-ascii 200))
  (translated-administration (string-ascii 200))
  (translated-warnings (string-ascii 300))
  (translated-side-effects (string-ascii 300))
  (updated-at uint))
  (let
    (
      (translation (unwrap! (get-translation translation-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get translator translation)) err-unauthorized)
    (asserts! (not (is-eq (get status translation) status-active)) err-invalid-status)
    
    (map-set translations
      { translation-id: translation-id }
      (merge translation {
        translated-name: translated-name,
        translated-dosage: translated-dosage,
        translated-administration: translated-administration,
        translated-warnings: translated-warnings,
        translated-side-effects: translated-side-effects,
        status: status-pending,
        updated-at: updated-at,
        version: (+ (get version translation) u1)
      })
    )
    (ok true)
  )
)

;; Archive translation
(define-public (archive-translation (translation-id uint) (archive-date uint))
  (let
    (
      (translation (unwrap! (get-translation translation-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set translations
      { translation-id: translation-id }
      (merge translation { status: status-archived, updated-at: archive-date })
    )
    (ok true)
  )
)

;; Deactivate medication
(define-public (deactivate-medication (medication-id uint))
  (let
    (
      (medication (unwrap! (get-medication medication-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set medications
      { medication-id: medication-id }
      (merge medication { is-active: false })
    )
    (ok true)
  )
)


;; title: label-translation-coordinator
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


# Nocap Guard — Background Monitoring Research and Safety Decision

**Date:** 2026-12-09  
**Status:** Research-backed design; native notification-listener integration is a separate gated implementation task.  
**Scope:** Android 15 target, offline-first operation, SMS/WhatsApp-style notifications, low-RAM devices, and prevention of destructive false positives.

## Executive decision

Do **not** poll the SMS database every 15 minutes, and do **not** automatically delete, move, suppress, or dismiss original messages.

The recommended first background-protection mode is an optional, user-enabled **Android NotificationListenerService**. It reacts when an eligible notification is posted, extracts only text that Android makes available in that notification, performs local assessment, and creates a Nocap-owned warning/review item. The source message and original source notification remain untouched.

This is a *shadow quarantine*: Nocap can organize suspicious events inside its own review queue, but it does not mutate the inbox or chat in Messages, WhatsApp, or another source application.

## 1. Android platform facts checked against primary documentation

### 1.1 Fifteen-minute WorkManager scheduling is not a real-time guarantee

Android's `PeriodicWorkRequest` has a 15-minute minimum interval. Android explicitly documents that periodic work may be delayed by Doze, battery optimizations, and unmet constraints. The interval is not a promise that a task will run exactly every 15 minutes.

Primary references:
- https://developer.android.com/reference/androidx/work/PeriodicWorkRequest
- https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work

**Decision:** Do not use recurring polling as the message-intake mechanism. Use event callbacks for new notifications. WorkManager may later be used for non-urgent housekeeping, such as pruning expired Nocap review records, but not for time-critical scanning.

### 1.2 Access to the SMS database requires an SMS-app role

Android's Telephony documentation states that only the user's selected default SMS app can write to the SMS Provider and receive the privileged `SMS_DELIVER` and `WAP_PUSH_DELIVER` broadcasts. Android's `RoleManager` exposes `ROLE_SMS`; the app must qualify for and be selected into that role.

Primary references:
- https://developer.android.com/reference/android/provider/Telephony
- https://developer.android.com/reference/android/app/role/RoleManager
- https://developer.android.com/reference/androidx/core/role/RoleManagerCompat

Google Play treats SMS permissions as sensitive/restricted. The app must be actively registered as the default SMS or eligible Assistant handler before requesting SMS permissions, and the permission use must be core to the app's permitted functionality.

Primary reference:
- https://support.google.com/googleplay/android-developer/answer/18265346

**Decision:** Do not make Nocap the default SMS handler in the first background-monitoring release. That would require a full messaging application experience and a separate Play-policy review. A scam-awareness companion should not request unrestricted SMS permissions simply to avoid a user sharing a message.

### 1.3 NotificationListenerService is event-driven, but sees notification content only

Android's `NotificationListenerService` receives system callbacks when notifications are posted, removed, or re-ranked. It is declared with `BIND_NOTIFICATION_LISTENER_SERVICE`; the user enables notification access in Android settings. Android documents platform limitations, including notification-listener unavailability on low-RAM devices running Android Q and below. That specific documented limitation does not describe Android 15, but OEM process management and user notification settings still require device testing.

Primary reference:
- https://developer.android.com/reference/android/service/notification/NotificationListenerService

A notification listener receives the notification payload exposed by Android. It is not a privileged API for reading an app's private chat database or full message history. It cannot guarantee access to message content when previews are hidden, notifications are disabled, or the sender/app truncates the text.

**Decision:** Offer notification monitoring as an opt-in feature, with a clear list of selected source apps and an explanation that coverage is limited to visible notification content. It must not be marketed as scanning every SMS or every WhatsApp message.

## 2. False-positive research and why deletion is unacceptable

Reaves, Blue, Tian, Traynor and Butler, *Detecting SMS Spam in the Age of Legitimate Bulk Messaging*, ACM WiSec 2016, studied approximately 386,000 messages from public SMS gateways over 14 months. When older spam classifiers were evaluated against legitimate bulk traffic, reported precision dropped from 94.1% to 23.8%; 8.1% of legitimate bulk messages in that experiment were misclassified. The paper specifically discusses account verification and 2FA messages and explains that legitimate messages can contain numbers, URLs and calls to action—features also common in spam.

Paper and DOI:
- https://cise.ufl.edu/~butler/pubs/wisec16.pdf
- https://doi.org/10.1145/2939918.2939937
- Alternative author page: https://bradreaves.net/publication/rbt+16/

**Interpretation limits:** This is a 2016 SMS-spam study, not a measurement of Nocap's future scam classifier, not an India-specific estimate, and not a prediction of Nocap's false-positive rate. It is strong evidence that legitimate transactional/bulk SMS can resemble unwanted or malicious traffic and that high benchmark scores on old datasets may fail under distribution shift.

This concern is especially relevant to bank alerts, OTPs, UPI/payment receipts, insurance premium or claim updates, government messages, utility bills, delivery updates, and service-account verification. Incorrectly hiding or deleting any of these can cause real user harm.

Research also supports a **reject/abstain option**: selective classifiers can decline to make a definitive prediction on uncertain samples, trading coverage for lower error among the samples they do classify. A 2023 JMLR paper reviews risk/coverage and reject-option strategies; 2025 research studies reject options with distribution-free error analysis.

References:
- https://www.jmlr.org/papers/volume24/21-0048/21-0048.pdf
- https://www.sciencedirect.com/science/article/pii/S2666827025000477
- https://proceedings.mlr.press/v162/fisch22a.html

**Decision:** Nocap must use at least three user-facing outcomes: high-risk warning, needs review/uncertain, and no strong indicators. The last state must never say "guaranteed safe." No destructive action follows a model label.

## 3. Statistical validation gates

A false-positive rate must be measured on independent, representative *legitimate* messages, with confidence intervals—not inferred from accuracy or an aggregate F1 score.

For zero observed false positives in (n) independent Bernoulli trials, the Rule of Three gives an approximate one-sided 95% upper bound of (3/n). Therefore, zero errors among 3,000 representative examples corresponds to an approximate upper bound of 0.1%, not proof that the true error rate is zero.

References:
- Tuyl, Gerlach & Mengersen (2009), *The Rule of Three, its Variants and Extensions*: https://doi.org/10.1111/j.1751-5823.2009.00078.x
- Ho et al. (2002), *Estimating With Confidence the Risk of Rare Adverse Events*: https://doi.org/10.1053/rapm.2002.30708

The calculation assumes an appropriate binomial sampling model. Correlated messages from the same sender/template/campaign and distribution shift weaken the interpretation. Evaluation therefore needs sender-, template-, source-, and time-separated cohorts, and results must be reported by category and language.

**Proposed quality gate before enabling high-risk automated alerts:**
- Separate legitimate cohorts for bank/payment alerts, OTP/authentication, insurance, government, utilities, healthcare, delivery/commerce, and personal messages.
- Include difficult benign examples containing URLs, amounts, short codes, urgency, and verification language.
- Include scam impersonation examples for the same domains; category detection must not whitelist a sender or text pattern as automatically safe.
- Select thresholds only on a validation set. Freeze the final test set until the operating point is chosen.
- Publish per-cohort false-positive counts and exact confidence bounds, plus precision, recall, abstention/coverage, and calibration.
- Until those cohorts and confidence bounds are adequate, every candidate remains a review item; no automated source-level action is allowed.

## 4. Product design: shadow quarantine, not message deletion

### Intake

1. User explicitly enables notification access in Android settings.
2. User chooses which apps Nocap may inspect. Selection is package-based and user-visible, not a hidden scan of every installed app.
3. A new eligible notification arrives and the service receives the notification event.
4. Nocap reads only the notification text Android exposes. Empty, redacted, hidden, truncated, or unsupported notifications are recorded as **not assessable**, not safe.
5. Lightweight local checks run first. The heavier model is invoked only after a valid classifier has passed its metadata, tokenizer, calibration, and device-performance gates.
6. A Nocap-owned warning/review record is created where justified. The source notification and original message remain untouched.

### Critical-message protection

Bank/payment, OTP/authentication, insurance, government, utilities, healthcare, and essential-service notifications receive a **preserve-source** guard. Suspicious content can still trigger a warning—the category is not a blanket allowlist—but Nocap must not hide, dismiss, move, or delete the underlying message.

Sender allowlists may be a user-controlled contextual feature later; they must never override strong fraud signals. Sender IDs and familiar-looking names are not sufficient proof of authenticity.

### Actions

- Allowed automatically: create/update a local Nocap threat card, show a Nocap warning, and add evidence labels that explain which signals fired.
- Allowed after user action: dismiss the Nocap threat card, mark it reviewed, or open the source application.
- Never allowed automatically: delete the SMS/chat, move it in the source app, clear the source notification, block a sender, call a number, click a link, or send a reply.
- Nocap's local review-queue record can be removed without changing the source message.

## 5. Memory, battery and privacy design

- No 15-minute polling loop for new messages.
- No always-running foreground service just to poll.
- Use the system-bound notification listener event path, then return promptly.
- Apply a cheap, bounded text/signal pass before considering ONNX inference.
- Load the classifier lazily only after the model is validated; do not load the benchmark feature extractor in the background.
- Avoid retaining full notification text by default. Keep raw content ephemeral in memory; persist only minimal local alert metadata and signal codes unless the user explicitly chooses to retain evidence.
- Never log notification text, tokens, OTPs, phone numbers, sender IDs, or model input.
- No network permission, cloud inference, analytics upload, or remote model calls in the monitoring path.
- Measure service/process PSS and peak memory, CPU time, battery impact, callback latency, missed notifications, and behavior after process death/reboot on low-end Android devices before advertising low-RAM operation.

**Device-validation constraint:** An event-driven design reduces unnecessary wakeups compared with polling, but it does not prove a specific RAM or battery figure. Actual measurement on representative devices is mandatory.

## 6. Delivery plan

1. **P0 inference/tokenizer gate:** ensure the current feature extractor cannot generate classifier verdicts; match the exact cased WordPiece tokenizer; verify tokenizer parity against Hugging Face.
2. **G1 notification intake:** add the opt-in native NotificationListenerService, source-app selection, access-status UI, and callback tests. It must initially run in observation-only mode.
3. **G2 local review queue:** add the Nocap-only shadow quarantine and preserve-source invariants.
4. **G3 validated model integration:** load only a trained, hash-matched, calibrated classifier. In low-confidence or unsupported cases, abstain.
5. **G4 shadow evaluation:** run on representative devices and message cohorts; measure false positives, missed events, PSS/RAM, CPU and battery. No source-level actions.
6. **Release gate:** privacy review, accessibility, permission disclosures, Play-policy review, OEM/device tests, and a transparent limitations statement.

The first background release should be an opt-in notification-protection companion, not a default SMS app. Full SMS-database integration can be reconsidered only if the product later becomes a full SMS handler and the permission/policy burden is accepted explicitly.

# Nocap-ai Project Charter

## Mission
Build a privacy-first Android application that helps people in India assess potentially fraudulent SMS and WhatsApp messages, including screenshots, with understandable Scam / Suspicious / Likely Safe guidance.

The application is decision support, not a guarantee that a message or sender is legitimate. It must help users pause and verify independently without collecting or transmitting their private messages.

## Intended users
Indian smartphone users, including people who need clear, accessible explanations and support for English, Hindi and Telugu. Low- and mid-range Android devices are a first-class constraint.

## Product invariants
1. **Local by default:** message text, screenshots, OCR output and inference remain on-device. Any exception requires explicit product approval, a documented privacy impact assessment and clear user consent.
2. **Offline operation:** core detection must work with network access disabled after installation and required assets are present.
3. **Honest verdicts:** Scam / Suspicious / Likely Safe output must be calibrated, explain uncertainty and never imply a guarantee.
4. **Safe guidance:** never ask users to share OTPs, UPI PINs, passwords, card data or recovery codes. Encourage verification through independently obtained official channels.
5. **Multilingual quality:** English, Hindi and Telugu support must be measured separately; a language label is not evidence of language competence.
6. **Accessible interaction:** clear hierarchy, readable text, accessible contrast, touch targets and explanations understandable to non-technical users.
7. **Resource-aware:** model, OCR and app must be viable on documented target devices; measure rather than estimate.
8. **Reproducible engineering:** builds, data processing, model generation and evaluations must be repeatable and versioned.

## Scope
- Android app and the architecture actually selected after repository reconciliation.
- Message entry/paste/share workflow.
- Scam risk analysis using a documented rules/model pipeline.
- English, Hindi and Telugu only when their quality is validated.
- Screenshot OCR only when integrated, tested and supported by packaged language assets.
- Offline behavior, privacy validation, performance measurement, release packaging and support documentation.

## Non-goals unless explicitly approved
- Cloud-based message analysis, telemetry or analytics.
- Automatic blocking, reporting, contacting banks/police or taking financial actions.
- Guaranteeing that a message is safe.
- Optional generative explanation models that compromise the core offline/resource budget.
- Claiming Play Store or production distribution without actual release evidence.

## Current repository reality
The repository has conflicting architecture narratives: README and architecture docs describe a TWA/PWA + ONNX Runtime Web design, while current Android code and CI are Flutter-oriented. Prior inspection also found a dependency-resolution failure for the declared `onnxruntime: ^0.5.0` package and simulation/estimation in parts of the evaluation and benchmark tooling. These are baseline observations to revalidate against current HEAD and fresh CI before acting—not permanent assumptions.

## Decision ownership
The engineer should decide implementation details when evidence and product invariants make the choice clear. Human approval is required for material changes to privacy, cloud processing, data collection/consent, public release, paid services, irreversible operations and claims that materially affect user trust.

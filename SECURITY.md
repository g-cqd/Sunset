# Security policy

Sunset is a native macOS terminal emulator, WebKit browser, document viewer, and credential vault. Treat every byte
coming from a terminal program, web page, browser extension, download, `.svault` backup, Markdown file, or update feed
as untrusted input.

## Reporting a vulnerability

Report vulnerabilities privately through [GitHub Security Advisories](https://github.com/g-cqd/Sunset/security/advisories/new) — never in
public issues or pull requests. Please include:

- The Sunset build number (`About Sunset` or `CFBundleVersion`) and variant (Sunset WebKit or System WebKit).
- Minimal reproduction steps, byte sequence, HTML/Markdown sample, or extension package.
- What an attacker gains (impact & violated boundary in `docs/design/0006-threat-model.md`).

### Scope

- Memory-safety faults, crashes, or denial-of-service hangs from untrusted input.
- Escapes from policy boundaries (clipboard, Kitty graphics / pasteboard image limits, hyperlink schemes, paste guard,
  download quarantine, profile isolation, share/notification origin checks, extension CRX3/XPI verification).
- Vault cryptographic weaknesses, credential leaks, or updater verification / rollback / freeze bypasses.

## Response targets (best-effort, solo maintainer)

This project is maintained by a single developer on a best-effort basis; the targets below are realistic guidelines
rather than contractual SLAs:

| Milestone | Best-effort target |
| --- | --- |
| Private acknowledgement | Within **7–14 days** |
| Initial triage & severity confirmation | Within **30 days** |
| Fix & advisory — **Critical** | Within **30 days** (sooner when actively exploited) |
| Fix & advisory — **High** | Within **60–90 days** |
| Fix — **Medium / Low** | Next scheduled release, as time permits |

Security fixes in released versions are published with a GitHub Security Advisory (and CVE identifier where applicable)
and named in the release notes.
## Supported versions & verification

Only the latest release line receives security updates (including automated Sunset WebKit security rebuilds under
ADR-0127). Every official release ships:

- Developer ID signature, Hardened Runtime, and Apple notarisation.
- Mandatory Ed25519-signed expiring `release-index.json` + `.sig` (ADR-0125).
- CycloneDX 1.5 SBOM (`Sunset-<version>.sbom.cdx.json`) and GitHub SLSA Build Provenance attestations
  (`gh attestation verify <asset> --owner g-cqd`).

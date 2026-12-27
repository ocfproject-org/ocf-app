# Held one-time Developer upload key transfer

This route requires a separately coordinated exact public-key request, a
four-hour issuance/expiry window, protected main review, and a dedicated
one-time flag enabling exact SHA dispatch. The public request is now prepared
for coordinated review; the actual credential-transfer workflow remains
disabled. No existing environment or secret has been changed.

- Source: existing `apple-internal-qa-autonomous`, ID 32217001899, main-only
  branch policy 72734280 and no admin bypass. Destination: existing
  `apple-mac-store-autonomous`, ID 32259777212, main-only policy 72797342 and
  no admin bypass. The source and destination environment checks and exact
  secret-name sets are required before local actions and independent readback.
- Only `APPLE_UPLOAD_KEY_ID`, `APPLE_UPLOAD_ISSUER_ID`, and `APPLE_UPLOAD_P8`
  are exposed to the hosted sealing step. Existing signing materials, iOS
  profile, and the independent App Manager listing key are excluded.
- The same reviewed sealed-box crypto used for the prior password transfer
  encrypts each source field to the destination environment's actual public
  key, then seals the exact bound ciphertext envelope to a fresh ephemeral
  local public key. The runner never logs a credential; the artifact contains
  exactly three double-encrypted fields.
- After exact root coordination, the local helper can prepare a public request
  using a private key retained at mode 0600 in a fresh 0700 subdirectory of the
  existing protected local signing directory. Do not publish this outer private
  key. The only public source update is the public request.
- Hosted dispatch first requires the exact protected main SHA, unexpired four-hour request and unique
  workflow lifetime (run attempt 1, no competing delivery flags), then checks
  both environment identities and branch protections. After terminal success
  the local helper independently checks actual run/job/ordered steps, artifact
  ZIP hash, exact reviewed request and destination public-key readback. It
  consumes the one-time journal before any PUT, opens only the outer encrypted
  envelope, and forwards the original GitHub-sealed inner ciphertext. Each
  destination name is read back after its PUT. Source is never written.
- After exact readback, retire only the transfer ciphertext artifact and owned
  ephemeral local key. Retire the one-time workflow flag. Never resume an
  ambiguous partial transfer automatically. The source must not be dispatched
  at the held request, and neither this transfer nor an accepted upload is
  proof of Apple processing, listing updates, or installability.

Apple Developer credentials remain separate from App Manager listing automation.
Actual provider read-only MAC_OS pending history is an independent prerequisite
for the upload workflow. Both scope errors cannot be treated as empty history.

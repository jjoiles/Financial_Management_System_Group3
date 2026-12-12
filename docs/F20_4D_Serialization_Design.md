# F20 4D Serialization Design (draft)

**Feature:** F20 Immutable Audit Logs (#20), companion stage 4D (hash compatibility) of `docs/F20_Event_Ordering_Design.md`
**Status:** Draft, pending owner review. Prepared 2026-12-04; revised 2026-12-04 after technical review (sections 3.4, 3.6, 3.7, 4, 5, 10, 13 and 15) and again after a second implementation (strict decoding: sections 3.4, 3.7, 3.8, 4, 13.1 and 13.5) and after a disposable PostgreSQL 17.12 check (sections 3.6, 3.7, 4 and 13.1), and after an independent review (sections 3.8, 5, 13.1, 13.2, 13.6 and 14). Revised again on 2026-12-05 to record the owner decisions approved that day (D-H11; the per-event serialization identifier direction; A-1 to A-3; DG-1 to DG-6; the reconstruction-based verification direction; the per-event previous-hash preservation decision; the P2 JSON serialization decisions P2-1 to P2-6; the verifier-independence clarifications V-1 to V-4; the verifier exact-representation contract RC-1 to RC-13; the verifier retrieval architecture VR-1 to VR-5; the FU13 protected-event column specification PE-1 to PE-5; the FU62 minimum protected-chain registry RG-1 to RG-7; the verifier access design VA-1 to VA-6; section 1), the clarification of D119(8) (section 2), the revised H-29 and H-37 inputs (section 13.6), the independent-review records and historical notes of sections 13.10 and 13.11, and related cross-references (sections 3.9, 7, 10, 11, 12 and 15.3); every item labelled **[Proposed]**, **[Open]** or **[Deferred]** keeps that status. Nothing in this document authorizes implementation, migrations, schema changes, triggers, hashing code or production activation.
**Inputs:** `docs/F20_Audit_Event_Inventory.md` (sections 8.1, 8.2 and 8.4), `docs/F20_Event_Ordering_Design.md` (sections 5, 6, 10, 12 and 13), base migration `supabase/migrations/20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:59-67` (`workflow_events`), `supabase/migrations/20261015140000_f6_automated_record_linking.sql:35-37` (actor foreign key).

## Labels

| Label | Meaning |
|---|---|
| **[Approved]** | Established by an existing owner decision (D-number or U-item) |
| **[Owner-approved 2026-12-04]** | One of decisions B1, B2, B3, B4, B5, B6, B8 or B9, the U3 activation direction, the P1/P2 scope boundary, the P1 primitive rules on U+0000 and negative DECIMAL scale, the P1 tag-immutability rule, the P1 signed `i16` DECIMAL scale representation, the P1 TIMESTAMP design, the P1 UUID validity rule, the P1 DECIMAL digit and canonical-form validation rules, the P1 structure, byte-order and length-prefix rules, the P1 primitive tag assignments and NULL/ABSENT semantics, the P1 UUID byte-order definition, the P1 INT64 payload encoding, the P1 DECIMAL payload encoding, the P1 TEXT payload definition, the P1 HASH32 payload definition, the P1 UUID payload definition, the P1 header and domain-identifier decisions D-H1 to D-H9, the P1 header-vector approval and verification gate D-H10, the P1 SHA-256 input decisions S-1 to S-10, or one of the items of this draft approved by the project owner on 2026-12-04 (the section 3.8 noncharacter rule, vector U-11 and the P3 layouts of sections 5 and 6.1; section 1) |
| **[Owner-approved 2026-12-05]** | The P1 expected-structure context decision D-H11 for decoder dispatch (sections 1 and 3.9), the per-event serialization identifier design direction, the per-event serialization identifier decisions A-1 to A-3, the downgrade-protection decisions DG-1 to DG-6, the reconstruction-based verification direction, the per-event previous-hash preservation decision, the P2 JSON serialization decisions P2-1 to P2-6, the verifier-independence clarifications V-1 to V-4, the verifier exact-representation contract RC-1 to RC-13, the verifier retrieval architecture VR-1 to VR-5, the FU13 protected-event column specification PE-1 to PE-5 the FU62 minimum protected-chain registry RG-1 to RG-7 and the verifier access design VA-1 to VA-6 (section 1), approved by the project owner on 2026-12-05 |
| **[Proposed]** | Recommended technical choice awaiting owner review. Not approved |
| **[Open]** | Unresolved owner decision or insufficient evidence |
| **[Deferred]** | Deliberately outside the 4D scope set by B1 |

All byte layouts, tag values, identifier strings, examples and test vectors in this document are **[Proposed]** unless a row says otherwise.

---

## 1. Purpose, scope and status

**[Owner-approved 2026-12-04] B1, option ii.** 4D covers:

1. request-event serialization;
2. the D27 first-chain baseline marker;
3. the common primitive encoding shared by every structure governed by D119, reusable by request events, investigation records, both marker types, checkpoint manifests and other D119 structures.

**[Deferred]** Full layouts of investigation records (FU55), the investigation-specific baseline marker (FU56), checkpoint manifests and batches (FU42), idempotency fingerprints (FU64, 4C), specification and governance records (FU65, FU66), the unified successor marker (FU38 for D131/D180) and the registry (FU62). Each must reuse section 3's primitives once they are approved.

*Cross-reference (S-4, owner-approved 2026-12-04):* reuse of section 3's primitives does not by itself require these deferred structures to adopt the section 3.10 hashing construction; each structure defines its hashing requirement in its own approved version under B6.

**Purpose.** One shared encoding standard, so that the database, the trusted process and any independent verifier produce identical bytes (D119(7)) and so that no structure defines its own divergent primitives.

**Status.** Draft. U3's gate, owner review of the section 5 and 6.1 layouts (P3), was met on 2026-12-04, and the owner then approved U3's direction the same day (see below); its implementation details remain open. U21b stays **[Open]** and is unrelated to 4D.

**Owner approvals within this draft (project owner, 2026-12-04).** The project owner approved exactly two items of this draft:

1. **Section 3.8, Unicode noncharacter rule:** Unicode noncharacters are permitted when encoded as well-formed UTF-8 under RFC 3629. The rule is defined by the byte-level RFC 3629 grammar, not by additional restrictions imposed by individual decoder libraries. Malformed UTF-8, overlong encodings, surrogate encodings, code points above U+10FFFF, and U+0000 remain rejected.
2. **Section 13.6, vector U-11:** the positive U+10FFFF (`f4 8f bf bf`) test vector, in its TEXT, JSON string and JSON object-key contexts, with its three SHA-256 values.

The disposable PostgreSQL 17.12 results cited for these items (section 13.1) are observations from a disposable environment, not proof of hosted parity; hosted, client-driver and PostgREST behaviour remain unverified. These approvals do **not** approve the 4D design as a whole, approve or authorize implementation, migrations, schema changes, triggers, serializer or hashing code, or production activation, or resolve any other open F20 decision. B1, B2, B6, B9 and every FU definition are unchanged, and every other item in this document keeps its existing label, including the **[Proposed]** 256-level nesting limit.

**Owner decision B3 (project owner, 2026-12-04).** B3 — Option A is approved. Event hashes shall be computed inside the trusted database-side append mechanism, after final event values, sequence position, and previous-hash linkage are known, and before the event transaction commits. Hash computation and event insertion shall occur within the same transaction. Independent verification shall remain separate from the database-generated hash.

This is a design decision on where hashes are computed. It does not authorize implementation, and the append mechanism, the SQL serializer, SHA-256 integration and the independent verifier are not implemented. It does not resolve B4, B5, B8, U3, U6, 4B or any other open item, and it changes no serialization rule, test vector, other owner decision or FU definition.

*Cross-reference (2026-12-05):* what "Independent verification shall remain separate from the database-generated hash" requires of a verifier was subsequently made explicit by V-1 to V-4 (section 1). B3's wording above is unchanged.

**Owner decision B4 (project owner, 2026-12-04).** B4 — SHA-256 event digests shall be stored as PostgreSQL `bytea`, containing exactly 32 raw bytes. If previous hashes are stored per event, they shall use the same representation. The chain head's last hash shall also use `bytea`. Non-NULL hash values shall be constrained to exactly 32 bytes. Lowercase hexadecimal shall be used only for external presentation and export, not as the stored representation.

Scope: this decision approves the storage representation only. It does not decide whether previous hashes must be physically stored on every event row; historical-row handling, backfilling or hash requirements for existing events; tombstone storage or verification requirements (FU5, FU6); or FU13's remaining questions beyond this representation. API and PostgREST representation of `bytea` and the hosted `bytea_output` setting remain unverified. It does not authorize implementation, schema changes, migrations or production activation; no hash column, chain head or constraint exists.

*Cross-reference (2026-12-05):* The question left open above, whether previous hashes must be physically stored on every event row, was subsequently decided by the per-event previous-hash preservation decision (below). B4's wording above is unchanged; historical-row handling, tombstone storage (FU5, FU6) and FU13's remaining questions remain open.

**Owner decision B5 (project owner, 2026-12-04).** B5 — The `workflow_events.actor_user_id` foreign key to `auth.users(id)` shall be removed. The `actor_user_id` column shall remain a UUID, and account deletion must not change historical event actor values. This follows the approved direction in D3 and D263(5). No actor name or email snapshots shall be added.

Basis: D3 (remove the foreign key; deleting an authentication account must not change historical events; no name or email snapshots) and D263(5) (the actor UUID is preserved when the account is deleted; audit history does not depend on an `auth.users` row). Existing NULL actor values are not rewritten (D203). The 4D v1 layout, the D20 integrity fields and the actor serialization rules (field 7, NULL only as section 5 and D235 allow) are unchanged. Still open: FU7 migration mechanics and migration ordering; privacy handling and exceptional-erasure requests involving retained UUIDs (D17); whether the trusted append mechanism performs insert-time actor-existence validation; hosted-state verification, including whether the existing constraint is present and whether historical actor values have already been nulled; and the separate `request_id ON DELETE CASCADE` historical-event deletion hazard (G2, G4), which B5 does not resolve. This is a design decision only: the foreign key has **not** been removed, no migration exists, and nothing is authorized for implementation.

**Owner decision B8 (project owner, 2026-12-04).** B8 — External checkpointing is required before production activation of the protected audit chain. The first external anchor must be created at or immediately after activation, consistent with the approved checkpoint requirements. Subsequent checkpoint outages are handled under D128(5), D138(6), and the existing verification-status rules. Events created after the latest checkpoint remain explicitly unanchored until a later checkpoint covers them. A request cannot be reported as `verified` until its first protected chain has been externally anchored, consistent with D39.

Basis: D4 (tamper detection combines per-request hash chains with external checkpoints) and D8 (against sufficiently privileged database actors, independent checkpoints are what make tampering detectable); the checkpoint requirements of D21 to D28 (independent, signed, batched checkpoints; per-request manifests of chain heads; the checkpoint-batch chain; initial anchoring; checkpoint-history reporting) and D138; D31 (the uncheckpointed tail is labelled as not yet anchored); D39 (`verified` only after external anchoring); and D42 (unavailable checkpoint evidence leads to `verification incomplete`). **Outage versus absence:** a checkpoint *outage* after activation is tolerated under the existing rules: alerts, pending evidence preserved and anchored later (D128(5), D138(6)), and `verification incomplete` where applicable (D42). The *absence* of checkpoint infrastructure at activation is not an outage and does not meet this decision. Scope: this approves the requirement only. It does not select a checkpoint provider, signing algorithm, key-management arrangement, storage service, schedule beyond the approved requirements (D23, D138(5)), or manifest or batch format; FU10, FU11, FU12, FU39, FU40 and FU42 remain open. No checkpointing, manifest, signing, external storage or independent verifier is implemented, and this decision does not authorize implementation, infrastructure provisioning, signing, storage, migrations or production activation.

**Owner approval P3 (project owner, 2026-12-04).** P3 — the request-event v1 layout (section 5) and the D27 first-chain marker v1 layout (section 6.1) are approved as written: for request events, the domain identifier `F20.request_event.v1`, the twelve positions and their order (`chain_id` at position 1, `operation_id` at position 6), the permitted tag for each position, and the presence and validation rules of section 5; for the D27 marker, the domain identifier `F20.request_baseline_marker.v1` followed by `request_id` only. Scope: the byte-level encodings these layouts use (sections 3 and 4, batches P1 and P2) remain **[Proposed]**, as do all test vectors except U-11. Section 6.2 is not part of this approval: whether the D27 marker is stored (FU38) and when it is materialized (U6) remain **[Open]**. U3 remains **[Open]**. This is design approval only; it does not authorize implementation, migrations, schema changes or production activation.

**Owner decision U3 (project owner, 2026-12-04).** U3 — option (a), implemented through option C: activate chain IDs, sequence positions, previous hashes and event hashes together; no newly protected production event may receive a sequence position without its event hash, and no interval of sequenced-but-unhashed protected events is permitted; chain structures and append functions may be deployed beforehand in an inert state; protected-chain behaviour is enabled through one coordinated production activation switch, with external checkpointing (B8) and all other required activation prerequisites ready. This is a design direction only: no chain, sequence, hash, append function, checkpoint infrastructure or activation mechanism is implemented, and nothing is authorized for implementation. U6 and FU38 (D27 marker materialization and storage) and FU70 (activation planning and prerequisite sequencing) remain open, and whether or when existing requests receive their first chain is not decided beyond what is already approved. The approved checkpoint, B5 and other activation prerequisites of section 14 are unchanged.

**Owner decision: P1/P2 scope boundary (project owner, 2026-12-04).** P1 (common primitive encodings) covers the common primitive byte-level encoding rules in section 3. P2 (JSON-specific rules) retains: the JSONB tag `0x30` and the JSON value tags `0x40`–`0x46`; JSON object-key ordering; duplicate JSON object-key rejection; and JSON nesting-depth restrictions, including the proposed 256-level limit. Approval of P1 therefore does not approve any P2-specific rule or the 256-level nesting limit. This decision sets batch scope only: it changes no encoding rule or test vector, and it does not approve P1 or P2. Both remain **[Proposed]** and individually subject to their remaining reviews and approvals.

*Cross-reference (2026-12-05):* The P2 rules defined by this boundary were subsequently owner-approved, to the extent stated, by P2-1 to P2-6 (below). This boundary decision is unchanged.

**Owner approval: P1 primitive rules on U+0000 and negative DECIMAL scale (project owner, 2026-12-04).** Two P1 rules are approved:

1. **U+0000 prohibition (primitive-wide).** U+0000 is prohibited in the applicable primitive string encodings: TEXT payloads, and the UTF-8 bytes of JSON strings and JSON object keys. This is a primitive-wide rule applying to every structure and version, not only a request-event v1 or D27 marker v1 layout restriction (section 3.8).
2. **Negative DECIMAL scale (default-deny).** A negative DECIMAL scale is invalid at the primitive level unless an approved structure version explicitly permits it; a structure that does not explicitly permit it must reject it. The signed `i16` scale representation, every payload encoding and every existing proposed vector are unchanged (section 3.6).

Scope: these approvals do not approve P1 as a whole; the rest of P1 remains **[Proposed]** and subject to its remaining review and approval. They do not approve P2 or any JSON-specific rule (canonicalization, key ordering, duplicate-key rejection, nesting depth or the 256-level limit), which remain **[Proposed]**; applying the U+0000 rule to JSON string and key bytes does not approve the rest of section 4. No test vector, other decision or FU definition changes, and nothing is authorized for implementation.

**Owner approval: P1 tag-immutability rule (project owner, 2026-12-04).** Once a tag's payload encoding and validation semantics are approved, those semantics are immutable. Any future change that alters the tag's meaning, the byte sequences it accepts, or its decoding behaviour must use a new tag rather than modifying the existing tag. Existing approved structures continue to use the original tag semantics. New tags must follow the approved B6 serialization-version governance process (section 11). Scope: this rule governs how approved tag semantics may change (section 3.3); it does not itself approve any tag's encoding or validation semantics, assign any new tag number, change any payload encoding or alter any test vector. The rest of P1, and all of P2, remain **[Proposed]** and subject to their remaining reviews and approvals; the rule applies to each tag's semantics, including the P2 JSON tags, only once those semantics are approved.

**Owner approval: P1 signed `i16` DECIMAL scale representation (project owner, 2026-12-04).** The DECIMAL scale remains a signed, big-endian `i16`. Negative scale remains default-deny under the separately approved primitive rule (above): an approved structure version may explicitly permit it, and no currently approved structure version does. Every existing payload definition and proposed test vector is preserved (section 3.6). Scope: this approves the scale field's representation only. The rest of the DECIMAL encoding (sign byte, digit representation and canonical-form rules), the rest of P1 and all of P2 remain **[Proposed]** and subject to their remaining reviews and approvals. No tag is assigned, no encoding or vector changes, and nothing is authorized for implementation.

**Owner approval: P1 TIMESTAMP design (project owner, 2026-12-04).** The TIMESTAMP primitive (section 3.7) is approved as follows:

1. **Representation:** a signed 64-bit integer (`i64`), big-endian, counting microseconds since the Unix epoch (`1970-01-01T00:00:00Z`).
2. **Accepted serialized range:** minimum −210,866,803,200,000,000 microseconds; maximum 9,223,372,036,854,775,807 microseconds.
3. **Type scope:** the primitive applies only to PostgreSQL `timestamptz`. It does not define encodings for `timestamp without time zone` or `date`.
4. **Exact arithmetic:** conversion between PostgreSQL's timestamp representation and Unix-epoch microseconds uses exact integer arithmetic. Floating-point epoch calculations and any precision loss are prohibited.
5. **Fail-closed validation:** PostgreSQL `infinity` and `-infinity` are rejected, and so are finite PostgreSQL timestamps outside the serializable range.

Scope: the existing payload representation, range values and test vectors are preserved unchanged. Vectors T-01 to T-06 (section 13.6) and P-12 to P-16 keep their existing verification status and remain **[Proposed]**; the hosted-parity and implementation checks recorded in sections 3.7 and 13.1 remain unperformed. The rest of P1 and all of P2 remain **[Proposed]** and subject to their remaining reviews and approvals. No tag is assigned, no other encoding rule changes, and nothing is authorized for implementation.

**Owner approval: P1 UUID validity rule (project owner, 2026-12-04).** The UUID primitive accepts any 16-byte value as a valid UUID representation. There is no UUID version-bit validation and no variant-bit validation; the nil UUID (all `00` bytes) and the all-`ff` UUID are valid. The serializer preserves the exact 16 bytes. This is a serialization rule only and does not change application-level UUID generation or validation policies. Scope: the UUID payload encoding (`0x10` + 16 bytes in RFC 4122 network order, section 3.5) and vector P-01 are unchanged and keep their existing status; the rest of P1 and all of P2 remain **[Proposed]** and subject to their remaining reviews and approvals. No tag is assigned, no vector changes, and nothing is authorized for implementation.

*Cross-reference:* The byte-order wording in this earlier record is superseded by the later 2026-12-04 owner approval of the P1 UUID byte-order definition. The UUID-validity decision itself is unchanged.

**Owner approval: P1 DECIMAL digit and canonical-form validation rules (project owner, 2026-12-04).** The following DECIMAL rules (section 3.6) are approved:

1. Digit bytes must be ASCII `0x30` through `0x39` only.
2. An empty digit string is invalid.
3. Leading zeros are invalid, except that zero is represented as exactly `0`.
4. Negative zero is invalid.
5. The sign byte must be exactly `0x00` (zero or positive) or `0x01` (negative).
6. The stored DECIMAL scale is preserved.
7. Negative scale remains default-deny under the separately approved rule; an approved structure version must explicitly permit it.

Scope: these rules approve DECIMAL validation and canonical representation only, not unrelated P1 or P2 rules. The DECIMAL payload structure (sign, signed `i16` scale, `u32`-prefixed digits), the signed `i16` scale representation and every test vector (bytes, digests and statuses, including P-04 to P-11, N-06, N-07 and N-08) are unchanged. The rest of P1 and all of P2 remain **[Proposed]** and subject to their remaining reviews and approvals. No tag is assigned and nothing is authorized for implementation.

**Owner approval: P1 tagged-field structure, byte order and length-prefix rules (project owner, 2026-12-04).** The following rules (sections 3.1, 3.2 and 3.4) are approved:

1. A serialized structure consists of a header followed by a fixed, version-defined sequence of fields.
2. Each field begins with a one-byte type tag. Field position identifies the field within the approved structure layout.
3. All multi-byte integers use big-endian encoding.
4. Variable-length payloads use a four-byte unsigned (`u32`) length prefix giving the payload's byte count, not its character count.
5. A decoder validates the field's tag against the tags permitted at that position before interpreting the payload.
6. Truncated payloads and trailing bytes are invalid. A length prefix that causes either condition, or causes subsequent structural or payload validation to fail, is rejected. A length mismatch is not a separate, independently observable validation condition.

Scope: existing tag values, payload definitions and test vectors are unchanged. This does not approve the P2 JSON tags (`0x30`, `0x40`–`0x46`) or any P2 rule, the tag-value assignments of section 3.3, the header's domain-identifier grammar (section 3.9) or the SHA-256 input rule (section 3.10). The rest of P1 and all of P2 remain **[Proposed]** and subject to their remaining reviews and approvals. Nothing is authorized for implementation.

**Owner approval: P1 primitive tag assignments and NULL/ABSENT semantics (project owner, 2026-12-04).** The following are approved (sections 3.3 and 3.4):

1. **Tag assignments:** `0x00` ABSENT; `0x01` NULL; `0x10` UUID; `0x11` INT64; `0x12` DECIMAL; `0x13` TIMESTAMP; `0x14` HASH32; `0x20` TEXT.
2. **ABSENT** means the field does not apply. **NULL** means the field applies but has no value.
3. NULL and ABSENT are valid only where the approved structure layout explicitly permits them.
4. ABSENT is invalid in fixed layouts, including request-event v1 and the D27 marker v1, whose presence rules were approved under P3.
5. Permission for NULL or ABSENT is never inferred from the existence of the primitive tags.

Scope: this approves the tag-to-type assignments and the NULL/ABSENT semantics only. The JSONB tag `0x30` and the JSON value tags `0x40`–`0x46` remain P2 and are not approved or changed. Existing payload definitions and test vectors are unchanged; the payload definitions not already approved (the UUID byte order, INT64, TEXT and HASH32 payloads, and the DECIMAL payload layout) keep their existing labels. The header grammar, the SHA-256 input rule, the rest of P1 and all of P2 remain **[Proposed]** and subject to their remaining reviews and approvals. No new tag is assigned, and nothing is authorized for implementation.

**Owner approval: P1 UUID byte-order definition (project owner, 2026-12-04).** The 16 UUID bytes are serialized in the order represented by the 32 hexadecimal digits of the canonical UUID text form (RFC 9562). This matches PostgreSQL `uuid_send` output. No mixed-endian field swapping is permitted. Scope: this approves the byte-order definition only. The UUID payload encoding as a whole (section 3.5) remains **[Proposed]** until its complete approval gate is met; the reference is updated from RFC 4122 to RFC 9562 without changing the byte order. No test vector is added or changed, the rest of P1 and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

**Owner approval: P1 INT64 payload encoding (project owner, 2026-12-04).** The INT64 payload encoding (section 3.5) is approved:

1. Tag `0x11` followed by exactly 8 payload bytes.
2. Signed 64-bit two's-complement representation, big-endian.
3. Full signed range: −2^63 through 2^63−1 (−9,223,372,036,854,775,808 through 9,223,372,036,854,775,807).
4. Exact integer arithmetic only; no floating-point conversion.
5. Values outside the range fail closed; they are never wrapped, truncated or silently coerced.
6. Structure-specific constraints remain separate; for example, the approved request-event v1 layout requires sequence numbers to be at least 1 (P3, section 5).

Scope: with its tag assignment already approved, the INT64 tag's payload encoding and validation semantics are now approved, so the tag-immutability rule (section 3.3) applies to it. No test vector is added or changed; P-02, P-03 and the sequence fields of V-E1 and V-E2 keep their existing **[Proposed]** status. The rest of P1 and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

**Owner approval: P1 DECIMAL payload encoding (project owner, 2026-12-04).** The complete DECIMAL payload encoding of section 3.6 is approved exactly as written:

1. Tag `0x12`.
2. One-byte sign: `0x00` for zero or positive, `0x01` for negative.
3. Two-byte signed, big-endian `i16` stored scale.
4. Four-byte unsigned, big-endian `u32` digit-byte length.
5. ASCII digits representing the unscaled absolute value.
6. The stored scale is preserved, including trailing zeros.
7. Negative scale remains default-deny unless an approved structure version explicitly permits it.
8. Non-canonical values and unsupported special values (`NaN`, `Infinity`, `-Infinity`) fail closed.

Scope: the complete `0x12` payload semantics are now owner-approved and subject to the tag-immutability rule (section 3.3); any change to them requires a new tag. This consolidates the earlier approvals of the signed `i16` scale, negative-scale default-deny and the digit and canonical-form validation rules, which are unchanged. Every vector, including P-04 to P-11, P-23 to P-29, N-04 to N-08 and N-14 to N-19, keeps its **[Proposed]** status; P-10 and P-11 remain illustrations only. Use of the DECIMAL payload inside JSON numbers (`0x43`) is part of P2 and is not approved by this decision. The rest of P1 and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

**Owner approval: P1 TEXT payload definition (project owner, 2026-12-04).** The complete TEXT payload definition of section 3.8 is approved:

1. Tag `0x20`.
2. Four-byte unsigned, big-endian `u32` byte-length prefix.
3. The exact stored UTF-8 bytes.
4. No Unicode normalization, trimming or case folding.
5. RFC 3629 well-formed UTF-8 validation.
6. The primitive-wide U+0000 prohibition.
7. Unicode noncharacters permitted when encoded as well-formed UTF-8.
8. Malformed or unrepresentable lengths fail closed.

Scope: the complete `0x20` payload semantics are now owner-approved and subject to the tag-immutability rule (section 3.3); any change requires a new tag. The earlier U+0000 and noncharacter approvals are preserved unchanged. The RFC 3629 rule is approved here for TEXT payloads; its application to JSON strings and JSON object keys is part of P2 and is not approved by this decision. Every vector remains **[Proposed]** except U-11, which was already owner-approved. The section 13.9 results are unchanged, including the finding that the existing scratch JavaScript implementation accepts U+0000 contrary to the approved rule. HASH32, the remaining P1 primitives, P1 as a batch and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

**Owner approval: P1 HASH32 payload definition (project owner, 2026-12-04).** The complete HASH32 payload definition of section 3.8 is approved:

1. Tag `0x14`.
2. Exactly 32 raw bytes.
3. No length prefix.
4. No hexadecimal text conversion.
5. All 32-byte patterns are valid.
6. Shorter or longer payloads fail closed.
7. The decoder must not reinterpret HASH32 bytes as TEXT.

Scope: the complete `0x14` payload semantics are now owner-approved and subject to the tag-immutability rule (section 3.3); any change requires a new tag. This is consistent with B4 (stored digests as `bytea` of exactly 32 bytes), which is unchanged. The section 13.9 results and every vector status are unchanged; all vectors except U-11 remain **[Proposed]**. The UUID payload as a whole, the header and its grammar (section 3.9), the SHA-256 input rule (section 3.10), P1 as a batch and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

**Owner approval: P1 UUID payload definition (project owner, 2026-12-04).** The complete UUID payload definition (section 3.5) is approved:

1. Tag `0x10`.
2. Exactly 16 raw payload bytes.
3. No length prefix.
4. Canonical UUID hexadecimal byte order, matching PostgreSQL `uuid_send`.
5. No mixed-endian field swapping.
6. UUIDs are never serialized as 36-character hyphenated text.
7. Every 16-byte pattern is valid, including nil and all-`ff`.
8. No version-bit or variant-bit validation.
9. All 16 bytes are preserved exactly.
10. Truncated UUID payloads fail closed.
11. Unexplained trailing bytes fail enclosing-structure validation; subsequent valid fields remain permitted.

Scope: the complete `0x10` payload semantics are now owner-approved and subject to the tag-immutability rule (section 3.3); any change requires a new tag. The earlier UUID validity and UUID byte-order approvals (above) are preserved unchanged as historical decisions. Proposed rejection vectors N-25 to N-27 were added (section 13.5); they and every existing vector except U-11 remain **[Proposed]**. The header and its grammar (section 3.9), the SHA-256 input rule (section 3.10), P1 as a batch and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

**Owner approval: P1 header and domain-identifier decisions D-H1 to D-H9 (project owner, 2026-12-04).** The following decisions on section 3.9 are approved:

1. **D-H1, character set and grammar.** The proposed ASCII character set and domain-identifier grammar. The prefix is exactly `F20`; after it, only lower-case ASCII letters, decimal digits, underscores and periods are permitted, according to the grammar. Upper-case letters are prohibited except for the initial `F`.
2. **D-H2, components.** Multiple dot-separated name components are permitted; any component consisting of `v` followed by one or more digits is prohibited.
3. **D-H3, versions.** Versions 1 through 999999999, with no `v0` and no leading zeros.
4. **D-H4, length.** An identifier is 8 to 128 bytes long.
5. **D-H5, Option A.** When the context establishes an expected structure type and the header identifies a different, otherwise approved structure type, the mismatch is an integrity incident. The wrong structure's payload is not parsed in that context.
6. **D-H6, reserved names.** Reservation does not confer approval. Unversioned reserved names are malformed; syntactically valid versioned reserved names remain unapproved until explicitly approved under B6.
7. **D-H7, cross-references.** Cross-references are added beside the P3-approved text of sections 5 and 6.1. The approved layout definitions and identifiers are not rewritten or changed.
8. **D-H8, dispatch.** The six-step dispatch sequence and its outcome distinctions. For unsupported versions, no byte after the header is interpreted and no layout-dependent check is performed; continued checks using separately stored data remain **[Open]** until their data sources and version-independent semantics are established. A header's structure name is compared with an expected context only when the context establishes an expected structure, and D-H5 applies.
9. **D-H9, encoders.** Encoders emit only approved identifiers whose layouts they implement; otherwise they fail closed.

Scope: the two P3-approved identifiers, `F20.request_event.v1` and `F20.request_baseline_marker.v1`, are unchanged and satisfy the approved grammar. D-H10 and the header vectors H-01 to H-30 (section 13.6) remain **[Proposed]**; N-10 receives a proposed byte representation and also remains **[Proposed]**; no vector is approved or independently verified. The approved-version list mechanism and its publication, location and anchoring (section 11; FU66, FU42) remain **[Proposed]** or **[Open]**. The SHA-256 input rule (section 3.10), P1 as a batch and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

*Historical status note:* This statement reflects the status when the D-H1–D-H9 record was written. D-H10 was subsequently approved as a vector approval and verification gate; the vectors themselves remain Proposed.

**Owner approval: D-H10, header-vector approval and verification gate (project owner, 2026-12-04).** D-H10 is approved with the following scope: H-01 through H-38 and N-10 remain **[Proposed]** until their byte representations, declared lengths, expected outcomes, and rule coverage have been mechanically checked and independently verified. Completion of those checks does not itself approve the vectors; explicit project-owner approval is still required.

Scope: D-H10 approves this gate only. It approves no vector: H-01 to H-38 and N-10 remain **[Proposed]**, and no vector is claimed as independently verified. D-H1 to D-H9, the section 3.9 dispatch and D-H5 are unchanged. The earlier statement in the D-H1 to D-H9 record that D-H10 remained **[Proposed]** was accurate when written. Nothing is authorized for implementation.

*Scope extension (project owner, 2026-12-04):* D-H10 as first recorded covered H-01 through H-30 and N-10. The project owner extended it the same day to cover H-01 through H-38 and N-10, adding H-31 to H-38 (section 13.6). The gate's requirements are unchanged: every covered vector remains **[Proposed]** until its byte representation, declared length, expected outcome and rule coverage have been mechanically checked and independently verified, and completion of those checks does not itself approve it; explicit project-owner approval is still required. No vector is approved by this extension.

**Owner approval: D-H11, expected-structure context for decoder dispatch (project owner, 2026-12-05).** D-H11 is approved exactly as written in section 3.9, including all nine items and the clarification that multiple approved versioned identifiers sharing one structure name do not make that expected structure name ambiguous. In summary: the decoder accepts an optional expected-structure input naming exactly one structure name, established independently of the bytes being decoded; chain verification must supply it wherever its verification position establishes an expected structure, and is responsible for detecting a missing required expectation; context-free decoding may omit it; and malformed, unapproved, ambiguous or missing-required expectations are caller or configuration errors that fail closed, are never reported as `verified`, and are reported separately from integrity findings and from `verification incomplete`.

Scope: D-H5 Option A, D-H8, D-H9 and the six-step dispatch are unchanged, and D-H5 is not assigned a numbered step. The following remain **[Open]**: the precedence between step 5 (verifier support) and the D-H5 comparison; the status name for caller or configuration errors and its relationship to the verification-status model; and which verification flows decode serialized bytes rather than re-serializing stored values, including whether D27 marker bytes are ever decoded (section 12; FU38). No vector is approved or changed: H-01 to H-38 and N-10 remain **[Proposed]**, and D-H10 is not fully satisfied (section 13.10). This is design approval only; nothing is authorized for implementation.

*Historical status note (2026-12-05):* The precedence between step 5 (verifier support) and the D-H5 comparison, recorded above as **[Open]**, was subsequently decided by DG-3 (below). The D-H11 decision and the rest of this scope statement are unchanged; the other items listed as **[Open]** remain open. The later reconstruction-based verification direction (2026-12-05, below) makes the stored structured values of a protected event the source for its hash verification; whether any flow decodes serialized bytes, including whether D27 marker bytes are ever decoded, remains **[Open]**.

**Owner approval: per-event serialization identifier design direction (project owner, 2026-12-05).** The project owner approved the following as the leading design direction for further specification:

1. Each protected event retains its complete, originally assigned serialization identifier.
2. Historical identifiers and their serialization implementations remain available indefinitely.
3. Verification uses the originally assigned identifier when reconstructing canonical bytes and comparing against the original stored hash.

This direction was referred to during review as "Approach A" for recording serialization versions. It is unrelated to approach A of `docs/F20_Event_Ordering_Design.md` (section 8.2) and to Option A of B3 and D-H5.

Scope: this records the approved design direction only. It does not approve whether serialized bytes or structured values are stored, and it does not approve the evaluated design option of storing structured values and reconstructing serialized bytes during verification instead of storing serialized bytes ("Option B"), which remains unapproved. It approves no database schema, column type, migration or implementation, and it does not resolve the remaining verification-flow questions (section 3.9, D-H11 item 8). The D119(8) clarification approved on 2026-12-05 (recorded with D119 in `docs/F20_Audit_Event_Inventory.md`, section 8.1) is unchanged. The details later approved under this direction are A-1 to A-3 (below).

*Historical status note (2026-12-05):* The statement above that the evaluated design option of reconstructing serialized bytes from stored structured values during verification ("Option B") remains unapproved was accurate when this record was written. Reconstruction-based verification was subsequently approved as a separate design direction on 2026-12-05 ("Owner approval: reconstruction-based verification direction", below). Whether serialized bytes are also persisted remains undecided, and this record is otherwise unchanged.

**Owner approval: per-event serialization identifier, A-1 to A-3 (project owner, 2026-12-05).** The following decisions are approved:

**A-1 — Storage location.** The complete serialization identifier originally assigned to each protected event shall be recorded as part of that protected event's own record, not in a separate per-event record or derived from chain-level transition information. It is subject to the same append-only, deletion and authorization protections as the rest of the protected event. This decision approves no column, data type, schema or migration (D119(12), FU13).

**A-2 — Atomic writing.** The trusted append mechanism shall record each protected event's serialization identifier in the same transaction in which it computes the event hash and inserts the event (B3, D132(5)). The recorded value shall be the exact identifier bytes the encoder used as the header of that event's SHA-256 input (S-1, D-H9). It shall not be derived from any separate version constant or configuration. The identifier shall never be written, updated or supplied after the event is inserted. If the encoder cannot emit an approved, implemented identifier, the operation fails closed and no event is written.

**A-3 — Exact representation.** The recorded serialization identifier shall preserve the exact bytes of the assigned identifier.

- Reading it shall return exactly those bytes.
- Grammar, length (D-H1 to D-H4) and approved-version lookup shall operate on those bytes.
- Comparison shall be exact and byte-for-byte, never collation-dependent.
- No padding, trimming, case folding, normalization or other transformation is permitted.
- A text representation is permitted only if it meets all of these requirements.

This decision selects no column type or schema.

Scope: A-1 to A-3 approve no schema, column, data type, migration or implementation; FU13 remains open for those matters. They do not approve whether serialized bytes or structured values are stored. The following remain **[Open]**: how dispatch steps 1 and 2 of D-H8 (tag and length) apply to a stored identifier rather than to serialized bytes; the verification outcome for a missing or malformed stored identifier; how protected events are distinguished from pre-protection rows; and whether a tombstone retains the event's identifier (FU5, FU6). D119, D119(9), B6, D-H1 to D-H11 and the D119(8) clarification are unchanged.

*Cross-reference (2026-12-05):* The later reconstruction-based verification direction (below) makes a protected event's stored structured values the source for verifying its hash; it does not decide whether serialized bytes are also persisted. A-1 to A-3 and this scope statement are unchanged.

*Cross-reference (2026-12-05):* the column name and type left open above under FU13 were subsequently approved by PE-1 to PE-5 (below): the identifier is stored in `serialization_identifier` (`bytea`), with its exact bytes preserved and its grammar and approved value validated by the verifier. A-1 to A-3 and this scope statement are unchanged. The other items listed above as **[Open]** remain open; for a missing or malformed stored identifier, PE-2 requires the verifier to fail closed, and the reported outcome beyond that remains open.

**Owner approval: downgrade protection, DG-1 to DG-6 (project owner, 2026-12-05).** The following decisions are approved:

**DG-1 — Authoritative verifier support.** The authoritative integrity verifier shall implement every approved serialization identifier for every structure within its verification scope. An approved identifier within its scope that the authoritative verifier does not implement is an operational defect and shall be alerted on. This does not change D119(9)'s classification of approved-but-unsupported identifiers.

**DG-2 — Approval, implementation, and emission order.** A newly approved serialization identifier shall not be emitted by any trusted writer until the authoritative verifier implements it. This adds to D-H9 and A-2 without changing them, and it does not change B6's approval requirements.

**DG-3 — D-H5 structure comparison.** Wherever the verification context establishes an expected structure, the D-H5 structure-name comparison shall be applied to an approved identifier before, and regardless of, the step-5 support determination. A mismatch is an integrity incident.

**DG-4 — Independent verifier reporting.** A verifier that does not implement an approved identifier shall report `verification incomplete` under D119(9). It shall give as its reason that the approved identifier is unsupported by that verifier. Its result shall not supersede or downgrade a finding of the authoritative verifier.

**DG-5 — Cross-check against protected verification records.** Verification shall compare each event's recorded serialization identifier with protected prior verification records (D139, D164). An event previously verified under a supported identifier that now carries a different identifier is an integrity incident. How verification records capture identifiers remains open (FU45, FU49).

**DG-6 — Checkpoint manifest commitment.** When FU42 defines the manifest format, the project owner will consider committing per-request serialization-identifier information in checkpoint manifests. This does not change D24 now.

Scope: the identity of the authoritative integrity verifier of DG-1, DG-2 and DG-4, and its verification scope, have not been designated and remain **[Open]**; how DG-4 applies when the verifier that lacks support is the authoritative verifier itself is not further specified. The alert mechanism, recipients and thresholds for DG-1 remain open under FU47. DG-3 decides the precedence between step 5 and the D-H5 comparison that D-H11 item 6 left open; the six numbered dispatch steps of D-H8 and the D-H5 classification are unchanged. DG-5 is approved, but how verification records capture identifiers remains open under FU45 and FU49, and its application to tombstoned events depends on FU5 and FU6. DG-6 approves no manifest content: D24 is unchanged and FU42 remains deferred. DG-2 does not define when a version is "adopted" under D119(8); that meaning remains **[Open]**. D119(9), B6, D-H8, D-H9, D-H11 and the D119(8) clarification are unchanged. No schema, migration, implementation or production-activation prerequisite is approved, and nothing is authorized for implementation.

**Owner approval: reconstruction-based verification direction (project owner, 2026-12-05).** The following design direction is approved: F20 verification shall reconstruct canonical serialized bytes from the protected event's stored structured values using that event's originally assigned serialization identifier. The reconstructed bytes shall be used to recompute the hash for comparison against the original stored hash. Persisted serialized bytes are not required as the verification source.

Scope: this approval is separate from, and later than, the per-event serialization identifier design direction and A-1 to A-3 (above). It approves reconstruction-based verification as a design direction: a protected event's hash is verified by reconstructing its canonical serialized bytes from its stored structured values under its originally assigned identifier (A-1 to A-3) and comparing the recomputed hash with the original stored hash, consistent with the D119(8) clarification, which is unchanged. It does not prohibit persisting serialized bytes; whether they are also persisted is not decided. It selects no database type, column definition, schema, migration, storage mechanism or implementation. It does not decide whether the previous hash is stored per event or derived (B4 scope), and it approves no list of values that must be preserved for reconstruction. The following are unchanged: P2 (JSONB serialization) and sections 7 and 12 remain **[Proposed]**; the verifier's read path and the stability of stored representations remain unverified; whether any flow decodes serialized bytes, including whether D27 marker bytes are ever decoded (D-H11 item 8; FU38), remains **[Open]**; H-29, H-37 and D-H10 keep their existing statuses. Nothing is authorized for implementation.

**Owner approval: per-event previous-hash preservation (project owner, 2026-12-05).** The following decision is approved:

The exact 32-byte `previous_hash` value used in each protected request event's canonical serialization shall be stored as part of that event's own protected structured values.

The trusted append mechanism shall obtain the value from the applicable chain registry head within the same transaction in which it allocates the sequence, computes the event hash, and inserts the event.

During verification, the stored value shall be used to reconstruct the event's canonical bytes, but shall not be trusted as proof of predecessor linkage. The verifier must independently compare it against the predecessor's retained event hash or, for the first event in a chain, the applicable marker hash.

A missing or malformed previous-hash value on a protected event shall fail closed.

This decision does not select a database column, storage type, schema, migration, or implementation. Tombstone retention requirements remain subject to FU5 and FU6.

Scope: this decides the per-event storage question that B4 left open (above). B4's existing representation rule for previous hashes stored per event is unchanged and applies on its own terms; this decision itself selects no column, storage type, schema, migration or implementation, and FU13 remains open. Storing the value and verifying predecessor linkage remain separate: the stored value is an input to reconstruction, while linkage is established only by the independent comparison described above (D132(3), D132(4)). The reported outcome for a missing or malformed stored previous-hash value, beyond failing closed, is not assigned. Successor-marker layout, how marker identifiers are recorded and the other FU38 and FU62 questions are not decided; tombstone retention remains open under FU5 and FU6. Sections 7, 10 and 12 remain **[Proposed]**. Nothing is authorized for implementation.

*Cross-reference (2026-12-05):* the stored previous hash is held in `previous_hash` (`bytea`), exactly 32 bytes when non-NULL, under PE-1 and PE-3 (below). This decision and its scope statement are unchanged; FU13's remaining items, including migration text, remain open.

*Cross-reference (2026-12-05):* the "applicable chain registry head" referred to above is the `head_hash` column of `request_event_chains` under RG-1 and RG-2 (below): the hash the next event stores as `previous_hash`, holding the baseline-marker hash at sequence zero. This decision is unchanged.

**Owner approval: P2 JSON serialization, P2-1 to P2-6 (project owner, 2026-12-05).** The following decisions are approved for request_event serialization version 1:

**P2-1 — Hashed metadata value**

Field 10 serializes the stored JSON value after storage normalization. The original JSON input text is not preserved or hashed. This is consistent with D119(5).

**P2-2 — JSON value tags and layouts**

Approve the existing JSON value tags and layouts in 4D §4:
- 0x30 for the metadata field;
- 0x40 null;
- 0x41 false;
- 0x42 true;
- 0x43 number;
- 0x44 string;
- 0x45 array;
- 0x46 object.

Approve the corresponding layouts exactly as currently specified.

**P2-3 — Object-key ordering**

Object keys shall be sorted by unsigned bytewise UTF-8 order, with shorter keys first when one is a common prefix. Decoders shall reject keys that are not in strictly ascending order, including duplicate keys.

**P2-4 — JSON strings and keys**

JSON strings and object keys shall use the approved TEXT byte rules:
- well-formed UTF-8 under RFC 3629;
- U+0000 prohibited;
- Unicode noncharacters permitted;
- no Unicode normalization;
- exact UTF-8 bytes used.

**P2-5 — JSON numbers**

JSON numbers shall use the approved DECIMAL payload, preserving stored scale.

Negative scale and negative zero are rejected. NaN and infinity are not valid JSON numbers.

**P2-6 — Nesting depth**

Approve the existing P2 depth definition and fixed maximum of 256 levels for version 1. Encoders shall fail closed when the limit is exceeded, and decoders shall reject structures exceeding it.

Scope: these six decisions approve the P2 rules of section 4 only to the extent stated above; nothing outside them is approved by this decision. Approved serialization rules remain distinct from storage, application and read-path requirements, which remain unresolved: FU13 remains open, and no database type, schema, column, migration or storage mechanism is approved; the verifier's exact numeric and JSON read path remains unresolved, and nothing here implies that conversion of JSON numbers to floating point (for example JavaScript numbers) is acceptable, because it would lose stored scale and precision; metadata allowlists, total-size limits, the policy on NaN-like strings and whether the top-level value must be an object remain open under FU69, F22 and D201 and D225. Approval of the J-, K- and D-vectors (section 13), and of the JSON-string and JSON-key contexts of U-01 to U-10, is not granted by this decision; those vectors remain **[Proposed]**, and U-11 keeps its existing owner-approved status. The P1/P2 scope boundary, the approved P1 primitive decisions (including U+0000, negative-scale default-deny and the DECIMAL and TEXT payload definitions), S-1 to S-10 and every other existing decision are unchanged, and no other serialization structure or hash specification is changed. Nothing is authorized for implementation.

*Cross-reference (2026-12-05):* the representation requirements for the verifier's exact numeric and JSON read path, left unresolved above, were subsequently approved by the verifier exact-representation contract RC-1 to RC-13 (below; in particular RC-9). The retrieval channel and architecture remain **[Open]** (V-2). The P2-1 to P2-6 record above is unchanged.

*Cross-reference (2026-12-05):* the retrieval channel and architecture referred to in the preceding note were subsequently selected by VR-1 to VR-5 (below). The P2-1 to P2-6 record and the preceding note are unchanged.

**Owner approval: verifier-independence clarifications, V-1 to V-4 (project owner, 2026-12-05).** The following clarifications are approved together:

**V-1 (verifier computation)**

Any verifier, including the authoritative integrity verifier, shall implement canonical serialization, SHA-256 hashing and chain-linkage comparison in its own implementation, separate from the trusted database-side append mechanism (B3). It shall not obtain canonical serialized bytes, event hashes or linkage conclusions from database-side serialization or hashing functions. This states explicitly what D119(7), B3 and the reconstruction-based verification direction already imply. It does not approve section 12.

**V-2 (retrieval)**

Whether a verifier may retrieve stored values through a database-side retrieval function, a direct query or another channel remains [Open]. Any channel used must return stored values in exact representations, without serialization, hashing, normalization or validation that the verifier relies on. The verifier validates every retrieved value itself.

**V-3 (basis of trust)**

Trust in retrieved values comes from hash recomputation, independent linkage checks and external checkpoints (D4, D8, D21, D152), not from the retrieval mechanism.

**V-4 (writer-side checks)**

The append mechanism's post-insert check or equivalent guarantee (section 7, [Proposed]) is part of trusted writing, not independent verification.

Scope: all four clarifications were approved together by the project owner on 2026-12-05. V-1 makes the verifier's independent computation requirement explicit. V-2 leaves the retrieval channel and architecture **[Open]**; it neither approves nor prohibits a database-side retrieval-only function, and the verifier must validate retrieved values itself. V-3 identifies the basis of trust without granting trust to the retrieval mechanism. V-4 distinguishes trusted writer-side checks from independent verification. Sections 7 and 12 remain **[Proposed]**. The authoritative verifier's identity and execution location remain **[Open]**, and FU13 remains open. No schema, storage type, retrieval architecture, database function, API, implementation or deployment decision is approved. B3, D119(7), the D119(8) clarification, the reconstruction-based verification direction, the per-event previous-hash preservation decision, DG-1 to DG-6 and every other existing approved decision are unchanged. Nothing is authorized for implementation.

*Cross-reference (2026-12-05):* the retrieval channel left **[Open]** by V-2 was subsequently selected by VR-1 to VR-5 (below): a direct PostgreSQL connection. V-1 to V-4 and this scope statement are unchanged.

**Owner approval: verifier exact-representation contract, RC-1 to RC-13 (project owner, 2026-12-05).** The following contract is approved. It defines what the authoritative integrity verifier must receive from any retrieval channel before it validates every retrieved value itself (V-2) and reconstructs canonical bytes for `F20.request_event.v1`. The rules apply independently of the retrieval technology. RC-4, RC-7, RC-8 and RC-9 are recorded with the refinements approved as part of this same approval.

**RC-1 — Inputs only.** Per protected request event, the verifier receives the recorded serialization identifier, the values of layout fields 1–11 and the stored event hash. It never receives tags, length prefixes, counts, serialized bytes, hashes or linkage results computed by the database side (V-1).

**RC-2 — Explicit presence.** Each of these fields is explicitly present. SQL NULL is delivered distinctly from an omitted field, an empty string, JSON `null`, zero or an empty object. An omitted field, or a substituted default, is a contract violation, not a NULL.

**RC-3 — Identifier.** The identifier is delivered as its exact recorded bytes through a byte-transparent carrier (A-3). Malformed stored bytes reach the verifier unrepaired.

**RC-4 — UUIDs.** UUIDs are delivered either as exactly 16 bytes or as canonical 8-4-4-4-12 hexadecimal text.

- Upper-case and lower-case hexadecimal digits are both permitted.
- Text must have the canonical hyphen positions and is strictly decoded to the exact 16-byte logical UUID, in text order.
- Braces, URN prefixes, missing hyphens, mixed-endian GUID layouts, truncation, padding and lenient parsing are prohibited.
- No UUID version-bit or variant-bit validation is imposed.

**RC-5 — Integers.** Sequence is delivered as an exact integer and never passes through a type that cannot hold every signed 64-bit value exactly. Text is parsed with arbitrary precision.

**RC-6 — Text.** TEXT values are delivered as the exact stored UTF-8 bytes, or as a string obtained by fatal UTF-8 decoding of those bytes. Replacement, normalization, trimming and transcoding are prohibited.

**RC-7 — Timestamps.**

- Exact integer microseconds with an explicitly declared epoch are the preferred representation.
- A text alternative is permitted only if it preserves the entire approved timestamp range, has an explicit UTC offset and carries no more than six fractional-second digits.
- Parsing uses exact integer arithmetic.
- JavaScript `Date`, millisecond-only representations, floating-point conversion, implicit time-zone conversion and any precision loss are prohibited.
- A text parser must not silently restrict valid values to ordinary modern four-digit years; it must support the approved range or fail closed.
- Infinite timestamp values are delivered distinguishably and rejected.

**RC-8 — Hashes.**

- The stored previous hash and the stored event hash remain exactly 32 raw bytes, consistent with B4.
- A retrieval channel may carry those bytes using a strictly specified, lossless transport encoding, provided the verifier strictly decodes it to exactly 32 bytes.
- A transport encoding is not the stored representation and does not authorize storing hashes as hexadecimal text.
- Whitespace, missing or extra digits, malformed prefixes, lenient decoding, truncation, padding and any ambiguous encoding are rejected.
- This explicitly permits a strictly decoded transport representation, such as PostgreSQL's `bytea` hexadecimal output, if its format is confirmed and validated. No particular hosted configuration is assumed.

**RC-9 — Metadata.** Metadata is delivered as the stored JSONB value: every number keeps its sign, digits and stored scale, strings and keys keep their exact UTF-8 bytes, array order is kept, and JSON `null` stays distinct from an absent key.

- The verifier preserves the exact stored sign, digits and scale of every JSON number. No conversion through JavaScript `number`, IEEE-754 floating point or any other lossy numeric representation is permitted.
- Exponent notation in a retrieval carrier is not automatically rejected if the verifier can recover the exact stored numeric value, including its original stored scale, without guessing or normalizing. If exact recovery is not possible, the verifier rejects the value and fails closed.
- Negative zero, negative scale, NaN and infinity remain rejected under P2-5.
- If JSON text is the carrier, numbers are parsed without loss, escapes are decoded strictly, duplicate keys are rejected rather than collapsed, and depth beyond 256 is detected as a P2-6 violation.
- Key order as delivered is irrelevant. The verifier applies P2-3 itself.
- This rule changes no approved JSON encoding rule and does not authorize changing stored values.

**RC-10 — No intermediate processing.** The channel does not filter by identifier or version, de-duplicate, repair, validate on the verifier's behalf or reorder in a way the verifier relies on. The verifier orders by received sequence and independently checks chain linkage.

**RC-11 — Excluded values.** Values outside the approved layout never enter the hash input (S-1).

**RC-12 — Fail closed.** A contract violation fails closed and is never reported as `verified`. Its status name and its relationship to the verification-status model remain **[Open]**.

**RC-13 — Context is separate.** The expected structure name, request identity and chain identity come from the verification context or trusted sources, never from the retrieved row (D-H11 item 2, DG-3). Any structure name or version supplied by the channel is ignored. The identifier's own bytes are parsed.

Scope: RC-1 to RC-13 were approved together by the project owner on 2026-12-05, and the refinements to RC-4, RC-7, RC-8 and RC-9 are part of this same approval. The contract specifies representation requirements independently of retrieval technology. No retrieval channel or architecture is selected; the channel remains **[Open]** under V-2. No database schema, column type, storage mechanism, database function, API or implementation is approved, and FU13 remains open. Whether serialized bytes are additionally persisted is not decided. The authoritative verifier's identity, verification scope and execution location remain **[Open]**. D27 marker reconstruction and storage (FU38), tombstone retention (FU5, FU6), successor-chain questions (FU38, FU62) and how protected events are distinguished from pre-protection rows remain open, as do metadata total-size limits and whether the top-level value must be an object (FU69). Sections 7 and 12 remain **[Proposed]**. No existing approved decision is changed; in particular, B4, A-1 to A-3, the P1 decisions, P2-1 to P2-6, P3, S-1 to S-10, V-1 to V-4, D-H1 to D-H11, DG-1 to DG-6 and the reconstruction-based verification direction are unchanged. Nothing is authorized for implementation.

*Cross-reference (2026-12-05):* the retrieval channel and architecture that this scope statement leaves **[Open]** under V-2 were subsequently selected by the verifier retrieval architecture decision VR-1 to VR-5 (below). RC-1 to RC-13 and this scope statement are unchanged.

**Owner approval: verifier retrieval architecture, VR-1 to VR-5 (project owner, 2026-12-05).** The following decision is approved: the authoritative integrity verifier retrieves protected-event values through a direct PostgreSQL connection, using a process separate from the application and the trusted append mechanism. This was "Approach B" in the retrieval-architecture review; that label is unrelated to Option B of the per-event serialization identifier record, to Option A of B3 and D-H5, and to the approaches of `docs/F20_Event_Ordering_Design.md`.

**VR-1 — Trust boundary.**

- The retrieval channel returns stored values only.
- Serialization, hashing, validation and chain-linkage checks remain independently implemented by the verifier.
- The verifier does not rely on database-generated serialized bytes, hashes or linkage conclusions.
- Trust comes from independent recomputation, linkage verification and external checkpoints, consistent with V-1 to V-4 and RC-1 to RC-13.

**VR-2 — Access.**

- The verifier uses a dedicated database role.
- The role has only the necessary `SELECT` privileges and no write privileges.
- RLS remains enabled. A verifier-specific read policy must allow access to every protected row required for verification.
- The verifier never uses `postgres`, `service_role`, migration credentials or application credentials.

**VR-3 — Snapshot consistency.** Each chain and its associated registry facts are read in one `REPEATABLE READ READ ONLY` transaction. Whether checkpoint comparison requires one snapshot across all chains is not decided.

**VR-4 — Representation.**

- Retrieved values satisfy RC-1 to RC-13.
- Transport preserves exact stored values using raw bytes or strictly specified lossless strings.
- The driver does not automatically convert values into lossy JavaScript numbers or dates.
- The verifier confirms that the client encoding is UTF-8.

**VR-5 — Proof before adoption.**

- The required disposable-database tests must pass before this architecture is adopted.
- Hosted feasibility is checked only with explicit project-owner authorization.
- Neither proof has been performed, and neither is recorded here as passed.

Scope: VR-1 to VR-5 were approved together by the project owner on 2026-12-05. They select the retrieval channel only, deciding the channel and architecture question that V-2 left **[Open]**; V-2's wording is unchanged. They approve no schema change, column type, migration, role or policy migration text, verifier implementation or hosted access, and nothing is authorized for implementation. The following remain **[Open]**:

- the exact verifier role name and creation mechanism;
- the exact RLS policy and grants;
- credential custody, rotation and network restrictions;
- direct connection versus a connection pooler;
- per-chain versus whole-run snapshot scope, including whether checkpoint comparison requires one snapshot across all chains;
- whether retrieved inputs are retained as verification evidence;
- the verifier's identity, language, execution location and operational ownership;
- the registry source (FU62);
- tombstone handling (FU5, FU6);
- the marker verification flow (FU38);
- the status name for RC-12 contract violations;
- audit logging of verifier reads;
- operational transaction-length limits.

FU13 remains open. Sections 7 and 12 remain **[Proposed]**. B3, B4, A-1 to A-3, P2-1 to P2-6, S-1 to S-10, V-1 to V-4, RC-1 to RC-13, D-H1 to D-H11, DG-1 to DG-6, the reconstruction-based verification direction, the per-event previous-hash preservation decision and every other existing approved decision are unchanged.

*Cross-reference (2026-12-05):* the verifier role name and creation mechanism and the RLS policy and grants, listed above as **[Open]**, were subsequently approved as a design decision by the verifier access design VA-1 to VA-6 (below). VR-1 to VR-5 and this scope statement are unchanged. Credential custody, rotation and network restrictions, direct connection versus a pooler, snapshot scope, retention of retrieved inputs, the verifier's identity, language, execution location and operational ownership, audit logging of verifier reads, transaction-length limits and the other items listed above remain **[Open]**. VR-2 and VR-5 are not complete.

**Owner approval: FU13 protected-event column specification, PE-1 to PE-5 (project owner, 2026-12-05).** The project owner approved the FU13 protected-event column specification for `workflow_events`, based on the FU13 proposal, with the following decisions. This is an owner-approved design decision, not implementation authorization.

**PE-1 — Column names and PostgreSQL types.**

| Column | PostgreSQL type | Request-event v1 position (section 5) |
|---|---|---|
| `chain_id` | `uuid` | field 1 |
| `chain_sequence` | `bigint` | field 2 (sequence) |
| `previous_hash` | `bytea` | field 3 |
| `event_hash` | `bytea` | the stored event hash; not a layout field |
| `serialization_identifier` | `bytea` | the header (position 0) |
| `operation_id` | `uuid` | field 6; already established by D306 |

**PE-2 — Historical versus protected rows.**

- A protected event is identified by `chain_id IS NOT NULL`.
- Historical pre-protection rows have all five protected columns NULL: `chain_id`, `chain_sequence`, `previous_hash`, `event_hash` and `serialization_identifier`.
- The all-or-none invariant for those five columns is approved: on any row they are either all NULL or all non-NULL.
- No separate protected-marker column is required at this time.
- The verifier must fail closed on partially populated or malformed protected records and independently check chain membership against trusted registry information.

**PE-3 — Constraints and invariants.**

- Non-NULL `previous_hash` and `event_hash` values are exactly 32 bytes. The database CHECK implementation remains a proposed implementation detail.
- `chain_sequence >= 1` for protected event rows.
- `(chain_id, chain_sequence)` is unique.
- Every protected event has a non-NULL `operation_id`.
- `operation_id` is not unique; it may be shared by events belonging to the same operation.
- `operation_id` is not required to be NULL on every unprotected row.
- Historical NULL `operation_id` values are preserved without backfilling.
- The exact original serialization identifier bytes are preserved, without normalization, trimming, case folding or collation-dependent comparison.

**PE-4 — Identifier validation.**

- `bytea` is the storage type for `serialization_identifier`.
- The verifier remains responsible for validating the identifier's grammar and approved value.
- The proposed 8–128 byte database length check is defense in depth, not a replacement for verifier validation.

**PE-5 — New events after protection activation.**

- The invariant that new events must be protected after activation is required.
- The proposed `NOT VALID` constraint (C2b in the FU13 proposal; the candidate of `docs/F20_Event_Ordering_Design.md`, U12), its exact implementation and its timing remain open under FU70 and U3.
- D194's independent detection of improperly unprotected new events remains open. The database constraint alone is not treated as resolving that question.

Scope: PE-1 to PE-5 were approved together by the project owner on 2026-12-05. They partly answer FU13 (column names, types, the protected-row identification rule and the stated invariants); FU13 remains open for everything else, including migration text. This is an owner-approved design decision, not implementation authorization: no migration is created or applied, and no database schema, role, grant, RLS policy, function or application code is changed. The following remain explicitly unresolved and outside this approval:

- the FU62 registry schema, chain-head representation, foreign key, routing reference and marker references;
- the verifier role, grants, RLS policy and relationship to FU50;
- the append-function implementation, `operation_id` propagation and immutability enforcement;
- whether serialized bytes are additionally persisted;
- tombstone behaviour under FU5 and FU6;
- migration text, ordering, execution and hosted deployment;
- the B5 actor foreign-key removal under FU7.

PE-3's `chain_sequence >= 1` applies to protected event rows; the final sequence 0 of a successor frozen before its first event (D129(11)) is a final-head representation under FU62, not an event row. PE-1 to PE-5 are consistent with, and do not change, D5, D129, D306, D311, B4, B9, P3, A-1 to A-3, the per-event previous-hash preservation decision, RC-1 to RC-13 and VR-1 to VR-5. FU13 and VR-5 are not complete.

*Cross-reference (2026-12-05):* the FU62 registry schema, chain-head representation and event-to-registry foreign key, listed above as unresolved, were subsequently approved as a design decision by RG-1 to RG-7 (below). PE-1 to PE-5 and this scope statement are unchanged; the routing reference, marker references and the other items listed above remain open.

*Cross-reference (2026-12-05):* the verifier role, grants, RLS policy and relationship to FU50, listed above as unresolved, were subsequently approved as a design decision by VA-1 to VA-6 (below). PE-1 to PE-5 and this scope statement are unchanged; FU50 itself remains open.

**Owner approval: FU62 minimum protected-chain registry, RG-1 to RG-7 (project owner, 2026-12-05).** The project owner approved the proposed minimum protected-chain registry design, including the seven-column registry, the head semantics and location, the chain states, request deletion behaviour, integrity requirements R1 to R7 and the lifecycle representations. This is an owner-approved design decision, not implementation authorization.

**RG-1 — Registry table and columns.** The registry table is `request_event_chains`:

| Column | PostgreSQL type | Nullability and meaning |
|---|---|---|
| `chain_id` | `uuid` | NOT NULL primary key; globally unique chain identity |
| `request_id` | `uuid` | NOT NULL; owning request |
| `predecessor_chain_id` | `uuid` | NULL only for a request's first chain; otherwise identifies its immediate predecessor |
| `chain_state` | `text` | NOT NULL; initially restricted to `active` or `frozen` (RG-3) |
| `baseline_marker_id` | `uuid` | NULL for the first chain; set for a successor chain |
| `head_sequence` | `bigint` | NOT NULL; nonnegative, with zero representing no events |
| `head_hash` | `bytea` | NOT NULL; exactly 32 bytes |

The registry's `chain_id` corresponds to `workflow_events.chain_id` approved under PE-1.

**RG-2 — Head semantics and location.**

- `head_hash` represents the hash that the next event must store as its `previous_hash`.
- At sequence zero, `head_hash` contains the applicable baseline-marker hash and is never NULL.
- Once events exist, `head_sequence` and `head_hash` represent the latest stored event's sequence and hash.
- The mutable head is kept on the `request_event_chains` registry row, not in a separate head table.
- The registry head is observed stored state, not an external verification checkpoint or proof of independent verification.

**RG-3 — Chain states.**

- `chain_state` is initially restricted to `active` and `frozen`.
- A frozen chain is permanently closed and cannot be extended, rewritten or reused.
- No additional states are introduced by this decision.

**RG-4 — Request deletion.** The registry's foreign key to `financial_requests(id)` uses `ON DELETE RESTRICT`. Deleting a request must not cascade into its protected chain registry or history.

**RG-5 — Integrity constraints and relationships.** The following design requirements are approved:

- **R1:** `UNIQUE (chain_id, request_id)`, to support the composite foreign-key relationships.
- **R2:** a composite self-referencing foreign key `(predecessor_chain_id, request_id)` to `(chain_id, request_id)`, ensuring a predecessor belongs to the same request.
- **R3:** `UNIQUE (predecessor_chain_id)`, allowing at most one immediate successor per chain.
- **R4:** a partial unique constraint on `request_id` where `predecessor_chain_id IS NULL`, allowing one first chain per request.
- **R5:** a partial unique constraint on `request_id` where `chain_state = 'active'`, allowing at most one active chain per request.
- **R6:** `predecessor_chain_id` and `baseline_marker_id` are NULL together, distinguishing a first chain from a successor chain.
- **R7:** a composite foreign key from `workflow_events (chain_id, request_id)` to `request_event_chains (chain_id, request_id)`, preventing an event from claiming a chain belonging to another request.

The constraint and index forms named above (unique constraints, partial unique indexes, composite foreign keys and a CHECK for R6) are the proposed implementation form of these approved integrity requirements; none is created or applied.

**RG-6 — Lifecycle representations.**

- **First chain before its first event:** `active`, no predecessor, no successor marker ID, `head_sequence = 0`, and `head_hash` equal to the D27 marker hash.
- **First chain with events:** `active` or `frozen`, with the head representing the latest stored event.
- **Successor before its first event:** `active`, with predecessor and unified successor-marker references, `head_sequence = 0`, and `head_hash` equal to its marker hash.
- **Successor frozen before its first event:** `frozen`, with `head_sequence = 0` and its marker hash retained as `head_hash`, consistent with D129(11).
- **Frozen chain with events:** `frozen`, with the head preserving the observed stored head at freeze.

The approved atomic transition requirements for freezing, successor creation, marker creation and the routing switch (D129(9), D150, D181) are preserved. No additional lifecycle mechanism is decided by this record.

**RG-7 — Verification requirements and qualifications.**

- The verifier reads the relevant registry lineage and protected events in one `REPEATABLE READ READ ONLY` transaction under VR-3.
- The verifier independently checks chain membership, request ownership, sequence continuity, head consistency, previous-hash relationships and lineage consistency.
- Under RC-13, expected request and chain identity come from trusted verification context and registry information, not solely from the event row or the routing pointer.
- The registry head is not equivalent to an independently verified or externally anchored checkpoint.
- The registry's own integrity-protection mechanism remains unresolved under D152 and D172. Until it is designed and implemented, the real-schema proof must explicitly state this limitation.

Scope: RG-1 to RG-7 were approved together by the project owner on 2026-12-05. They partly answer FU62 (registry table, columns, head representation, chain states, request-deletion behaviour, integrity requirements R1 to R7 and lifecycle representations); FU62 remains open for everything else. This is an owner-approved design decision, not implementation authorization: no migration is created or applied; no registry table, constraint, index or foreign key is created; `workflow_events` and `financial_requests` are unchanged; no role, grant or RLS policy is changed; and no append, transition or retrieval function or verifier code is implemented. The following remain explicitly unresolved and outside this approval:

- registry integrity protection, serialization and checkpoint representation (D152, D172, FU42);
- the routing-reference column and type on `financial_requests`;
- lazy versus eager first-chain creation and when the routing reference is set (U6);
- marker storage and the unified successor-marker schema (FU38);
- tombstones (FU5, FU6);
- additional chain states beyond `active` and `frozen`;
- object names and privileges (U13);
- the verifier role, grants and RLS policies (VR-2);
- migration text, ordering and execution authorization;
- immutability enforcement (FU70);
- hosted infrastructure and hosted verification.

RG-2's head is the observed stored head; the last independently verified checkpoint head and which head manifests carry remain D151 and FU42 evidence, not registry columns. For a first chain, `baseline_marker_id` is NULL because the D27 marker is deterministic and recomputed from `request_id`; if FU38 later decides that the D27 marker is stored with its own marker ID, RG-1 and R6 would need a separate owner decision. RG-1 to RG-7 are consistent with, and do not change, D129, D131, D150, D151, D152, D180, D181, B4, the per-event previous-hash preservation decision, PE-1 to PE-5, RC-1 to RC-13 and VR-1 to VR-5. FU62 and VR-5 are not complete.

*Cross-reference (2026-12-05):* the verifier role, grants and RLS policies (VR-2), listed above as unresolved, were subsequently approved as a design decision by VA-1 to VA-6 (below). RG-1 to RG-7 and this scope statement are unchanged; the D152 and D172 registry-protection limitation of RG-7 is unaffected.

**Owner approval: verifier access design, VA-1 to VA-6 (project owner, 2026-12-05).** The project owner approved the recommended verifier access design, which implements VR-2 for the PE-1 to PE-5 events table and the RG-1 to RG-7 registry. This is an owner-approved design decision, not implementation authorization.

**VA-1 — Two-role architecture.**

- `f20_chain_verifier` is a dedicated `NOLOGIN` privilege role. It holds only the permissions required for independent chain verification (VA-3, VA-4), and the verifier policies name it.
- `f20_chain_verifier_login` is a separate `LOGIN` connection identity. It is created and managed through the eventual credential-custody process, not by a migration.
- Membership: `GRANT f20_chain_verifier TO f20_chain_verifier_login WITH INHERIT TRUE, SET FALSE, ADMIN FALSE`. This is the login identity's only role membership.
- Neither role is a member of, or granted to, `anon`, `authenticated`, `service_role` or `authenticator`, in either direction.
- The verifier identity remains distinct from the FU50 trusted integrity process's writing identity (VA-6).
- Role attributes, as reviewed:
  - privilege role: `NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS NOINHERIT`;
  - login identity: `LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS`.
- **[Proposed]** details: a `CONNECTION LIMIT` and role-level settings on the login identity (`default_transaction_read_only = on`, `statement_timeout`, `idle_in_transaction_session_timeout`). Their values remain **[Open]**. `default_transaction_read_only` is defence in depth only, because a session can override it; table privileges and RLS are the controls.
- **[Proposed]** detail: the verifier refuses to run unless `current_user` is the login identity and `session_user = current_user`, and it records both in its evidence.

**VA-2 — H1: verifier visibility of all `workflow_events` rows.**

- The verifier can read every `workflow_events` row. This includes historical rows and rows that are partially populated, malformed or unexpectedly unprotected.
- Verifier visibility is not filtered on `chain_id`, the serialization identifier, protection status or any other event-column value. The verifier needs to see anomalous rows so that it can detect and report them, consistent with PE-2's fail-closed rule, PE-5 and D194.
- The verifier classifies each row itself. This decision does not change PE-2's rule that a protected event is identified by `chain_id IS NOT NULL`.

**VA-3 — Schema and table privileges.** The privilege role receives only:

- `USAGE` on schema `public`;
- table-level `SELECT` on `public.workflow_events`;
- table-level `SELECT` on `public.request_event_chains`.

As part of this access model, it receives no INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER or MAINTAIN privilege, no ownership, no CREATE on any schema or on the database, no EXECUTE grant, and no privilege on any other schema or table. The proposed policies call no functions, so no EXECUTE on `auth.uid()` or on the existing policy helper is needed. Database `CONNECT`, and the `TEMPORARY` privilege of VA-5, are currently inherited from `PUBLIC` and are not granted by this decision. Whether `CONNECT` is also granted explicitly to the login identity remains **[Open]**.

**VA-4 — Verifier-specific RLS policies.**

- Permissive `FOR SELECT` policies, `TO f20_chain_verifier`, `USING (true)`, on `public.workflow_events` and on `public.request_event_chains`.
- The registry policy permits reading every registry row needed for lineage verification, including `active` and `frozen` chains and full predecessor lineage.
- The policies are additive. The existing authenticated-user policy on `workflow_events` ("Authorized users can view permitted audit history", `supabase/migrations/20261115210000_f13_audit_policy_helper_fix.sql:13-19`), its helper and the existing grants are preserved unchanged. No existing application access control is replaced or weakened. RLS stays enabled (VR-2).
- **[Proposed]** policy names: `f20_chain_verifier_read_events` and `f20_chain_verifier_read_chains`. Final object names remain under U13.
- **Proof requirement:** the actual behaviour must be demonstrated in the later disposable real-schema proof. The SQL definitions alone are not proof that access works as intended. The proof must show at least:
  - that the policies reach `f20_chain_verifier_login` through the `INHERIT TRUE` membership;
  - that no membership involves `authenticator` or the API roles;
  - that no restrictive policy binds the verifier;
  - that every write is denied;
  - that the authenticated-user behaviour and API-role catalog state are unchanged;
  - that A7 is rerun against the real append, transition and context functions.

**VA-5 — Accepted `TEMPORARY` residual.**

- The owner accepts, as a documented residual risk of this design, the `TEMPORARY` privilege available to the verifier through `PUBLIC` (VR-5 phase 1 finding A9c: temporary tables can be created in a READ WRITE transaction; A9d: DML on an existing temporary table succeeds inside READ ONLY).
- `TEMPORARY` is not revoked from `PUBLIC`, and no global privilege change is made by this decision.
- Mitigation: verifier queries schema-qualify every protected relation, including `public.workflow_events` and `public.request_event_chains`. They never rely on unqualified relation names or on `search_path`, because `pg_temp` is searched first for relation names.
- Limits on temporary resource use remain **[Open]**.

**VA-6 — Separation from the FU50 identity.**

- The verifier read identity remains separate from the FU50 trusted integrity process's writing identity. The verifier gains no write privilege, and the writing identity gains no read privilege from this decision.
- If a deployment co-hosts both functions in one process, they still use separate database identities and connections with distinct privileges.
- FU50's open decisions on hosting, deployment, credential custody and write permissions are not resolved here.

Scope: VA-1 to VA-6 were approved together by the project owner on 2026-12-05. They decide, as design only, the VR-2 items left open by the VR-1 to VR-5 scope statement: the verifier role name and creation mechanism, and the RLS policy and grants. This is an owner-approved design decision, not implementation authorization. No migration, production DDL, disposable-database DDL, role creation, grant, policy creation, verifier code or application implementation is authorized. The proof-only DDL authorization requested in the reviewed proposal (creating the PE-1 columns, `request_event_chains`, R1 to R7 and the VA roles, grants and policies in a disposable container) is **not granted**. The following remain explicitly unresolved:

- credential creation, custody, rotation and secret storage;
- hosted access and feasibility, connection mode (direct connection or pooler, and pooler mode), TLS, network restrictions, audit logging of verifier reads, resource and transaction limits, and verifier deployment location and ownership (FU50);
- the values of the proposed role-level settings and connection limit (VA-1);
- whether `CONNECT` is granted explicitly (VA-3);
- RLS enablement, API-role privileges (including privileges new tables receive through default ACLs) and final object names for `request_event_chains` (U13, FU62);
- the disposable real-schema proof, its fixture and its required assertions (VA-4, VR-5);
- the verifier's identity, language and verification scope, snapshot scope across chains (VR-3), retention of retrieved inputs, and the RC-12 status name.

Registry integrity is not established merely because the verifier can read the registry. The D152 and D172 registry-protection limitation of RG-7 is preserved, and the registry head remains observed stored state (RG-2). VA-1 to VA-6 are consistent with, and do not change, VR-1 to VR-5, V-1 to V-4, RC-1 to RC-13, PE-1 to PE-5, RG-1 to RG-7, D45, D152, D163 and D172. VR-2, FU50, VR-5 and F20 are not complete.

*Clarification (2026-12-05): A1-equivalent check in the future real-schema proof.* This note clarifies how the VA-4 proof requirement applies to the login identity and its role membership. It restates VA-1 as a proof obligation; it changes no approved decision, adds no role attribute and authorizes nothing.

- **Phase 1 A1 is historical evidence, not the acceptance criterion.** VR-5 phase 1 (`verification/f20_vr5/`) ran A1 against the TEST-ONLY standalone role `f20_vr5_verifier`, before VA-1 was approved. That A1 required the executing account to be `f20_vr5_verifier`, rejected the `INHERIT` role attribute and rejected membership in any role. Its results stand as evidence about that disposable fixture and are not withdrawn. Those standalone-role assertions are **not** the acceptance criteria for the two-role design of VA-1; applied unchanged to `f20_chain_verifier_login`, they would reject the membership VA-1 requires.
- **What the A1-equivalent check must show**, connected as the login identity:
  1. the executing identity is `f20_chain_verifier_login`;
  2. it has exactly one role membership, and that membership is in `f20_chain_verifier`;
  3. that membership has `INHERIT TRUE`, `SET FALSE` and `ADMIN FALSE`, read from the membership's own options rather than inferred from either role's attributes;
  4. neither `f20_chain_verifier_login` nor `f20_chain_verifier` has any membership or grant relationship with `anon`, `authenticated`, `service_role` or `authenticator`, in either direction, directly or through the other verifier role (VA-1);
  5. the `SELECT` privileges of VA-3 and the verifier policies of VA-4 take effect for the login identity through that inherited membership, as shown by the VA-4 proof requirement (reads succeed, writes are denied, no restrictive policy binds the verifier), not merely by the presence of the grant and policy definitions.
- **No login-role `INHERIT` attribute is assumed.** VA-1 approves the membership options, not a separate `INHERIT` or `NOINHERIT` attribute for `f20_chain_verifier_login`; the reviewed attribute list for the login identity names neither. The check must not require either value. Inheritance is established by item 3 and demonstrated by item 5.
- The privilege role's reviewed `NOINHERIT` attribute and the other VA-1 role attributes are unaffected. The **[Proposed]** `current_user`/`session_user` refusal rule of VA-1 keeps that status.

This clarification is documentation only. The proof-only and disposable-database DDL requested in the reviewed proposal remains **not granted**; no proof has been run under VA-1, and the phase 1 SQL is unchanged. VR-2, VR-5, FU50 and F20 are not complete.

**Owner approval: P1 SHA-256 input decisions S-1 to S-10 (project owner, 2026-12-04).** The following decisions on section 3.10 are approved:

1. **S-1, composition.** The SHA-256 input consists of the header followed by every field in the approved layout order. It includes every tag byte, every payload byte, and every payload-level length prefix or count. No field may be omitted, reordered, duplicated or replaced, and no additional bytes may be added.
2. **S-2, framing.** No outer length prefix, padding or terminator. Field-level prefixes and counts remain included.
3. **S-3, scope.** Section 3.10 applies to `F20.request_event.v1` and `F20.request_baseline_marker.v1` only. Future structures must explicitly define their hashing requirements in their own approved versions under B6.
4. **S-4, B1 interpretation.** B1's shared-primitive requirement does not automatically require deferred structures to adopt section 3.10's exact hashing construction. Each future structure version must explicitly define its hashing requirement and receive approval under B6.
5. **S-5, domain separation.** The header-first rule commits the structure identifier and version to each hash input. Different identifiers cannot produce identical inputs; tagged fields and length-prefixed variable payloads make inputs unambiguous within an identifier.
6. **S-6, digest cross-references.** SHA-256; exactly 32 raw bytes; PostgreSQL `bytea` storage of exactly 32 bytes; HASH32 encoding when embedded; lowercase hexadecimal only for external presentation and export.
7. **S-7, values hashed.** Values are used as stored after database normalization, consistent with D119(5) and D137(3). Section 7's mechanism for ensuring that hashed bytes match persisted values remains **[Proposed]**.
8. **S-8, standalone-field digests.** Digests computed over single field encodings are identified as not being structure hashes. No purpose is assigned to them beyond what the documentation establishes.
9. **S-9, tombstones.** Tombstoned events retain their original event hashes, which are never recalculated. Section 3.10 is not reapplied to tombstoned events. Separate tombstone serialization or hashing remains **[Open]** under FU5 and FU6.
10. **S-10, complete-structure vectors.** V-M1, V-E1 and V-E2 remain **[Proposed]**. Their digests depend on P2 JSONB serialization, and independent-authorship verification remains outstanding.

Scope: these decisions approve the section 3.10 hash-input rule for the two P3-approved structures only. The SHA-256 algorithm (D20, D119(10)), B4 and the HASH32 definition are existing approvals and are unchanged. Section 7 remains **[Proposed]**. Successor-marker, checkpoint, investigation and other deferred-structure hashing remains **[Deferred]**; tombstone serialization remains **[Open]** (FU5, FU6). No vector is approved or claimed as independently verified; U-11 keeps its existing owner-approved status. P1 as a batch and all of P2 remain **[Proposed]**, and nothing is authorized for implementation.

*Historical status note (2026-12-04):* Earlier records and status lines that describe the section 3.10 SHA-256 input rule as **[Proposed]** were accurate when written. S-1 to S-10 approved that rule on 2026-12-04 for the two P3-approved structures. P1 as a batch and P2 remain **[Proposed]**.

---

## 2. Approved requirements

| Requirement | Reference | Label |
|---|---|---|
| SHA-256 per new event; algorithm fixed; a change needs a separate decision | D20; D119(10) | [Approved] |
| Hash covers event ID, request ID, sequence number, operation ID, actor UUID, event type, message, metadata, creation timestamp, previous event hash, and `chain_id` | D20 as amended by D129(2) and B2 | [Approved]; `operation_id` [Owner-approved 2026-12-04] (B2) |
| Event hash commits to `operation_id`, from the first protected version | D310(2), D310(4) | [Approved] |
| Per-request, per-chain sequences starting at 1; no global chain; `created_at` is display only | D4; D19; D129(3) | [Approved] |
| Sequence allocation, hashing and insertion in one transaction under the parent-row lock, after an active-chain recheck; one trusted writing mechanism | D132(5); D150 | [Approved] |
| Predecessor linkage by previous hash; first-chain first event links to the D27 marker; successor first event links to its unified marker | D20; D27; D131(4); D180(5) | [Approved] |
| Consecutive sequence, correct predecessor, matching `chain_id`, approved version; violations are integrity incidents | D132(2)–(4) | [Approved] |
| Versioned, length-prefixed binary serialization; domain-separation identifier naming structure type and version | D119(1), (2); D137(1); D172(4) | [Approved] |
| Version identifier inside each hashed input; marker and record versions independent | D119(3) | [Approved] |
| UUID 16 raw bytes; UTC microsecond timestamps; consistent integers; exact decimals with significant scale, no floating point; text as stored UTF-8 bytes without normalization; distinct NULL and absent; previous hash as 32 raw bytes | D119(4) | [Approved] |
| Hash values as stored, after database normalization | D119(5); D137(3) | [Approved] |
| JSONB keys in deterministic order; array order preserved; NULL and absent distinct | D137(2) | [Approved]; exact key rule [Open] under FU8, proposed in section 4; exact key rule subsequently owner-approved 2026-12-05 (P2-3, section 1) |
| Marker serialization hashed with SHA-256; its 32-byte hash is the first record's predecessor | D119(6) | [Approved] |
| D27 marker: deterministic, request-specific, includes request ID and a fixed version identifier; not a hash of historical events | D27; D131(1) | [Approved] |
| Published test vectors (NULL, missing fields, nested objects, arrays, Unicode, decimals, timestamps) | D119(7); D137(4) | [Approved] |
| Versions supported indefinitely; existing records are never migrated to a newer serialization version, rewritten or modified, and original hashes are never replaced by newly calculated hashes. Temporary reconstruction of canonical bytes from stored values under the record's originally assigned version, and temporary recomputation of the hash solely for comparison against the original stored hash, are permitted for verification; a failed verification never triggers automatic re-serialization or hash replacement (owner clarification of D119(8), 2026-12-05, recorded with D119 in `docs/F20_Audit_Event_Inventory.md`, section 8.1) | D119(8), as clarified 2026-12-05; D137(5); D172(5), (6) | [Approved] |
| Unsupported approved version: `verification incomplete`; unapproved version: integrity incident | D119(9) | [Approved]; restated by B6 |
| New version needs explicit owner approval; permanently retained specification and test vectors; approved versions never silently modified | B6 | [Owner-approved 2026-12-04] |
| Every newly protected event has a valid non-NULL `operation_id`, including trusted administrative paths; otherwise fail closed; historical NULLs unchanged, no backfill or inference | B9; D301; D305; D306; D311 | [Owner-approved 2026-12-04] (B9); rest [Approved] |
| W3 `record_linked` events share the causing operation's identity | D312; D302 | [Approved] |
| Tombstones keep `chain_id`, sequence and original hash; never recalculated | D33; D146 | [Approved] |
| Requests without a newly protected event stay `pending initial verification`; excluded from manifests | D40; D41; D147 | [Approved] |
| Approach C approved only as the FU64-4B design basis | U1 | [Approved] (limited scope) |
| No schema, column, hash storage representation or computation location approved | D119(12); D172(7); D310(5) | [Approved] boundary |

**Subsequent owner decisions:** B3 (§1) separately approves database-side hash computation, and B4 (§1) separately approves `bytea` storage for SHA-256 digests. These later decisions do not change the scope of the original D-decisions summarized in this row. The later per-event serialization identifier decisions A-1 to A-3 (§1, owner-approved 2026-12-05) decide where each protected event's serialization identifier is recorded, how it is written and how it is represented; they approve no schema, column, data type or migration, and the D119(12) boundary in this table is unchanged.

*Cross-reference (2026-12-05):* PE-1 to PE-5 (§1) subsequently approved the protected-event column names and types on `workflow_events`, the protected-row identification rule and the stated invariants, as a design decision only. The D119(12), D172(7) and D310(5) boundary row in the table above is unchanged; no migration is approved.

---

## 3. Common primitive encoding

Applies to every D119 structure (B1). **[Proposed]** throughout, except items labelled otherwise. Batch P1, except the JSON-specific items that the owner-approved P1/P2 scope boundary (section 1) assigns to P2: tags `0x30` and `0x40`–`0x46` (section 3.3) and the JSON key-order, duplicate-key and nesting-depth clauses of section 3.4.

### 3.1 Structure

**[Owner-approved 2026-12-04] (section 1).** A serialized structure is: a **header** (section 3.9), then a fixed, version-defined sequence of **fields**. Each field is one **tag byte** followed by a tag-specific payload. Field names are not serialized; position within the version's layout identifies the field. A decoder validates each field's tag against the tags permitted at that position before interpreting the payload; it never reads the following bytes as the payload of an unexpected tag (vector N-11).

**Why tagged fields** (alternative: untagged fixed positions). Tags make NULL, absent and type mistakes impossible to confuse, and let one verifier parse every structure. Cost: one byte per field. Recommended.

### 3.2 Byte order and length prefixes

**[Owner-approved 2026-12-04] (section 1).**

- All multi-byte integers are **big-endian**.
- Every variable-length payload has a **4-byte unsigned big-endian length** (`u32`) giving the byte count that follows, not a character count.
- A decoder reads exactly the stated number of bytes. Truncated payloads and trailing bytes are invalid; a length prefix that causes either, or causes subsequent structural or payload validation to fail, is rejected. A length mismatch is not a separately observable condition.

Alternatives: little-endian (no advantage for a hash input); variable-length integers (smaller, but more parser edge cases and more ways to produce non-canonical bytes). Fixed `u32` is recommended: one canonical form per length. Maximum 4,294,967,295 bytes per value, far above any event.

### 3.3 Tags

| Tag | Type | Payload |
|---|---|---|
| `0x00` | ABSENT | none |
| `0x01` | NULL | none |
| `0x10` | UUID | 16 bytes, canonical text-form byte order (RFC 9562; section 3.5) |
| `0x11` | INT64 | 8 bytes, two's complement, big-endian |
| `0x12` | DECIMAL | section 3.6 |
| `0x13` | TIMESTAMP | 8 bytes, section 3.7 |
| `0x14` | HASH32 | 32 bytes, raw SHA-256 |
| `0x20` | TEXT | `u32` length + UTF-8 bytes |
| `0x30` | JSONB | one JSON value, section 4; P2 scope (section 1) |
| `0x40`–`0x46` | JSON value tags | section 4 only; P2 scope (section 1) |

**Tag assignments [Owner-approved 2026-12-04] (section 1):** `0x00`, `0x01`, `0x10`–`0x14` and `0x20`, as listed. Rows `0x30` and `0x40`–`0x46` are P2 and remain **[Proposed]**. Approval of an assignment does not approve its payload definition where that is still labelled **[Proposed]**.

*Cross-reference (2026-12-05):* the JSON tags `0x30` and `0x40`–`0x46` and their layouts were subsequently owner-approved by P2-2 (section 1).

Unused tag values are reserved. A future version may add tags only through B6 approval.

**Tag immutability [Owner-approved 2026-12-04] (section 1).** Once a tag's payload encoding and validation semantics are approved, they are immutable. A change that would alter a tag's meaning, the byte sequences it accepts or its decoding behaviour must use a new tag, not a modification of the existing one; existing approved structures keep the original semantics, and new tags follow B6 (section 11). As of 2026-12-04 the semantics of every P1 tag in this table (`0x00`, `0x01`, `0x10` UUID, `0x11` INT64, `0x12` DECIMAL, `0x13` TIMESTAMP, `0x14` HASH32 and `0x20` TEXT) are owner-approved (section 1), so the rule applies to each of them. The P2 tags `0x30` and `0x40`–`0x46` remain **[Proposed]**; the rule will apply to them once their semantics are approved.

*Cross-reference (2026-12-05):* the semantics of the P2 tags were subsequently owner-approved by P2-1 to P2-6 (section 1), so the tag-immutability rule now applies to them.

### 3.4 NULL versus absent, and invalid representations

- **NULL** (`0x01`) **[Owner-approved 2026-12-04] (section 1)**: the field applies to the structure but has no value.
- **ABSENT** (`0x00`) **[Owner-approved 2026-12-04] (section 1)**: the field does not apply to this structure or record type (the same distinction D121(3) uses for investigation records). ABSENT is permitted only where a structure's version explicitly lists a field as optional-by-applicability.
- **Fixed layouts [Owner-approved 2026-12-04] (section 1).** Each version defines, for every position, exactly which tags are valid. A field that a version marks *required* must be present with a valid non-NULL value. NULL is valid only where the version says so.
- **Request-event v1 and the D27 marker v1** (sections 5 and 6) have fixed layouts: **ABSENT is invalid at every position**, and NULL is valid only for `actor_user_id`.
- **No inferred permission [Owner-approved 2026-12-04] (section 1).** NULL and ABSENT are valid only where the approved structure layout explicitly permits them; permission is never inferred from the existence of the `0x00` and `0x01` tags. ABSENT is invalid in fixed layouts, including request-event v1 and the D27 marker v1 (P3).
- **Fail closed, identically for encoders and decoders.** Any of the following makes the whole structure invalid; a serializer refuses to produce it and a decoder or verifier rejects it as an invalid record, never as a valid encoding: an unknown tag; a tag not permitted at that position; NULL or ABSENT in a required position; a truncated payload; trailing bytes after the last field; a length prefix that causes a truncated payload, trailing bytes or a failure of subsequent structural or payload validation (section 3.2); TEXT, JSON string or JSON key bytes that are not well-formed UTF-8 under the section 3.8 rule or that contain U+0000 (section 3.8); any non-canonical DECIMAL (section 3.6); a DECIMAL with a negative scale in a structure whose approved version does not explicitly permit it (section 3.6); a TIMESTAMP outside the serialized range of section 3.7 (encoders also reject PostgreSQL `infinity` and `-infinity` before conversion); JSON object keys that are out of order or duplicated; JSON nesting deeper than the section 4 limit; and a header that fails steps 1 to 3 of the section 3.9 dispatch (wrong tag, invalid length or malformed identifier). Encoders and decoders apply the same acceptance rules: a value an encoder would refuse is a value a decoder must reject. A well-formed header is not an invalid structure under this list; section 3.9 classifies it instead: a syntactically valid but unapproved identifier is an integrity incident, an approved but unsupported identifier is `verification incomplete`, and an approved identifier of the wrong expected structure type is an integrity incident (D-H5).
- **Batch scope [Owner-approved 2026-12-04] (P1/P2 boundary, section 1).** The JSON-specific clauses of the list above (object keys out of order or duplicated, and nesting deeper than the section 4 limit) belong to P2. Approving P1 does not approve them.
  *Cross-reference (2026-12-05):* these P2 clauses were subsequently owner-approved by P2-3 and P2-6 (section 1).

### 3.5 UUIDs and integers

- **UUID [Owner-approved 2026-12-04] (P1 UUID payload definition, section 1).** `0x10` + exactly 16 raw bytes, with no length prefix. Never text: a UUID is never serialized as its 36-character hyphenated form. Truncated UUID payloads fail closed; unexplained trailing bytes fail enclosing-structure validation, while subsequent valid fields remain permitted. The complete UUID payload semantics, including the byte order and validity rules below, are subject to tag immutability (section 3.3).
- **UUID byte order [Owner-approved 2026-12-04] (section 1).** The 16 bytes are serialized in the order represented by the 32 hexadecimal digits of the canonical UUID text form (RFC 9562), which is the order PostgreSQL `uuid_send` produces. No mixed-endian field swapping is permitted (for example, the byte-swapped first three fields that some platform GUID serializations produce).
- **UUID validity [Owner-approved 2026-12-04] (section 1).** Any 16-byte value is a valid UUID payload: no version-bit or variant-bit validation is applied, and the nil and all-`ff` UUIDs are valid. Encoders and decoders preserve the exact 16 bytes. This is a serialization rule only; application-level UUID generation and validation policies are unchanged.
- **INT64 [Owner-approved 2026-12-04] (section 1).** `0x11` + exactly 8 bytes: a signed 64-bit two's-complement integer, big-endian, covering the full range −2^63 through 2^63−1. Every 8-byte pattern is a valid INT64 payload. Conversion uses exact integer arithmetic only, never floating point. A source value outside the range fails closed; it is never wrapped, truncated or silently coerced. Structure-specific constraints are separate (request-event v1 requires sequence ≥ 1, section 5). Sequence numbers use INT64 (they start at 1; a frozen-before-first-event successor's final sequence 0 under D129(11) is also representable). Alternative `u32` would cap a chain at about 4.3 billion events with no space saving worth the risk.

### 3.6 Exact decimals

**Definition of stored scale.** For a PostgreSQL `numeric` value, the *stored scale* is the value's display scale (`dscale`): the number of digits after the decimal point that PostgreSQL keeps with that value and prints, including trailing zeros. `1500.00` stored in a `NUMERIC(12,2)` column has stored scale 2; JSONB numbers keep the scale of their input (`1.50` has stored scale 2, `1.5` has 1). This is the scale D119(4) treats as significant.

**Negative scales.** Since PostgreSQL 15, a column type modifier may declare a negative scale, for example `numeric(5,-2)`, which rounds values to hundreds. The modifier controls rounding only: the value is stored with a non-negative display scale (12,345 is stored as `12300` with display scale 0). No column in the current schema uses a negative scale.

**Observations [Observed, disposable PostgreSQL 17.12, 2026-12-04].** Observed in one disposable instance (official `postgres:17.12` image, no project schema). They describe that instance, not a guarantee for every deployment; hosted parity is not verified.

- *Unconstrained `numeric`:* the stored scale follows the input literal: `1500.00` → scale 2; `1500` → 0; `1.50` → 2; `1.5` → 1; `0.00` → 2; `0` → 0; `0.000` → 3. `scale()` agreed with the display scale carried in `numeric_send`. Values and scales are distinct: `1.5 = 1.50` and `0 = 0.00` are true, while their scales differ.
- *Typmod-forced scale:* a declared scale overrides the input: in `numeric(12,2)`, `1500` → `1500.00`, `1.5` → `1.50`, `1.505` → `1.51` (rounded), `-0.001` → `0.00` (positive).
- *Negative-scale typmods:* in `numeric(5,-2)`, `12345` → `12300`, `12350` → `12400`, `49` → `0`, all with stored scale 0; `10000000` raised a numeric-overflow error. In `numeric(3,-1)`, `49` → `50`, scale 0. This supports the statement above that negative-scale modifiers round but store a non-negative scale.
- *Exponent input changes the stored scale:* `1.50e2` → `150` (scale 0); `15e-1` → `1.5` (scale 1); `1e-3` → `0.001` (scale 3).
- *Leading zeros and negative zero:* `007.10` → `7.10`; `-0.00` → `0.00`, with a positive sign word in `numeric_send`.
- *Special values:* unconstrained `numeric` accepted `NaN`, `Infinity` and `-Infinity` (`scale()` returned NULL for each). `numeric(12,2)` **accepted `NaN`** but **rejected `Infinity`** ("A field with precision 12, scale 2 cannot hold an infinite value"). A `NaN` can therefore be stored even in a constrained column such as the project's `NUMERIC(12,2)` `amount`; whether project constraints prevent that was not checked, because no project schema was loaded.

These observations do not change the encoding: whatever its origin (input literal or typmod), the stored scale is what is encoded.

**Encoding [Owner-approved 2026-12-04] (P1 DECIMAL payload encoding, section 1).** The complete payload below, together with the signed `i16` scale, negative-scale default-deny and the digit and canonical-form validation rules, is owner-approved and subject to tag immutability (section 3.3). `0x12` + sign + scale + digits:

| Part | Width | Rule |
|---|---|---|
| sign | 1 byte | `0x00` for zero or positive, `0x01` for negative. Any other value is invalid |
| scale | 2 bytes, **signed** two's-complement big-endian (`i16`) | the stored scale. Range −32,768 to 32,767 |
| digits | `u32` length + ASCII `0`–`9` | the unscaled absolute value `|value| × 10^scale`, an exact integer, without leading zeros; zero is the single digit `0` |

So value = (−1 if sign) × digits × 10^(−scale).

- **Why signed scale [Owner-approved 2026-12-04: `i16` retained] (section 1).** It costs nothing (an `i16` and a `u16` encode 0–32,767 identically, so every non-negative-scale vector is unchanged) and lets the shared primitive represent values from future D119 structures whose source genuinely carries a negative scale (B1 requires reuse). A `u16` would need a new primitive later. The owner approved retaining the signed `i16` on 2026-12-04; negative values remain subject to the default-deny rule below.
- **Trailing zeros** are kept exactly as the stored scale dictates: `1.50` → scale 2, digits `150`; `1.5` → scale 1, digits `15`. The encoder never strips or adds zeros.
- **Zero:** sign `0x00`, digits `0`, scale = stored scale. `0` (scale 0) and `0.00` (scale 2) therefore serialize differently, as D119(4) requires.
- **Negative zero:** PostgreSQL `numeric` has no negative zero (`-0.00` is stored as `0.00`). Sign `0x01` with digits `0` is non-canonical and invalid.
- **Leading zeros** in the digits (for example `007`) and an empty digit string are invalid.
- **Digit and canonical-form validation [Owner-approved 2026-12-04] (section 1).** Digit bytes are ASCII `0x30` to `0x39` only; any other byte in the digit string is invalid. The digit string is non-empty and has no leading zeros, and zero is exactly `0`. Negative zero is invalid. The sign byte is exactly `0x00` or `0x01`. The stored scale is preserved, and negative scale is default-deny (below). These rules make the sign, trailing-zero, zero, negative-zero and leading-zero bullets above approved; a value that breaks any of them is non-canonical and fails closed (section 3.4).
- **Negative scale: default-deny [Owner-approved 2026-12-04] (section 1).** A negative scale is invalid at the primitive level unless the approved version of the structure being encoded or decoded explicitly permits it. A structure that does not explicitly permit it must reject it: encoders refuse to produce it and decoders reject it, wherever the DECIMAL payload appears, including as a JSON number (`0x43`). No approved structure version permits it: request-event v1 and the D27 marker v1 do not, and their values come from PostgreSQL storage, whose display scale is never negative. The signed `i16` representation is kept so that a future approved version can opt in. The scale −2 example above, vectors P-10 and P-11, and the "common-encoding" DECIMAL that N-08 refers to show the bytes such a permitting version would use; none of them is valid in any currently approved structure.
- **NaN, Infinity and −Infinity:** PostgreSQL `numeric` permits them (and `numeric(12,2)` permits `NaN`, as observed above); version 1 has no DECIMAL encoding for them. A protected `numeric` field containing one fails closed. JSON numbers cannot be `NaN` or infinite, but these values can reach JSONB as JSON *strings* (section 4).

Examples: `1500.00` → `12 00 0002 00000006 313530303030`; `1500` → `12 00 0000 00000004 31353030`; `-0.05` → `12 01 0002 00000001 35`; `0.00` → `12 00 0002 00000001 30`; sign 0, scale −2, digits `123` (value 12,300) → `12 00 fffe 00000003 313233` (common-encoding only). Full vectors are in section 13.

Alternative: binary big-integer digits. More compact, but ASCII digits are trivial to reproduce in any verifier. Recommended: ASCII digits.

### 3.7 Timestamps

**Actual column [Observed].** `workflow_events.created_at` is `TIMESTAMPTZ NOT NULL DEFAULT now()` with no precision modifier (base migration `20260428002922_0ba291ef-6600-4926-9100-0a908f77852c.sql:66`). No later migration in `supabase/migrations` and nothing in `drizzle/` alters it. Without a modifier, PostgreSQL keeps the full resolution of `timestamptz`, which is one microsecond, so stored values have at most six fractional digits. `now()` returns the transaction start time. These are PostgreSQL's documented semantics; the hosted database's behaviour has not been verified here.

**Encoding [Owner-approved 2026-12-04] (P1 TIMESTAMP design, section 1).** `0x13` + 8 bytes: a **signed two's-complement big-endian 64-bit integer** counting microseconds since `1970-01-01T00:00:00Z` (UTC, Unix epoch). Instants before 1970 are negative: `1969-12-31T23:59:59.999999Z` is −1 (`13 ffffffffffffffff`); `1900-01-01T00:00:00Z` is −2,208,988,800,000,000.

**Epoch conversion.** PostgreSQL stores `timestamptz` internally as signed 64-bit microseconds since `2000-01-01T00:00:00Z`. Unix microseconds = PostgreSQL microseconds + 946,684,800,000,000. The session time zone has no effect: the stored instant is UTC.

**Type scope and exact arithmetic [Owner-approved 2026-12-04] (section 1).** This primitive applies only to PostgreSQL `timestamptz`; it defines no encoding for `timestamp without time zone` or `date`. Conversion between the PostgreSQL and Unix epochs uses exact integer arithmetic; floating-point epoch calculations and any precision loss are prohibited.

**Corrections.** An earlier revision said the whole PostgreSQL range fits in signed 64-bit Unix microseconds after conversion. That was wrong: PostgreSQL's latest finite instant converts to 9,224,318,015,999,999,999, which exceeds the 64-bit maximum (9,223,372,036,854,775,807). A later revision then excluded the Unix value 9,223,372,036,854,775,807 because its bit pattern, `7fffffffffffffff`, is PostgreSQL's internal +infinity marker. That confused the two epochs: the marker means infinity only as a PostgreSQL-epoch value. Read as Unix microseconds, the same bits are a finite PostgreSQL instant (table below), so that exclusion is withdrawn.

**Two epochs.** A PostgreSQL value *p* counts microseconds from `2000-01-01T00:00:00Z`; a serialized value *u* counts microseconds from `1970-01-01T00:00:00Z`; *u* = *p* + 946,684,800,000,000. PostgreSQL's infinity markers (`DT_NOEND` = 9,223,372,036,854,775,807 and `DT_NOBEGIN` = −9,223,372,036,854,775,808) are values of *p*, never of *u*.

**Candidate bounds (exact integer arithmetic).** PostgreSQL's finite range is `MIN_TIMESTAMP` ≤ *p* < `END_TIMESTAMP`, with `MIN_TIMESTAMP` = −211,813,488,000,000,000 and `END_TIMESTAMP` = 9,223,371,331,200,000,000 (constants from PostgreSQL's `src/include/datatype/timestamp.h`).

| Candidate | PostgreSQL-epoch *p* | Unix-epoch *u* | Finite PostgreSQL timestamp? | *u* fits signed 64-bit? |
|---|---|---|---|---|
| PostgreSQL lower limit (`MIN_TIMESTAMP`) | −211,813,488,000,000,000 | −210,866,803,200,000,000 | yes | yes |
| PostgreSQL last finite instant (`END_TIMESTAMP` − 1) | 9,223,371,331,199,999,999 | 9,224,318,015,999,999,999 | yes | **no** |
| PostgreSQL +infinity (`DT_NOEND`) | 9,223,372,036,854,775,807 | 9,224,318,721,654,775,807 | no (infinite) | no |
| PostgreSQL −infinity (`DT_NOBEGIN`) | −9,223,372,036,854,775,808 | −9,222,425,352,054,775,808 | no (infinite) | yes, but below the lower limit |
| 64-bit maximum as *u* | 9,222,425,352,054,775,807 | 9,223,372,036,854,775,807 | **yes** (below `END_TIMESTAMP`, not a marker) | yes |
| 64-bit minimum as *u* | −9,224,318,721,654,775,808 (not even a 64-bit *p*) | −9,223,372,036,854,775,808 | no (below `MIN_TIMESTAMP`) | yes |

- Upper bound = min(9,224,318,015,999,999,999; 9,223,372,036,854,775,807) = **9,223,372,036,854,775,807**, set by the 64-bit limit.
- Lower bound = max(−210,866,803,200,000,000; −9,223,372,036,854,775,808) = **−210,866,803,200,000,000**, set by PostgreSQL.

**Valid range [Owner-approved 2026-12-04] (section 1).** One serialized range applies to encoders and decoders alike:

> −210,866,803,200,000,000 ≤ *u* ≤ 9,223,372,036,854,775,807

that is, from `-4713-11-24T00:00:00.000000Z` (astronomical year numbering; 4714 BC, PostgreSQL's documented lower limit) to `294247-01-10T04:00:54.775807Z`. In the PostgreSQL epoch this is −211,813,488,000,000,000 ≤ *p* ≤ 9,222,425,352,054,775,807. Finite PostgreSQL instants after `294247-01-10T04:00:54.775807Z` (up to `294276-12-31T23:59:59.999999Z`) exist but cannot be encoded, and fail closed.

**PostgreSQL observations [Observed, disposable PostgreSQL 17.12, 2026-12-04].** Official image; not hosted; values read from `timestamptz_send` and converted with exact integer arithmetic:

- the PostgreSQL epoch `2000-01-01T00:00:00Z` sent as `0000000000000000`; the offset to the Unix epoch was exactly 946,684,800,000,000 µs;
- `1969-12-31T23:59:59.999999Z` gave *p* = −946,684,800,000,001, so *u* = −1; `1900-01-01T00:00:00Z` gave *u* = −2,208,988,800,000,000;
- the lower limit `4714-11-24 00:00:00 BC` gave *p* = −211,813,488,000,000,000 (*u* = −210,866,803,200,000,000); one microsecond earlier was rejected as out of range;
- the upper limit `294276-12-31 23:59:59.999999` gave *p* = 9,223,371,331,199,999,999 (*u* = 9,224,318,015,999,999,999, beyond the 64-bit maximum); `294277-01-01` was rejected as out of range;
- `294247-01-10T04:00:54.775807Z` was accepted as finite, with *p* = 9,222,425,352,054,775,807 (*u* = 9,223,372,036,854,775,807, the serialized upper bound);
- `infinity` and `-infinity` sent as `7fffffffffffffff` and `8000000000000000`. These are **PostgreSQL-epoch** values (*p*). The same bit patterns read as serialized Unix values (*u*) mean something else: *u* = `7fffffffffffffff` is the finite instant `294247-01-10T04:00:54.775807Z`, and *u* = `8000000000000000` is below the serialized lower bound.

Hosted parity is not verified.

**Validation order (encoders) [Owner-approved 2026-12-04: fail-closed rejection of infinities and out-of-range values] (section 1).** Starting from a PostgreSQL value *p*, before any conversion:

1. reject `infinity` and `-infinity` (*p* equal to `DT_NOEND` or `DT_NOBEGIN`);
2. reject *p* outside −211,813,488,000,000,000 ≤ *p* ≤ 9,222,425,352,054,775,807;
3. only then compute *u* = *p* + 946,684,800,000,000. After step 2, *u* ≤ 9,223,372,036,854,775,807, so the addition cannot overflow.

**Validation (decoders) [Owner-approved 2026-12-04: accepted serialized range] (section 1).** Read the 8 bytes as a signed 64-bit integer *u* and reject it unless −210,866,803,200,000,000 ≤ *u*. The upper bound is the 64-bit maximum, so every 64-bit value already satisfies it; no separate upper check is needed. Any later conversion to the PostgreSQL epoch (*u* − 946,684,800,000,000) stays within −211,813,488,000,000,000 to 9,222,425,352,054,775,807 and cannot overflow. The serialized pattern `8000000000000000` (*u* = −9,223,372,036,854,775,808) is below the lower bound and is rejected. The serialized pattern `7fffffffffffffff` is the finite instant `294247-01-10T04:00:54.775807Z` and is valid.

**Limit of decoder checks.** A decoder cannot tell from the bytes alone whether a faulty encoder copied a PostgreSQL value *p* without converting it. For example, an unconverted +infinity marker would appear as the valid instant above. Preventing that is the encoder's job (steps 1–3), backed by the test vectors (section 13).

**Precision.** Values are encoded at microsecond resolution exactly as stored; the encoder rounds and truncates nothing. [Observed, disposable PostgreSQL 17.12, 2026-12-04] PostgreSQL itself rounds input to microseconds before storing it: `2026-12-04T15:30:00.1234567Z` was stored as `.123457`, and `2026-12-04T15:30:00.9999995Z` rolled over to `15:30:01.000000`. Stored `timestamptz` values therefore always have microsecond resolution, and the encoder never sees finer values from PostgreSQL. A source other than PostgreSQL storage with finer resolution than microseconds cannot be encoded without loss and is invalid.

ISO-8601 text was rejected because several textual forms denote one instant.

### 3.8 Text and hashes

- **TEXT [Owner-approved 2026-12-04] (P1 TEXT payload definition, section 1).** `0x20` + `u32` byte length + the exact stored UTF-8 bytes. No Unicode normalization, trimming or case folding (D119(4)); normalization, if any, happens before storage. Malformed or unrepresentable lengths fail closed (sections 3.2 and 13.9). The complete TEXT payload semantics are subject to tag immutability (section 3.3).
- **Well-formed UTF-8 [Owner-approved 2026-12-04 for TEXT payloads] (section 1); its application to JSON strings and JSON object keys remains P2 [Proposed].** TEXT payloads, JSON strings and JSON object keys must be well-formed UTF-8 as defined by RFC 3629: each code point uses its shortest encoding; continuation bytes are `80`–`BF` and appear only where a sequence requires them; no sequence is truncated. Rejected: overlong encodings (for example `C0 80`); encodings of surrogates U+D800–U+DFFF (for example `ED A0 80`); code points above U+10FFFF; bytes `C0`, `C1` and `F5`–`FF`; stray or missing continuation bytes. Validation checks bytes only; it never normalizes, replaces or repairs them, and the exact stored bytes are what is hashed.
  *Cross-reference (2026-12-05):* the application of this rule to JSON strings and JSON object keys was subsequently owner-approved by P2-4 (section 1).
- **U+0000 prohibited, primitive-wide [Owner-approved 2026-12-04] (section 1).** The byte `00` (U+0000) is invalid in every TEXT payload and in the UTF-8 bytes of every JSON string and JSON object key. This is a primitive rule, not a layout restriction, so it applies to every structure and version; encoders refuse such values and decoders reject them. PostgreSQL `text` and `jsonb` cannot store U+0000, so no stored value contains it.
- **Unicode noncharacters [Owner-approved 2026-12-04] (section 1).** Noncharacters (for example U+FDD0, U+FFFE, U+FFFF, U+1FFFE, U+1FFFF, U+10FFFE and U+10FFFF) are **permitted** when encoded as well-formed UTF-8 under RFC 3629; they are ordinary code points for this rule. The rule is defined at the byte level by RFC 3629's grammar and does not depend on any library: malformed sequences, overlong encodings, encodings of surrogate code points (U+D800–U+DFFF), code points above U+10FFFF, and U+0000 (the primitive-wide rule above) remain invalid. A validator that additionally rejects noncharacters, as some strict decoder libraries do, is **not conformant** to this rule, because it would reject values that PostgreSQL stores (section 13.1) and make encoders fail closed, or verifiers reject records, where a conformant implementation would not. Vector U-11 (section 13.6) covers U+10FFFF.
- **Database encoding precondition [Open verification requirement].** The "exact stored UTF-8 bytes" rule assumes the database stores text as UTF-8. The disposable PostgreSQL 17.12 instance used `UTF8`; the hosted database's server encoding has **not** been verified. A database with another server encoding would store different bytes, which the section 3.8 rule would reject or would hash differently. UTF8 server encoding must be confirmed before production activation (section 14).
- **HASH32 [Owner-approved 2026-12-04] (P1 HASH32 payload definition, section 1).** `0x14` + exactly 32 raw bytes (D119(4)), with no length prefix. Never hex. Every 32-byte pattern is valid; shorter or longer payloads fail closed (section 13.9), and a decoder never reinterprets HASH32 bytes as TEXT (N-11). The complete HASH32 payload semantics are subject to tag immutability (section 3.3).

### 3.9 Header: domain separation and version

**[Owner-approved 2026-12-04] (D-H1 to D-H9, section 1)** except where labelled otherwise.

The header is the first field of every structure (section 3.1, owner-approved). It is one TEXT field (`0x20`, section 3.8, owner-approved) whose payload is a **domain identifier** naming both the structure type and the serialization version (D119(2)). Because the header is the first field of the section 3.10 hash input (owner-approved 2026-12-04, S-1 and S-5), the version is inside every hash input (D119(3)), and two structures with different identifiers cannot have identical hash inputs (D137(1), D172(4)).

**Character set [Owner-approved 2026-12-04] (D-H1).**

- The identifier begins with exactly the three ASCII bytes `F20` (`0x46 0x32 0x30`).
- After that prefix, the only permitted bytes are lower-case ASCII letters `a`–`z` (`0x61`–`0x7A`), decimal digits `0`–`9` (`0x30`–`0x39`), underscore `_` (`0x5F`) and period `.` (`0x2E`), arranged as the grammar requires.
- Upper-case ASCII letters (`0x41`–`0x5A`) are prohibited everywhere except the initial `F`.
- Every other byte is prohibited, including space, control bytes, `0x00` and every byte from `0x80` to `0xFF`, even where TEXT would accept it as UTF-8.

**Grammar [Owner-approved 2026-12-04] (D-H1 to D-H4).**

```
identifier = "F20" "." name "." version
name       = component *( "." component )
component  = lower *( lower / digit / "_" )     ; version-shaped components excluded (below)
version    = "v" nonzero *8digit                ; 1 to 999999999, no leading zero
lower      = %x61-7A
digit      = %x30-39
nonzero    = %x31-39
```

- **Parsing.** Split on every `.` (a period occurs only as a separator). The first segment must be `F20`; the last must be a valid `version`; every segment between them is a `component`, and there must be at least one. Parsing is unambiguous.
- **Version-shaped exclusion (D-H2).** A component consisting of `v` followed by one or more digits and nothing else (for example `v0`, `v1`, `v01`, `v000`, `v12`) is prohibited. Components that merely begin with `v` are permitted (for example `v`, `va`, `v1a`, `v_1`).
- **How `v`-forms behave.** As the final segment, `v1` is valid, while `v01` (leading zero) and `v0` (zero) are malformed (D-H3). As a name component, `v1`, `v01` and `v0` are all prohibited (D-H2).
- **Length (D-H4).** 8 bytes (`F20.a.v1`) to 128 bytes inclusive.
- **Comparison.** Exact, case-sensitive, byte for byte. No normalization, trimming, case folding or Unicode processing.

**Approved identifiers.** Exactly two identifiers are owner-approved, by P3 (section 1): `F20.request_event.v1` (20 bytes, section 5) and `F20.request_baseline_marker.v1` (30 bytes, section 6.1). Both satisfy this grammar. Others become approved only through B6 (section 11).

**Reserved structure names [Owner-approved 2026-12-04] (D-H6); layouts [Deferred].** `successor_marker`, `investigation_marker`, `investigation_record` (with `investigation_record.<type>` reserving the name family below it), `checkpoint_manifest`, `checkpoint_batch` and `idempotency_fingerprint` are reserved. Reservation does not confer approval: no identifier using these names is approved, emitted or accepted as approved until a versioned identifier is approved under B6. Without a version suffix (for example `F20.checkpoint_batch`) the string is malformed; with one (for example `F20.checkpoint_batch.v1`) it is syntactically valid but unapproved. Any future `<type>` must satisfy the component grammar.

**Encoders [Owner-approved 2026-12-04] (D-H9).** An encoder writes only an approved identifier whose layout it implements, as its exact bytes; otherwise the operation fails closed.

*Cross-reference (owner-approved 2026-12-05):* emission of identifiers by the trusted append mechanism is also governed by A-2 (the recorded identifier is the encoder's exact header bytes) and DG-2 (a newly approved identifier is not emitted until the authoritative verifier implements it) (section 1). D-H9 is unchanged.

**Decoder and verifier dispatch [Owner-approved 2026-12-04] (D-H8).** The first outcome reached is final.

1. **Tag.** Position 0 must carry `0x20`; any other tag, including NULL or ABSENT, means **invalid structure** (sections 3.1, 3.4).
2. **Length.** The `u32` length prefix must be present, declare 8 to 128 bytes, and be followed by that many bytes; otherwise **invalid structure** (sections 3.2, 3.8). A declared length outside 8–128 may be rejected before the payload is read.
3. **Grammar.** The bytes must satisfy the character set and grammar; otherwise the identifier is malformed: **invalid structure**.
4. **Approval.** Exact-byte lookup in the approved-version list (section 11). Not listed: **integrity incident** (B6, D119(9)); nothing after the header is interpreted.
5. **Support.** Approved but not implemented by this verifier: **`verification incomplete`** (D119(9)); see "Unsupported versions".
6. **Layout.** Approved and implemented: the rest is validated against that version's layout (for example sections 5 and 6.1) and section 3.4; any violation means **invalid structure**.

**Expected structure type [Owner-approved 2026-12-04] (D-H5, Option A).** The header's structure name is compared with an expected structure only when the context establishes one. When it does, and the header identifies a different, otherwise approved structure type (for example `F20.request_baseline_marker.v1` where a request event is expected), the mismatch is an **integrity incident**, and the wrong structure's payload is not parsed in that context.

*Cross-reference (DG-3 and A-3, owner-approved 2026-12-05):* under DG-3 (section 1), wherever the verification context establishes an expected structure, this comparison is applied to an approved identifier before, and regardless of, the step-5 support determination, and a mismatch is an integrity incident. Under A-3, grammar, length and approved-version lookup on a recorded identifier operate on its exact bytes. The D-H5 classification and the six numbered steps above are unchanged. How steps 1 and 2 apply to a recorded identifier rather than to serialized bytes remains **[Open]**.

**Expected-structure context for decoder dispatch [Owner-approved 2026-12-05] (D-H11, section 1).** It defines how the context required by D-H5 Option A is established. D-H5, D-H8 and the six-step dispatch are unchanged. Approval does not authorize implementation, and the items marked **[Open]** below remain open.

1. *Decoder interface.* The decoder accepts an optional expected-structure input identifying exactly one structure name, not a full versioned identifier. The expected structure name is compared with the structure-name component of the serialized header, consistent with D-H8. The structure-name component is the complete sequence of name components between the `F20.` prefix and the final version segment (for example `request_event`, or `investigation_record.payment`), compared byte for byte. An expected structure name is approved if at least one approved identifier has that structure name.
2. *Source of the expectation.* The expected-structure input is established independently of the serialized bytes being decoded. It is never inferred from, selected by, or trusted solely because of the header or payload under examination. Two contexts are supported: *context-established decoding*, in which the caller or verification procedure supplies the expected structure name based on the source or verification position of the serialized data; and *context-free decoding*, in which the input is absent because no expected structure has been established.
3. *Chain-verification requirement.* When the chain-verification procedure has a verification position that establishes an expected structure type, it must supply that structure name to the decoder. The expectation is derived from the verification position or a trusted data source, not from the serialized record being checked. The chain-verification procedure, not the decoder, is responsible for detecting and reporting a missing required expectation. A missing expectation where one is established is a caller or configuration error; it must not silently disable the D-H5 comparison.
4. *Invalid or ambiguous expectations.* An expected-structure input that is malformed, unapproved, ambiguous, or absent where required is a caller or configuration error. Exactly one expected structure name is permitted per decoding operation. The existence of multiple approved versioned identifiers sharing the same structure name does not make that expected structure name ambiguous. Ambiguity concerns the expected-structure input itself, not the number of approved versions associated with the name. Such an error is not classified as an integrity incident against the serialized record solely because the caller supplied an invalid expectation. It must fail closed: the affected record is not reported as `verified`, and the error is reported separately from integrity findings and from `verification incomplete`. The exact status name for such errors, and its relationship to the existing verification-status model, remain **[Open]**; no status name is assigned here, and existing status-precedence rules are not claimed to resolve it.
5. *Relationship to D-H5.* This mechanism supplies the context required to apply D-H5 Option A and does not change its classification rule: when the context establishes an expected structure and the header names a different, otherwise approved structure, the result is an integrity incident and the mismatched structure's payload is not parsed. The comparison concerns a header that has passed dispatch steps 1 to 4 and names an otherwise approved structure; a header that fails steps 1 to 4 receives the outcome of the step it fails, whatever the expectation. The comparison remains structure-name based, not full-identifier based.
6. *Relationship to the dispatch.* D-H11 does not change the six-step dispatch and does not assign D-H5 a numbered step. The precedence between step 5 (verifier support) and the D-H5 comparison remains **[Open]** and requires a separate project-owner decision.
7. *Encoders.* D-H11 does not change D-H9 or the existing encoder restriction: an encoder already knows which structure it is producing and writes only an approved identifier whose layout it implements.
8. *Decoding flows [Open].* Which verification flows actually decode serialized bytes, as opposed to re-serializing stored values (section 12, step 1), is not established. In particular, whether D27 marker bytes are ever decoded, or the marker is only recomputed from `request_id` (section 12, step 4; FU38, section 6.2), is undecided.
9. *Vector implications.* H-29 and H-37 may state their expected-structure inputs explicitly when used as decoder-level test cases. Their ability to represent actual chain-verification flows remains subject to the definition of those flows (item 8); in particular, H-37's applicability to marker decoding depends on whether marker bytes are decoded or only recomputed. D-H11 approves and changes no vector: H-29, H-30 and H-37 keep their existing statuses and entries, and all header vectors remain **[Proposed]** until their outstanding dependencies are resolved and the D-H10 requirements are met.

*Historical status note (2026-12-05):* The precedence between step 5 and the D-H5 comparison, left **[Open]** by item 6, was subsequently decided by DG-3 (section 1). The D-H11 items above are unchanged. The reconstruction-based verification direction (2026-12-05, section 1) later made the stored structured values of a protected event the source for its hash verification; item 8's question of whether any flow decodes serialized bytes, including D27 marker bytes, remains **[Open]**.

**Unsupported versions [Owner-approved 2026-12-04] (D-H8), with continued checks [Open].** At step 5:

- *Header-only checks, which may be performed:* that the header is well-formed (steps 1–3); that the identifier is approved (step 4); recording the identifier and the `verification incomplete` status; and, where the context establishes an expected structure, comparing the identifier's structure name with it (D-H5).
- *Checks that must stop, because they require the unsupported layout:* reading any byte after the header; locating field boundaries; validating tags, NULL or ABSENT, or any primitive inside the record; re-serializing the record; recomputing its hash; and any check that reads a value from the serialized content (including operation identity and tombstone content).
- *Checks that might use separately stored data, which remain [Open]:* sequence continuity, predecessor linkage, checkpoint agreement, and operation identity from stored columns. Their data sources and version-independent meaning are not established: the schema is not approved (D119(12), D172(7)), per-row previous-hash storage is open (B4 scope), and manifests are deferred (FU42). Until those are decided, the continued checks of D119(9) and section 12, step 7, cannot be specified.

*Cross-reference (DG-1 and DG-4, owner-approved 2026-12-05):* the authoritative integrity verifier must implement every approved identifier within its verification scope, and an approved identifier in its scope that it does not implement is an operational defect to be alerted on (DG-1). A verifier that does not implement an approved identifier reports `verification incomplete` under D119(9), with the reason that the identifier is unsupported by that verifier, and its result does not supersede or downgrade a finding of the authoritative verifier (DG-4). D119(9) and the continued checks above, which remain **[Open]**, are unchanged.

*Cross-reference (2026-12-05):* per-row previous-hash storage, listed above as open (B4 scope), was subsequently decided by the per-event previous-hash preservation decision (section 1). The continued checks themselves, their other data sources and their version-independent meaning remain **[Open]**.

**Vectors.** Header vectors H-01 to H-38 (section 13.6) and N-10 (section 13.5) are **[Proposed]**. Under D-H10 (owner-approved 2026-12-04 and extended the same day to H-31 to H-38, section 1), H-01 to H-38 and N-10 remain **[Proposed]** until their byte representations, declared lengths, expected outcomes and rule coverage have been mechanically checked and independently verified; completion of those checks does not itself approve them, and explicit project-owner approval is still required.

**Alternative considered.** Separate type and version fields. One string is simpler to compare against the approved-version list (section 11).

### 3.10 SHA-256 input

**[Owner-approved 2026-12-04] (S-1 to S-10, section 1).**

**Hash input (S-1).** The SHA-256 input for a structure is the complete serialization of that structure under its approved version, byte for byte, in this order:

1. the header field (section 3.9): its tag byte `0x20`, its `u32` length prefix and the identifier bytes;
2. then every field defined by the structure's approved layout, in the order the layout specifies;
3. for each field, its tag byte followed by its complete payload as defined for that tag, including every payload-defined length prefix or count (for example the `u32` length of TEXT and the `u32` digit length of DECIMAL; the counts and lengths inside JSONB follow section 4, which is part of P2).

No field defined by the layout may be omitted, reordered, duplicated or replaced, and no additional bytes may be added. Values excluded from a layout (for example the request-event items listed under "Not hashed" in section 5) are not fields of that layout and are therefore not part of the input.

**Framing (S-2).** Nothing is added around the concatenation: no outer length prefix, no padding and no terminator. The length prefixes and counts that belong to individual field payloads remain part of the input exactly as serialized.

**Scope (S-3, S-4).** This rule applies only to `F20.request_event.v1` (section 5) and `F20.request_baseline_marker.v1` (section 6.1). It does not extend to successor markers, investigation records or markers, checkpoint manifests or batches, idempotency fingerprints, specification or governance records, or any other deferred structure. B1's shared-primitive requirement does not by itself require those structures to adopt this construction: each future structure version must explicitly define its hashing requirement and receive approval under B6.

**Domain separation (S-5).** Every hash input begins with the length-prefixed header that names the structure type and version (section 3.9). The identifier and version are therefore committed to every hash input, and different identifiers cannot produce identical inputs. Within one identifier, tagged fields and length-prefixed variable payloads make the input unambiguous (sections 3.1 and 3.2).

**Digest (S-6).** The algorithm is SHA-256, fixed by approved decisions D20 and D119(10); a change needs a separate decision. The output is exactly 32 raw bytes. Stored digests are PostgreSQL `bytea` of exactly 32 bytes (B4, owner-approved). When a digest appears inside a structure (for example as a previous hash), it is encoded as HASH32: `0x14` followed by the 32 raw bytes (section 3.8, owner-approved). Lowercase hexadecimal is only an external presentation and export format (B4); it is neither the hash output, nor the stored representation, nor part of any hash input.

**Values hashed (S-7).** The input is built from values as stored, after database normalization (D119(5), D137(3), approved). The mechanism that ensures the hashed bytes match the persisted values is set out in section 7 and remains **[Proposed]** there.

**Hashes defined by this rule and by existing decisions.**

- *Event hash:* SHA-256 of the request-event v1 input defined above (section 7).
- *D27 marker hash:* SHA-256 of the marker's serialization (D119(6), approved; section 6.1), which is the input defined above applied to the marker v1 layout.
- *Previous hash:* field 3 of a request event carries, as HASH32, the predecessor event's hash, or for sequence 1 of a first chain the D27 marker hash (sections 5 and 7; D20, D27, D132(3), approved).
- *Chain head:* stores the last event hash as `bytea` (B4). No separate chain-head hash input is defined.
- *Tombstones (S-9):* a tombstoned event retains its original event hash, which is never recalculated (D33, D146, approved). This rule is not reapplied to a tombstoned event. Whether a tombstone record has its own serialization or hash remains **[Open]** (FU5, FU6).
- *Successor markers, checkpoint manifests and batches, investigation records and markers, and other deferred structures:* their hashing requirements remain **[Deferred]** (FU38, FU62, FU42, FU55, FU56, FU64).

**Examples (S-8, S-10).** V-M1, V-E1 and V-E2 (section 13.4) are complete-structure hash inputs under this rule; V-E1's field 3 carries the digest of V-M1, and V-E2's carries the digest of V-E1. They remain **[Proposed]**: their digests depend on P2 JSONB serialization, and independent-authorship verification is outstanding. Digests shown for single field encodings (the P-, J-, T-, U-11, D-, UU- and I-vectors) are not structure hashes and are not hash inputs under this rule; no further purpose is assigned to them here.

---

## 4. JSONB canonicalization

**[Proposed]**, within the approved D137(2) principles. Fills the FU8 key-ordering gap for review. Batch P2 under the owner-approved P1/P2 scope boundary (section 1), including tags `0x30` and `0x40`–`0x46`, key ordering, duplicate-key rejection and the nesting-depth limit.

*Cross-reference (2026-12-05):* P2-1 to P2-6 (section 1) owner-approved this section's value tags and layouts, the bytewise key ordering and decoder rejection of out-of-order or duplicate keys, the string and key byte rules, the number encoding, the depth definition and the 256-level limit, and the hashing of the stored JSON value rather than its input text. The **[Proposed]** labels below are superseded only to that extent. The observations recorded below are unchanged; the policy on NaN-like strings, metadata content and allowlists (FU69) and the verifier's read path remain open; the J-, K- and D-vectors remain **[Proposed]**.

A JSONB field is `0x30` followed by one JSON value:

| Tag | JSON value | Payload |
|---|---|---|
| `0x40` | `null` | none |
| `0x41` | `false` | none |
| `0x42` | `true` | none |
| `0x43` | number | DECIMAL payload (section 3.6, without the `0x12` tag) |
| `0x44` | string | `u32` length + UTF-8 bytes |
| `0x45` | array | `u32` element count + elements in stored order |
| `0x46` | object | `u32` member count + members, each `u32` key length + key UTF-8 bytes + value |

**Key ordering.** Object members are sorted by the **unsigned bytewise order of their UTF-8 key bytes** (shorter key first when one is a prefix of the other).

- Alternative: PostgreSQL's internal JSONB order (by key length, then bytes). It matches storage, but couples every external verifier to a PostgreSQL implementation detail. Bytewise order is the common portable rule. Recommended.
- **[Observed, disposable PostgreSQL 17.12, 2026-12-04]** PostgreSQL stored and iterated `{"b","a","aa","ab","B"}` as `B, a, b, aa, ab` (length, then bytes), while the proposed bytewise order is `B, a, aa, ab, b`. For `{"é","z","zz","a"}` both orders happened to give `a, z, zz, é`. The serializer must therefore sort keys explicitly and must never rely on PostgreSQL's storage or iteration order. Duplicate input keys were collapsed by PostgreSQL (`{"a":1,"a":2}` stored `{"a": 2}`), so stored JSONB never contains duplicates.
- JSONB cannot hold duplicate keys, so ordering is total.
- **Decoders [Proposed].** A decoder must reject an object whose members are not in strictly ascending unsigned bytewise order of their UTF-8 key bytes. A duplicate key (two equal key byte strings) breaks strict ascent and is rejected for the same reason, as is any key that is not well-formed UTF-8 (section 3.8). Encoders continue to sort keys canonically; a decoder never re-sorts or de-duplicates.

**Nesting depth [Proposed], a fixed version-1 rule.** The *depth* of a JSON value is the number of arrays and objects on the path from the top-level value of the JSONB field down to and including that value, counting only arrays and objects:

- a top-level scalar (string, number, boolean or null) has depth 0;
- a top-level array or object has depth 1;
- an array or object that is an element of an array, or a member value of an object, at depth *d* has depth *d* + 1;
- scalars and object keys never add depth.

The maximum depth is **256**. Examples: `{}` has depth 1; `{"a":[1]}` has depth 2; 256 nested empty arrays are valid; 257 are invalid. A JSONB value containing any array or object at depth 257 or more is invalid: an encoder refuses to serialize it (the operation fails closed, because a stored value deeper than the limit cannot be protected under version 1) and a decoder rejects it. The limit is not configurable; changing it requires a new approved version (B6). Approved metadata allowlists (FU69) are expected to be far shallower.

**PostgreSQL does not impose this limit [Observed, disposable PostgreSQL 17.12, 2026-12-04].** PostgreSQL accepted a JSONB value of 300 nested arrays. The 256-level limit is therefore a **serializer-imposed, fail-closed limit**, not a property of stored data: a stored metadata value deeper than 256 levels can exist in the database, and any protected operation that must serialize it fails closed. The limit itself is unchanged; changing it requires an explicit owner decision.

**Distinctions kept.** A JSON `null` value (`0x40`) differs from an absent key (the member is simply not present) and from a NULL column (`0x01`). Nested objects and arrays recurse.

**Numbers.** Encoded with the DECIMAL payload of section 3.6 from the stored JSONB numeric, keeping its stored scale: JSON `1.50` and `1.5` differ, and `0` and `0.0` differ. Every section 3.6 rule applies, including no negative zero and no negative scale (JSONB numbers never have one). `jsonb` normalizes exponent input on storage (`1.5e2` is stored as `150`), and D119(5) hashes the stored value, so the hash follows storage. [Observed, disposable PostgreSQL 17.12, 2026-12-04] JSONB kept `1.50`, `1.5`, `0.00` and `-1.50` with their input scale; `-0.00` was stored as `0.00`; `1.5e2` and `1.50e2` were stored as `150` (scale 0), `1e-3` as `0.001`, `1E+2` as `100`, and `1e20` as a 21-digit integer; `007` was rejected as invalid JSON. W1 currently writes `amount` from `NUMERIC(12,2)` into metadata, so scale matters in practice.

**Strings.** Stored UTF-8 bytes, unescaped (JSON escapes are an input notation, not stored content). JSON strings and object keys follow the well-formed UTF-8 rule of section 3.8. [Observed, disposable PostgreSQL 17.12, 2026-12-04] The escape `"caf\u00e9"` and the literal `"café"` stored the same bytes (`636166c3a9`); the decomposed form kept `63616665cc81` (no normalization); `\u0000` was rejected.

**Numeric specials as JSON strings [Observed, disposable PostgreSQL 17.12, 2026-12-04].** JSON numbers cannot be `NaN` or infinite (`{"x":NaN}` was rejected as input), but `to_jsonb('NaN'::numeric)` produced the JSON **string** `"NaN"`, and `Infinity` and `-Infinity` likewise became the strings `"Infinity"` and `"-Infinity"`. `jsonb_build_object`, which W1 uses to build metadata, was **not** tested separately; it is expected to convert `numeric` arguments the same way, in which case a stored `NaN` amount would reach metadata as the string `"NaN"`. That expectation is unverified. Under the version-1 rules such a value is an ordinary JSON string (tag `0x44`) and serializes successfully; **4D does not prohibit it**. Whether event metadata may contain these strings, or whether such amounts must be rejected before storage, is a validation-policy question for FU69 (metadata allowlists and field validation) and F22 input validation. It is recorded here as a dependency, not decided.

Metadata content itself (allowlists, key names) is FU69 and **[Deferred]**.

---

## 5. Request-event serialization version 1

**[Owner-approved 2026-12-04] (P3, section 1)** layout, domain identifier `F20.request_event.v1`. Field list per D20 as amended by D129(2) and B2. The byte-level encodings of the tags below remain **[Proposed]** (sections 3 and 4).

*Cross-reference (2026-12-04):* the P1 encodings used by this layout (sections 3.1–3.10) have since been owner-approved (section 1); the JSONB encoding of field 10 (section 4, P2) remains **[Proposed]**. The P3-approved text above is unchanged.

*Cross-reference (2026-12-05):* the JSONB encoding of field 10, including the key-ordering rule left open under FU8, was subsequently owner-approved by P2-1 to P2-6 (section 1). The P3-approved text above and below is unchanged.

| # | Field | Tag | Rule |
|---|---|---|---|
| 0 | header | TEXT | `F20.request_event.v1` |
| 1 | `chain_id` | UUID | required |
| 2 | sequence | INT64 | required, ≥ 1 |
| 3 | previous hash | HASH32 | required: the predecessor event's hash, or the marker hash for sequence 1 |
| 4 | event ID (`id`) | UUID | required |
| 5 | `request_id` | UUID | required |
| 6 | `operation_id` | UUID | required, never NULL (B9) |
| 7 | `actor_user_id` | UUID or NULL | NULL where the event specification permits (D235) |
| 8 | `event_type` | TEXT | required |
| 9 | `message` | TEXT | required |
| 10 | `metadata` | JSONB | required (column is `NOT NULL`) |
| 11 | `created_at` | TIMESTAMP | required |

**Order rationale.** Chain position first (fields 1–3), so structural checks read a fixed prefix; then identity (4–6), with `operation_id` next to the request it belongs to; then actor and content (7–11). Alternatives that place `operation_id` last are equally valid technically; the rationale is readability of the structural prefix. Placement is part of batch P3 (section 15).

**`chain_id`** position resolves the FU8 point "the position of the `chain_id` now in the hash input"; with P3 approved (2026-12-04), the request-event field order is settled, and FU8's remaining JSONB key-ordering rule stays open until P2 is approved.

**Presence and validity [Owner-approved 2026-12-04] (P3).** Every one of the twelve positions (header plus fields 1–11) must be present, in order, with a tag permitted for that position. ABSENT (`0x00`) is invalid at every position. NULL (`0x01`) is valid only at field 7, `actor_user_id`, where the event specification permits a NULL actor (D235); W3 `record_linked` currently uses this.

**B9 enforcement [Owner-approved 2026-12-04].** Field 6, `operation_id`, must be a valid UUID. NULL and ABSENT are both invalid there, and so is any other tag. A newly protected event that cannot obtain its operation identity is not serialized; the operation fails closed.

**Other validation (fail closed) [Owner-approved 2026-12-04] (P3):** any required field NULL or ABSENT; sequence < 1; a JSON *number* in `metadata` that would need a `NaN`, infinite, negative-scale or negative-zero encoding (this does not cover JSON *strings* such as `"NaN"`, which are ordinary strings under section 4, and whose permissibility is a FU69 and F22 question, not a 4D rule); infinite `created_at`; a header other than `F20.request_event.v1`; and every invalid representation listed in section 3.4.

*Cross-reference (D-H7, owner-approved 2026-12-04):* the request-event v1 layout above applies only when the header is exactly `F20.request_event.v1`. Which outcome applies to any other header (invalid structure, integrity incident or `verification incomplete`) is determined by the section 3.9 dispatch and D-H5. The P3-approved text above is unchanged.

**Not hashed:** the staging ordinal (section 8), staging-row identifiers, the stored hash of this event itself, idempotency keys, and any future column not listed above. A new column enters the commitment only through a new approved version (B6).

*Cross-reference (S-1, owner-approved 2026-12-04):* the items listed under "Not hashed" are not fields of the request-event v1 layout and are therefore outside the section 3.10 hash input. The P3-approved text above is unchanged.

---

## 6. D27 first-chain marker

### 6.1 Layout

**[Owner-approved 2026-12-04] (P3, section 1)** domain identifier `F20.request_baseline_marker.v1`:

| # | Field | Tag |
|---|---|---|
| 0 | header | TEXT `F20.request_baseline_marker.v1` |
| 1 | `request_id` | UUID |

This is exactly what D27 requires (request ID plus a fixed version identifier). It does **not** include `chain_id`, a timestamp or any historical-event data: chain IDs are random, so including one would stop the marker being a deterministic function of the request (D27). The marker hash `SHA-256(marker bytes)` is the previous hash of the first chain's sequence-1 event (D119(6)). The marker occupies no sequence position (design §5.5).

The successor-chain unified marker (D131, D180) is a different structure with its own identifier and is **[Deferred]** (FU38, FU62).

*Cross-reference (D-H7, owner-approved 2026-12-04):* this layout applies only when the header is exactly `F20.request_baseline_marker.v1`. Which outcome applies to any other header is determined by the section 3.9 dispatch and D-H5. The P3-approved text above is unchanged.

*Cross-reference (S-1, owner-approved 2026-12-04):* "marker bytes" in the paragraph above means the section 3.10 hash input for the marker v1 layout: the header field followed by the `request_id` field. The P3-approved text above is unchanged.

### 6.2 Storage and timing

- **[Open] (FU38):** whether the D27 marker is stored as a separate record with its own marker ID. Because the proposed marker is fully deterministic, a verifier can recompute it from `request_id` alone; storing it adds evidence but is not needed for verification. Recommendation for review: no separate stored record in version 1, subject to FU38 and FU42 (manifests may need to reference it).
- **[Open] (U6):** when the marker is materialized relative to lazy chain creation. With the proposed layout, materialization timing cannot change the marker hash, which lowers U6's integrity risk but does not decide it.

---

## 7. Hash construction and predecessor linkage

- **[Proposed]** `event_hash = SHA-256(serialize_v1(event))`, where the input is the owner-approved section 3.10 hash input for request event v1 (S-1 to S-10).
- **[Approved]** sequence 1 of a first chain: previous hash = D27 marker hash (D20, D27, D119(6)). Sequence 1 of a successor chain: previous hash = unified marker hash (D131(4), D180(5)); that marker's layout is **[Deferred]**.
- **[Approved]** sequence n > 1: previous hash = hash of sequence n−1 in the same chain (D132(3)).
- **[Approved]** allocation, hashing and insertion in one transaction under the parent-row lock (D132(5)).

**Stored versus hashed values [Proposed requirement].** The hashed bytes must be derived from the exact values that are persisted (D119(5)):

- every defaulted value (`id`, `created_at`) is fixed before hashing, not filled in by a later default;
- `metadata` is hashed after its conversion to `jsonb` (storage normalization), not from caller text;
- `numeric` values are hashed at their stored scale;
- a post-insert check (or an equivalent guarantee) confirms that re-serializing the stored row gives the same hash. A mismatch fails closed.

**[Owner-approved 2026-12-04] B3 (section 1):** Option A is approved. Event hashes shall be computed inside the trusted database-side append mechanism, after final event values, sequence position, and previous-hash linkage are known, and before the event transaction commits. Hash computation and event insertion shall occur within the same transaction. Independent verification shall remain separate from the database-generated hash. This is a design decision only; nothing is implemented or authorized for implementation.
**[Owner-approved 2026-12-04] B4 (section 1):** SHA-256 event digests shall be stored as PostgreSQL `bytea`, containing exactly 32 raw bytes. If previous hashes are stored per event, they shall use the same representation. The chain head's last hash shall also use `bytea`. Non-NULL hash values shall be constrained to exactly 32 bytes. Lowercase hexadecimal shall be used only for external presentation and export, not as the stored representation. This approves the representation only; whether previous hashes are stored on every row, historical-row handling and tombstone storage remain open, and nothing is implemented. Section 10 shows that at least tombstoned positions need their hash retained.

*Cross-reference (A-2, owner-approved 2026-12-05):* the trusted append mechanism records each protected event's serialization identifier in the same transaction as the hash computation and insertion, from the encoder's exact header bytes (section 1). The stored-versus-hashed mechanism above, including the post-insert check, remains **[Proposed]**.

*Cross-reference (2026-12-05):* whether previous hashes are stored on every row, left open in the B4 statement above, was subsequently decided by the per-event previous-hash preservation decision (section 1): the trusted append mechanism obtains the value from the chain registry head in the same transaction and stores it with the event; verification compares it independently with the predecessor's retained hash or the applicable marker hash. This section otherwise remains as labelled.

*Cross-reference (2026-12-05):* under V-4 (section 1), the post-insert check or equivalent guarantee above is part of trusted writing, not independent verification. It remains **[Proposed]**.

---

## 8. Interaction with Approach C and staging

Approach C is approved only as the FU64-4B design basis (U1). Within that basis:

- **[Proposed]** staging rows stay private and are never hashed or checkpointed; they are not protected events.
- **[Proposed]** hashing happens only at the final append (flush), after the sequence number and previous hash are known, over the final values that are inserted.
- **[Proposed]** the staging ordinal (S-7) and staging-row identifiers are never hash inputs. Event order is already committed through sequence numbers and predecessor links.
- **[Proposed]** staged content must equal final content: anything that changes between staging and flush is re-derived before hashing, and the stored-versus-hashed check (section 7) applies to every flushed event.
- **[Approved]** the flush order comes from the approved ordering rules (U4, U5, D298–D300); 4D does not change it. Physical link insertion order (U23) is not an audit-event order and has no effect on hashing.

---

## 9. Operation identity and historical compatibility

- **[Owner-approved 2026-12-04] B9:** every newly protected event has a valid non-NULL `operation_id`, including events from trusted administrative paths; there is no exception for those paths. If the identity cannot be obtained, the operation fails closed.
- **[Approved]** D310: the hash commits to `operation_id`, making the event-to-operation association tamper-evident.
- **[Approved]** D312: W3 `record_linked` events receive the causing operation's `operation_id`. In the hash, they carry the same field-6 value as the primary event of the same operation, so the grouping is covered by each event's hash. Test vector V-E2 (section 13) shows this.
- **[Approved]** historical events keep NULL `operation_id`, are never backfilled or inferred (D305, D311), and are never serialized or hashed: they form the unverified baseline before the D27 marker (D4, D27). Version 1 therefore never needs to encode a historical NULL `operation_id`.
- **[Open] 4B:** how `operation_id` is generated and propagated to triggers (D307). 4D only fixes its encoding and position.
- **[Open] (D311(9), FU64, FU70):** the enforcement mechanism that distinguishes historical NULLs from newly missing identities (design §10 proposes a `NOT VALID` check as a candidate).

---

## 10. Tombstones and immutable historical verification

**[Approved]** A tombstone (D146) keeps `chain_id`, sequence number and the original event hash, removes the sensitive content and references erasure evidence; the original hash is never recalculated (D33, D119(8)). Historical rows from before protection stay unchanged and unverified; version 1 never applies to them.

*Cross-reference (S-9, owner-approved 2026-12-04):* the section 3.10 hash input is not reapplied to a tombstoned event; its original hash is retained. Separate tombstone serialization or hashing remains **[Open]** (FU5, FU6).

**What the retained values do [Proposed analysis].** For a tombstoned event at position *n*:

- its **retained original hash** is the commitment that event *n*+1 must name as its previous hash. Event *n*+1 is fully re-serializable, so the verifier can confirm that *n*+1's stored previous hash equals the retained hash, and that *n*+1's own hash is correct;
- its **own predecessor value** (the previous hash inside event *n*'s serialized content) was part of the erased content's serialization. Whether the tombstone also retains that value is **[Open]**.

**Independently verifiable after erasure:**

1. the position exists, so sequence continuity holds (no gap);
2. the tombstone's `chain_id` matches the chain;
3. every other event before and after the tombstone re-serializes to its stored hash;
4. event *n*+1 links to the retained hash;
5. if the tombstone retains event *n*'s previous-hash value, that it equals the hash of event *n*−1;
6. if an external checkpoint was taken at or after position *n* before the erasure, that the retained hash (or a later head that depends on it) agrees with the checkpoint, which shows the retained hash was not substituted after the checkpoint;
7. that valid, authorized erasure evidence is referenced (D146(4)); how that validity is established is open (FU6).

**Not independently verifiable after erasure:**

- that the retained hash was correctly computed from the erased content, because the content no longer exists;
- the erased content itself (D33: never claimed to be reconstructable);
- the binding between event *n*'s predecessor value and its retained hash, because both were inputs to, or outputs of, a serialization that can no longer be recomputed;
- for a tombstone at the chain head that was never covered by an external checkpoint, any evidence beyond the tombstone record itself.

The verifier reports the tombstoned event's content as *not independently verifiable*, not as tampering, if and only if valid, authorized erasure evidence is referenced; otherwise D127(4) and D132(4) apply.

**Consequences, not decisions.** Because the next event's link and later checkpoints depend on it, the original hash of any event that could later be tombstoned must be retained, not merely derivable. Which fields a tombstone keeps (including its own previous-hash value), and how and where tombstones are stored, remain **[Open]** under FU5 and FU6. B4 (section 1) decides only the representation of stored hashes (`bytea`, exactly 32 bytes), not tombstone storage or verification. This section makes no schema decision.

*Cross-reference (A-1 and DG-5, owner-approved 2026-12-05):* whether a tombstone retains the event's recorded serialization identifier (A-1), and how the DG-5 cross-check against protected prior verification records applies to tombstoned events, remain **[Open]** under FU5 and FU6 (section 1).

*Cross-reference (2026-12-05):* under the per-event previous-hash preservation decision (section 1), each protected event stores its previous-hash value. Confirming that event *n*+1's stored previous hash equals the retained hash of a tombstoned event *n* is still an independent verification check; the stored value is not proof of linkage. Whether a tombstone retains event *n*'s own stored previous-hash value (check 5 above) remains **[Open]** under FU5 and FU6.

## 11. Serialization version governance

**[Owner-approved 2026-12-04] B6:**

- every new serialization version requires explicit project-owner approval;
- each approved version has a permanently retained specification and corresponding test vectors;
- approved versions are never silently modified;
- historical records remain verifiable using the version originally assigned to them;
- an approved but unsupported version follows D119(9): `verification incomplete`;
- an unapproved version is an integrity incident.

New tags are added through this process; approved tag semantics are never modified (tag immutability, **[Owner-approved 2026-12-04]**, sections 1 and 3.3).

*Cross-reference (DG-1 and DG-2, owner-approved 2026-12-05):* the authoritative integrity verifier implements every approved identifier within its verification scope (DG-1), and a newly approved identifier is not emitted by any trusted writer until that verifier implements it (DG-2) (section 1). B6's approval requirements are unchanged. The registry mechanism below remains **[Proposed]**, and its publication, approving-authority mechanics and anchoring remain **[Open]**.

**[Proposed] registry mechanism (not approved):**

- an *approved-version list* entry per domain identifier: identifier string, approval date and authority, link to the retained specification, and the SHA-256 of the specification text and of the test-vector file;
- the list, specifications and vectors kept in the repository under a dedicated `docs/` path and anchored externally through the checkpoint system once FU42 exists, so a privileged database actor cannot silently alter them;
- a verifier refuses to treat any identifier absent from the list as approved.
- every list entry is a domain identifier valid under the approved section 3.9 grammar, and lookup is by exact bytes (D-H1 to D-H8, owner-approved).

**[Open]** publication location, approving authority mechanics (FU66) and external anchoring of the list (FU42).

---

## 12. Independent verification algorithm requirements

*Cross-reference (owner-approved 2026-12-05):* approved decisions A-1 to A-3 (per-event serialization identifier), DG-1 to DG-5 (downgrade protection) and the reconstruction-based verification direction (section 1) constrain the requirements below. This section itself remains **[Proposed]**; the steps below are unchanged and are not approved by those decisions. The reconstruction approach described in steps 1 and 3 is approved as a design direction (section 1); the wording of the steps, including step 2's reference to reading the header, remains **[Proposed]**. Under the per-event previous-hash preservation decision (section 1), each event's stored previous-hash value is used to reconstruct its canonical bytes and is separately compared with the predecessor's retained event hash or, for sequence 1, the applicable marker hash; the stored value is not proof of linkage.

*Cross-reference (2026-12-05):* V-1 to V-4 (section 1) make explicit that a verifier implements canonical serialization, hashing and linkage comparison itself, without obtaining bytes, hashes or linkage conclusions from database-side serialization or hashing functions; leave the retrieval channel **[Open]**; and require the verifier to validate retrieved values itself. This section, including the wording of step 1, remains **[Proposed]**.

*Cross-reference (2026-12-05):* the verifier exact-representation contract RC-1 to RC-13 (section 1) defines what the verifier must receive from any retrieval channel before validating values and reconstructing canonical bytes; no retrieval channel is selected. This section remains **[Proposed]**.

*Cross-reference (2026-12-05):* the retrieval channel was subsequently selected by VR-1 to VR-5 (section 1): a direct PostgreSQL connection with a dedicated read-only role and one `REPEATABLE READ READ ONLY` transaction per chain. Adoption requires the proofs of VR-5. This section, including the wording of steps 1 and 3, remains **[Proposed]**.

**[Proposed]** requirements. The algorithm, not an implementation:

1. **Independence.** The verifier does not call database hashing functions; it re-serializes stored values itself (D119(7)).
2. **Version check.** Read the header; apply section 11 (approved and supported, approved but unsupported, unapproved). The order and outcomes are those of the owner-approved section 3.9 dispatch (D-H8) and D-H5.
3. **Chain walk.** For each chain, in sequence order: sequence starts at 1 and is consecutive; `chain_id` matches; previous hash equals the predecessor's hash, or the marker hash at sequence 1; recompute each event hash from the section 3.10 hash input and compare with the stored hash (B4).
4. **Marker check.** Recompute the D27 marker from `request_id`; for successors, verify the unified marker (deferred layout).
5. **Tombstones.** Apply section 10.
6. **Operation identity.** Every protected event has a non-NULL `operation_id` (B9); a NULL in a protected position is an integrity finding.
7. **Continued checks.** Where content cannot be re-serialized (unsupported version), still check sequence continuity, predecessor links and checkpoint agreement (D119(9)).
8. **Checkpoint agreement.** Compare chain heads with external checkpoints **[Deferred]** (FU42).
9. **Reporting.** Distinguish tampering findings, `verification incomplete` and documented erasure; status precedence follows D43.

---

## 13. Test-vector requirements

**[Approved]** coverage required by D119(7) and D137(4). **[Owner-approved 2026-12-04]** B6: vectors are retained permanently with each version.

### 13.1 Status of these vectors

All vectors below are **[Proposed]**. They were generated by a scratch script written from the rules in sections 3 to 6 (Python `struct`, `uuid` and `hashlib`); the script is not part of the repository.

**Second implementation (2026-12-04).** A second implementation was written in JavaScript (Node.js) from the specification text, without importing or copying the Python generator. Results:

- all 37 positive vectors matched byte for byte and by SHA-256, and each published SHA-256 equals the SHA-256 of its published bytes;
- all 13 negative vectors were rejected for the intended reason;
- 22 additional malformed inputs (truncation, length mismatches, unsorted or duplicate JSON keys, invalid UTF-8 including overlong and surrogate encodings, unknown tags, non-canonical decimals, sequence 0, NULL in required positions, wrong headers, trailing data) were rejected by that implementation.

**Limits of that result.** The second implementation, the Python generator and this specification share the same author, so this is **not** independent-authorship verification: a misreading built into the text could pass both. **Earlier observed behaviour versus the final specification.** The 22 malformed-input checks ran *before* the strict-decoding rules were written into this specification. They record how that implementation behaved, using rules its author chose, not tests validated against the final text:

- *Behaviour that matches rules later added:* the implementation rejected unsorted and duplicate JSON keys, and overlong and surrogate UTF-8 (through Node's strict UTF-8 decoder). The final text now requires these rejections (sections 3.8 and 4), but the checks were not re-run or re-validated against it.
- *Behaviour that differs from rules later added:* the implementation accepted the timestamp bit patterns `7fffffffffffffff` and `8000000000000000` with no range check (the final rule accepts the first and rejects the second, section 3.7); it did not reject U+0000 (section 3.8); and its nesting check counted every value, scalars included, rather than the final definition, which counts only arrays and objects (section 4).
- *Not yet exercised by any implementation against the final text:* the timestamp range and validation order (section 3.7); the RFC 3629 rule with U+0000 rejected (section 3.8); the decoder key-order rule as written (section 4); and the 256-level depth rule as defined (section 4). Proposed vectors for these are listed in section 13.6.

The run also found the timestamp-range error and the decoding gaps that the strict-decoding corrections addressed. **PostgreSQL comparison (2026-12-04).** Under the owner's extension of C7, the PostgreSQL-derived inputs were checked in one new, network-isolated, disposable PostgreSQL 17.12 instance (official `postgres:17.12` image, digest `sha256:97fb53376be3e4fb1a8a61421daa69dcc3bf2fa39bda3259f5245f9a455af1a9`; synthetic values only):

- *Observed and consistent with this draft:* UUID byte order (`uuid_send` equals the proposed 16 bytes); stored numeric scale, trailing zeros, no negative zero, and negative-scale typmods storing scale 0; the epoch offset, pre-1970 values, microsecond rounding, the finite limits and the corrected serialized range (section 3.7); JSONB scale preservation, exponent normalization, duplicate-key collapse, array order, JSON null versus absent key, and U+0000 rejection.
- *Observed and recorded as additions:* typmod-forced scale and `NaN` accepted in `numeric(12,2)` (section 3.6); numeric specials reaching JSONB as strings (section 4, a FU69 and F22 dependency); PostgreSQL accepting nesting deeper than 256 (section 4); PostgreSQL's key order differing from the bytewise order (section 4).
- *Unicode noncharacters (second disposable instance, same image, 2026-12-04):* with server encoding `UTF8`, PostgreSQL 17.12 accepted U+FDD0, U+FFFE, U+FFFF, U+1FFFE, U+1FFFF, U+10FFFE and U+10FFFF unchanged, byte for byte, in `text`, JSONB strings and JSONB object keys, whether supplied as raw UTF-8 bytes, through the JSON parser or as JSON `\u` escapes. It rejected U+0000 in all three contexts (SQLSTATE 22021 for the raw byte, 22P05 for the JSONB escape, 54000 for `chr(0)`). This supports the section 3.8 noncharacter rule. It does **not** establish hosted parity, client-driver behaviour or PostgREST behaviour.
- *Not verified:* parity with the hosted database (version, build and configuration are unknown; the earlier C7 run used a 17.11 Supabase image); Supabase's PostgreSQL build; `timestamptz(p)` columns; JSONB's internal binary format. **No project migrations or project schema were loaded**, so project constraints were not exercised, and **no end-to-end hashing comparison** of PostgreSQL-stored rows against the vectors was performed.

The vectors remain **[Proposed]** and are not independently verified, except U-11, which the project owner approved on 2026-12-04 (sections 1 and 13.6).

A later, owner-authorized UUID and INT64 check (2026-12-04) is recorded in section 13.7, with its environment, method, results and limitations. A later, owner-authorized DECIMAL check (2026-12-04) is recorded in section 13.8; it added vectors P-23 to P-29 and N-14 to N-19. A later, owner-authorized TEXT and HASH32 check (2026-12-04) is recorded in section 13.9; it added vectors P-30, P-31, N-20 to N-24 and UT-01 to UT-10. An independent review of the header vectors H-01 to H-38 and N-10 is recorded in section 13.10; it is review evidence, not owner approval.

### 13.2 D137(4) and other required coverage

| Required case | Vectors |
|---|---|
| NULL values | P-22; V-E2 (NULL actor); J-04 (JSON null) |
| Missing fields | J-05 (absent key, compared with J-04); N-02 (ABSENT `operation_id`, rejected) |
| Nested objects | J-09 |
| Arrays (order preserved) | J-02, J-07, J-08 |
| Unicode text | P-17, P-18, P-19, P-30, J-12; UTF-8 rejections UT-01 to UT-10 (U-01 to U-10 in TEXT wrappers) |
| TEXT length prefix and HASH32 length | P-20, P-21, P-30, P-31; rejections N-11, N-20 to N-24 |
| UUIDs (byte order, validity, length, tag) | P-01, UU-01 to UU-04; rejections N-01 to N-03, N-25 to N-27 |
| Decimals (scale, sign, zero, negative scale) | P-04 to P-11, P-23 to P-29, J-10, J-11; rejections N-04 to N-08, N-14 to N-19 |
| Timestamps (including pre-1970 and the PostgreSQL epoch) | P-12 to P-16 |
| Empty values | P-20, J-01, J-02, J-03 |
| Marker and events | V-M1, V-E1, V-E2 |
| Header and domain identifiers | V-M1, V-E1, V-E2; H-01 to H-38, N-10 (all **[Proposed]**) |
| Strict-decoding rules (timestamp range, UTF-8, JSON key order, nesting depth) | section 13.6 (proposed; not yet exercised) |

### 13.3 Inputs for V-M1, V-E1 and V-E2

The messages and metadata are illustrative only; they are not approved event content (FU69).

| Field | V-E1 | V-E2 |
|---|---|---|
| header | `F20.request_event.v1` | `F20.request_event.v1` |
| `chain_id` | `11111111-1111-4111-8111-111111111111` | same |
| sequence | 1 | 2 |
| previous hash | SHA-256 of V-M1 | SHA-256 of V-E1 |
| `id` | `22222222-2222-4222-8222-222222222222` | `55555555-5555-4555-8555-555555555555` |
| `request_id` | `3f2a7c1e-5b4d-4e8f-9a01-23456789abcd` | same |
| `operation_id` | `33333333-3333-4333-8333-333333333333` | **same as V-E1** (W3 consequence, D312) |
| `actor_user_id` | `44444444-4444-4444-8444-444444444444` | NULL |
| `event_type` | `request_created` | `record_linked` |
| `message` | `Request FR-2026-ABC123 created.` | `Linked to FR-2026-XY98ZW.` |
| `metadata` | `{"requestNumber":"FR-2026-ABC123","status":"submitted"}` | `{"linkType":"same_grant","linkedRequestId":"66666666-6666-4666-8666-666666666666"}` |
| `created_at` | `2026-12-04T15:30:00.123456Z` | same |

V-M1 input: header `F20.request_baseline_marker.v1`, `request_id` `3f2a7c1e-5b4d-4e8f-9a01-23456789abcd`.

### 13.4 Positive vectors (complete serialized bytes and SHA-256)

Each SHA-256 is computed over exactly the bytes shown. P- and J- vectors are standalone field encodings; V- vectors are complete structures. Only V-M1, V-E1 and V-E2 are complete-structure hash inputs under section 3.10; they remain **[Proposed]** (S-10). The digests of P- and J-vectors are computed over single field encodings and are not structure hashes (S-8).

| ID | Input | Serialized bytes (hex) | SHA-256 (hex) |
|---|---|---|---|
| P-01 | UUID `00000000-0000-4000-8000-000000000001` | `1000000000000040008000000000000001` | `62475efbb3c01820050514e978d4481de8117e479c70e3a14504e6805eab3dc6` |
| P-02 | INT64 `1` | `110000000000000001` | `846b54b6a66b9884c29359a58ddb2a91c0e4e7cf54e2b1967f74a8d68130c916` |
| P-03 | INT64 `-1` | `11ffffffffffffffff` | `bfe2ee19dc21f12588ed65cec1e894a13108becfdda59a9792c61aaa0456a02b` |
| P-04 | DECIMAL `1500.00` (scale 2) | `1200000200000006313530303030` | `9f393d7f1170fdb233dd9e555a95e3e46a3ee87d2448e81e7f3eee5db02fdb69` |
| P-05 | DECIMAL `1500` (scale 0) | `120000000000000431353030` | `30b49b000b8b7c54c004a6c18dca935e59dfcdee3b658ef55fd10b457938fd32` |
| P-06 | DECIMAL `-0.05` (scale 2) | `120100020000000135` | `c0bccbc3bbdcc72eb6bf0d8f8b833eb56e6cacd321ca2c837d87e149c9b4f3a7` |
| P-07 | DECIMAL `0` (scale 0) | `120000000000000130` | `6ad6e2a82f699adaa9567ca0ccb321e882ac33e89fecb54a383e7f7de13afeb6` |
| P-08 | DECIMAL `0.00` (scale 2) | `120000020000000130` | `bcf30e14bc057bed30abc677eb85f16dfb5cbfa40de5e62b948909861249e809` |
| P-09 | DECIMAL `12300` stored with scale 0 (for example from a `numeric(5,-2)` column) | `12000000000000053132333030` | `3445556745f1e52a3fc8a20b9f7aa525617a3fd1ac5962f18d6a844cf5fecdab` |
| P-10 | DECIMAL sign 0, scale −2, digits `123` (value 12300; common-encoding vector only, invalid in request-event v1; an illustration only, not valid under any currently approved structure version, section 3.6) | `1200fffe00000003313233` | `438b97fda71f1ba25b2786e50bf203c6c7944b3538894cbd73af9bffcf45dec0` |
| P-11 | DECIMAL sign 1, scale −3, digits `45` (value −45000; common-encoding vector only, invalid in request-event v1; an illustration only, not valid under any currently approved structure version, section 3.6) | `1201fffd000000023435` | `ae0f65b20b96aacd89b71f55b36d9602f6df52c82831dabc812c82bc632f6e70` |
| P-23 | DECIMAL `1.5` (scale 1; added 2026-12-04, section 13.8) | `12000001000000023135` | `8805453be32be97545a59992af5b899483c0f3ff8dfe1cc5f8fe563349800a6b` |
| P-24 | DECIMAL `1.50` (scale 2; differs from P-23; added 2026-12-04, section 13.8) | `1200000200000003313530` | `4c00851521497166690d46711d06b6cd73ebe55bb9dd027022810d952d85c9b6` |
| P-25 | DECIMAL `10.100` (scale 3, trailing zeros kept; added 2026-12-04, section 13.8) | `12000003000000053130313030` | `5558c9672f73dc13cabe2c0555bdecec9bac45160eee0102dfb95a8623da7379` |
| P-26 | DECIMAL `0.000` (scale 3; differs from P-07 and P-08; added 2026-12-04, section 13.8) | `120000030000000130` | `7c964163ebaa75655c2c7291f06ba609aa7580f06b67eadd329ec830a81704b9` |
| P-27 | DECIMAL `-1500.00` (scale 2; added 2026-12-04, section 13.8) | `1201000200000006313530303030` | `45d4630a742924fd1abbdcf6930a34b176753132f1be196dcd4ecd5d52a513af` |
| P-28 | DECIMAL `1.51`, stored by `numeric(12,2)` from input `1.505` (typmod-forced scale 2; added 2026-12-04, section 13.8) | `1200000200000003313531` | `b7beac79b2228e91097f6d84862a769c0514cf3a59b73b6fe9f0628e1df39fc1` |
| P-29 | DECIMAL `12400`, stored by `numeric(5,-2)` from input `12350` (stored scale 0, not negative; added 2026-12-04, section 13.8) | `12000000000000053132343030` | `80e3f4820acfd39b290bacbd7e51c388fb7d281c964b892e99190130750b012a` |
| P-30 | TEXT `abc` (ASCII; 3 bytes; added 2026-12-04, section 13.9) | `2000000003616263` | `1807ce8fcf73986bc86f070b220bdf555904177d18355afce207279da2519f2b` |
| P-31 | HASH32 of the non-zero digest SHA-256(`abc`) = `ba7816bf…15ad` (added 2026-12-04, section 13.9) | `14ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad` | `b28ced43c11145a834dcf30be0aca1cd307e5cc11bc15ccbaf8378341a000a83` |
| P-12 | TIMESTAMP `2026-12-04T15:30:00.123456Z` | `13000661d08c97f040` | `5e13266a6eaf843259edad308a0e0a82d9953cee5fbec95030b5469f3da09d3e` |
| P-13 | TIMESTAMP `1970-01-01T00:00:00Z` (epoch) | `130000000000000000` | `3f758c9fc6dd6706a977aa4ed473eb32b5ef19af7093518d2c1099dbf15868e5` |
| P-14 | TIMESTAMP `1969-12-31T23:59:59.999999Z` (1 µs before epoch) | `13ffffffffffffffff` | `358a1255d40f18b6780f21c02a89f0642333ee6930edf9d61dafe412312a5b72` |
| P-15 | TIMESTAMP `2000-01-01T00:00:00Z` (PostgreSQL epoch) | `1300035d013b37e000` | `53bd818bc1866786e5662b23f1b4bd7789309e1d0e55ac8031b9ea4d01688b2f` |
| P-16 | TIMESTAMP `1900-01-01T00:00:00Z` | `13fff826efb7436000` | `80cf9ad84e79b1830bf1b863fe9762317ffc0c66fa6fd4cea3ff529a5667debb` |
| P-17 | TEXT `café` (precomposed U+00E9) | `2000000005636166c3a9` | `c5659abce5a5caad30abada0caaaa051cead9c8307b6a11e2e3350b5c1b43f20` |
| P-18 | TEXT `café` (decomposed e + U+0301; differs from P-17) | `200000000663616665cc81` | `c60c123b67811900655a0aec9ffe62555316c33678ea45609b4c619f6a1e12bb` |
| P-19 | TEXT with a 4-byte character `€😀` | `2000000007e282acf09f9880` | `61d5c78119aeffd9987cc39f551835d1828dee4d71b71614c8fbedad5f91121e` |
| P-20 | TEXT empty string | `2000000000` | `ccef7d892e752044c89d5471eac8af79087c0e04e45c9ae566b05be88de30d1c` |
| P-21 | HASH32 of 32 zero bytes | `140000000000000000000000000000000000000000000000000000000000000000` | `69084b648a9b732703890d0395836a84222b60a2a544cfe34b07e5002240d361` |
| P-22 | NULL | `01` | `4bf5122f344554c53bde2ebb8cd2b7e3d1600ad631c385a5d7cce23c7785459a` |
| J-01 | JSONB `{}` (empty object) | `304600000000` | `d1ba40cb33a713f09a8890567943631f1ca90fd46e54d07ed6431fa09425bf2b` |
| J-02 | JSONB `[]` (empty array) | `304500000000` | `7f78803c1a55a10ffa98e698f770301d6fd7f7cf11178473080e5a773d0c7bfa` |
| J-03 | JSONB `""` (empty string) | `304400000000` | `bf83fb03eab4eb0772d157bc383674b491a045c26f2138128e47f1bafa251e43` |
| J-04 | JSONB `{"a":null}` (key present, JSON null) | `304600000001000000016140` | `065c27b7490621826f79c48b81f411c760f85b569a3f62f5cc813f3f5031a2d0` |
| J-05 | JSONB `{"b":1}` (key `a` absent; compare J-04) | `3046000000010000000162430000000000000131` | `50164ccaa72c6ac2dd80c57a08fa1a462a1ffcebf5ba57633df0007c8f9e57a8` |
| J-06 | JSONB `{"b":1.50,"a":null,"aa":[true,"x"]}` (keys sorted `a`, `aa`, `b`) | `30460000000300000001614000000002616145000000024244000000017800000001624300000200000003313530` | `57bf1ce22069adbf57682b759e33b15c8e1804dcae3c213ffe74e567ab1a52bf` |
| J-07 | JSONB `[1,2]` | `304500000002430000000000000131430000000000000132` | `13d94dd7e6d527a5c9c3156d2353c4184d181c10d7be433677be5381d806302c` |
| J-08 | JSONB `[2,1]` (order preserved; differs from J-07) | `304500000002430000000000000132430000000000000131` | `30bb75df7d57f4dc9a2038894ca475b178881174a4b7bd07093251dd9fc677e1` |
| J-09 | JSONB `{"outer":{"inner":[false,{"k":"v"}]}}` (nested) | `304600000001000000056f75746572460000000100000005696e6e65724500000002414600000001000000016b440000000176` | `f73eeff2dc3fafa565ae0c25a1dd6ef03d522059dc455acb09994bf9b31fef3f` |
| J-10 | JSONB `{"x":1.5}` vs J-11 | `304600000001000000017843000001000000023135` | `f6a4bace0ccd80ded3b820914bb9dad20741c9681d7c1dcb585a34e30ef6b039` |
| J-11 | JSONB `{"x":1.50}` (stored scale 2; differs from J-10) | `30460000000100000001784300000200000003313530` | `03833e9fc54c67dce6707412bcd0e901d9bbd4156fee3199993c486cdde8da7d` |
| J-12 | JSONB `{"é":1,"z":2}` (key bytes `c3a9` sort after `7a`) | `304600000002000000017a43000000000000013200000002c3a9430000000000000131` | `1c41e8eea5aa41d13df5497f321d573b4ad3a7d27371b921235937b71766407d` |
| V-M1 | D27 marker for request `3f2a7c1e-5b4d-4e8f-9a01-23456789abcd` | `200000001e4632302e726571756573745f626173656c696e655f6d61726b65722e7631103f2a7c1e5b4d4e8f9a0123456789abcd` | `6737851bbb81074918a69392d8024b27b00b3b160fe1e07a253b8b2b00fdb43c` |
| V-E1 | request event v1, sequence 1 (inputs in section 13.3) | `20000000144632302e726571756573745f6576656e742e76311011111111111141118111111111111111110000000000000001146737851bbb81074918a69392d8024b27b00b3b160fe1e07a253b8b2b00fdb43c1022222222222242228222222222222222103f2a7c1e5b4d4e8f9a0123456789abcd10333333333333433383333333333333331044444444444444448444444444444444200000000f726571756573745f63726561746564200000001f526571756573742046522d323032362d41424331323320637265617465642e3046000000020000000d726571756573744e756d626572440000000e46522d323032362d4142433132330000000673746174757344000000097375626d697474656413000661d08c97f040` | `5a123d2b16c57b877c84a8d88aebe89cc46f562c7502e3de1f47ff93d39d3d4f` |
| V-E2 | request event v1, sequence 2 (inputs in section 13.3) | `20000000144632302e726571756573745f6576656e742e76311011111111111141118111111111111111110000000000000002145a123d2b16c57b877c84a8d88aebe89cc46f562c7502e3de1f47ff93d39d3d4f1055555555555545558555555555555555103f2a7c1e5b4d4e8f9a0123456789abcd103333333333334333833333333333333301200000000d7265636f72645f6c696e6b656420000000194c696e6b656420746f2046522d323032362d585939385a572e304600000002000000086c696e6b54797065440000000a73616d655f6772616e740000000f6c696e6b6564526571756573744964440000002436363636363636362d363636362d343636362d383636362d36363636363636363636363613000661d08c97f040` | `73b7cd77495e3b0df2e7ab8cf9a5d1e7ed0c29db72c5091d372bc6d06b7ad431` |

### 13.5 Negative vectors (must be rejected)

| ID | Input | Expected result |
|---|---|---|
| N-01 | V-E1 with field 6 (`operation_id`) encoded as NULL (`01`) | reject: B9 |
| N-02 | V-E1 with field 6 encoded as ABSENT (`00`) | reject: B9; ABSENT invalid in v1 |
| N-03 | V-E1 with field 7 (`actor_user_id`) encoded as ABSENT | reject: ABSENT invalid in v1 |
| N-04 | DECIMAL from a `numeric` NaN | reject: no encoding |
| N-05 | DECIMAL from `Infinity` or `-Infinity` | reject: no encoding |
| N-06 | DECIMAL `12 01 0000 00000001 30` (negative zero) | reject: non-canonical |
| N-07 | DECIMAL `12 00 0000 00000003 303037` (leading zeros) | reject: non-canonical |
| N-08 | V-E1 with `metadata` (field 10) replaced by `30 46 00000001 00000001 78` followed by the JSON number `43 00 fffe 00000003 313233` (that is, `{"x": <number with sign 0, scale −2, digits 123>}`); every other field unchanged | reject: the `0x43` payload has scale −2. JSON numbers come from PostgreSQL storage, whose display scale is never negative, so version 1 forbids negative scale in request-event metadata (sections 3.6 and 4). The same payload as a standalone DECIMAL is the P-10 illustration of the signed `i16` common-encoding representation only; it is not valid as a standalone DECIMAL under any currently approved structure version (negative-scale default-deny, section 3.6; see N-19). A future structure version would have to permit negative scale explicitly |
| N-09 | TIMESTAMP from `infinity` or `-infinity` | reject |
| N-10 | header `F20.request_event.v9` (not on the approved-version list); proposed header bytes `20 00000014 4632302e726571756573745f6576656e742e7639` | verifier: integrity incident (step 4; B6, D119(9)); depends on the current approved-identifier set |
| N-11 | V-E1 with only the tag byte of field 3 (`previous hash`) changed from `0x14` to `0x20`; all remaining bytes, including the 32 hash bytes that follow, are unchanged | reject: tag `0x20` is not permitted at position 3. The decoder must reject on the tag and must not reinterpret the following bytes as a TEXT length and payload |
| N-12 | V-E1 followed by one extra byte | reject: trailing bytes |
| N-13 | TEXT whose bytes are not valid UTF-8 (`20 00000001 ff`) | reject |
| N-14 | DECIMAL `12 00 0000 00000002 3161` (digits `1a`; added 2026-12-04, section 13.8) | reject: non-digit byte `0x61` in digits |
| N-15 | DECIMAL `12 00 0000 00000003 312e35` (digits `1.5`; added 2026-12-04, section 13.8) | reject: non-digit byte `0x2e` in digits |
| N-16 | DECIMAL `12 00 0000 00000000` (empty digit string; added 2026-12-04, section 13.8) | reject: empty digit string |
| N-17 | DECIMAL `12 02 0000 00000001 31` (sign byte `0x02`; added 2026-12-04, section 13.8) | reject: sign byte is not `0x00` or `0x01` |
| N-18 | DECIMAL `12 ff 0000 00000001 31` (sign byte `0xff`; added 2026-12-04, section 13.8) | reject: sign byte is not `0x00` or `0x01` |
| N-19 | standalone DECIMAL field with the P-10 bytes `1200fffe00000003313233` or the P-11 bytes `1201fffd000000023435`, in a structure whose approved version does not permit negative scale (no approved version does; added 2026-12-04, section 13.8) | reject: negative scale, default-deny (section 3.6) |
| N-20 | TEXT `20 00000005 616263` (declared length 5, only 3 bytes follow; added 2026-12-04, section 13.9) | reject: truncated payload |
| N-21 | TEXT `20 00000002 616263` (declared length 2, 3 bytes follow; added 2026-12-04, section 13.9) | reject: trailing byte after the field |
| N-22 | TEXT `20 000000` (length prefix cut short; added 2026-12-04, section 13.9) | reject: truncated length prefix |
| N-23 | HASH32 `14` followed by 31 bytes (`ba7816bf…f20015`; added 2026-12-04, section 13.9) | reject: truncated HASH32 (31 of 32 bytes) |
| N-24 | HASH32 `14` followed by 33 bytes (the P-31 digest then `00`; added 2026-12-04, section 13.9) | reject: trailing byte after the field |
| N-25 | UUID `10` followed by only 15 bytes (`00112233445566778899aabbccddee`; added 2026-12-04) | reject: truncated UUID payload |
| N-26 | V-E1 with field 1 (`chain_id`) replaced by the TEXT field `200000002431313131313131312d313131312d343131312d383131312d313131313131313131313131` (the 36-character hyphenated form `11111111-1111-4111-8111-111111111111`); every other field unchanged (added 2026-12-04) | reject: tag `0x20` is not permitted at a UUID position; a UUID is never serialized as text |
| N-27 | V-E1 with only the tag byte of field 5 (`request_id`) changed from `0x10` to `0x11`; all remaining bytes unchanged (added 2026-12-04) | reject: tag `0x11` is not permitted at position 5. The decoder must reject on the tag and must not reinterpret the following bytes as an INT64 |

### 13.6 Proposed strict-decoding vectors (not yet exercised)

**[Proposed]** requirements for the final strict-decoding rules. Digests in this section are computed over single field encodings or wrappers and are not structure hashes (S-8); U-11 keeps its owner-approved status. The bytes and digests below were computed by the draft's author from the written rules and have **not** been reproduced by any implementation or checked against PostgreSQL; they remain proposed until independently verified, like every other vector, except U-11, which the project owner approved on 2026-12-04 (section 1). Each case must be tested as written, and a decoder must give the stated result.

**Timestamp range (section 3.7).** Standalone TIMESTAMP fields:

| ID | Input | Bytes (hex) | Expected | SHA-256 (accepted cases) |
|---|---|---|---|---|
| T-01 | lower bound, *u* = −210,866,803,200,000,000 (`-4713-11-24T00:00:00Z`) | `13 fd12d9c27c578000` | accept | `05e0951d71a7563f134dd6b4fc87236055263a7a16232c4db30a4ac394142baa` |
| T-02 | lower bound − 1 µs, *u* = −210,866,803,200,000,001 | `13 fd12d9c27c577fff` | reject: below the serialized range | — |
| T-03 | upper bound, *u* = 9,223,372,036,854,775,807 (`294247-01-10T04:00:54.775807Z`) | `13 7fffffffffffffff` | accept (finite instant; not PostgreSQL's infinity, section 3.7) | `bffbecd5a7675e5a603849bfd61ca90fdecd089df5069ab4781132b5fa13f56c` |
| T-04 | *u* = −9,223,372,036,854,775,808 | `13 8000000000000000` | reject: below the serialized range | — |
| T-05 | encoder input: PostgreSQL `infinity` / `-infinity` (*p* = `DT_NOEND` / `DT_NOBEGIN`) | — | encoder rejects before conversion (same as N-09) | — |
| T-06 | encoder input: finite PostgreSQL *p* = 9,222,425,352,054,775,808 (one µs after the encodable maximum) | — | encoder rejects: outside the encodable range | — |

There is no "upper bound + 1" byte vector: the upper bound is the 64-bit maximum, so no serialized value exceeds it. T-06 tests the corresponding encoder rule.

**Invalid UTF-8 (section 3.8).** Each must be rejected as a TEXT field (`20` + length + bytes), as a JSON string (`30 44` + length + bytes) and as a JSON object key (`30 46 00000001` + key length + key bytes + `40`):

| ID | Payload bytes | Reason |
|---|---|---|
| U-01 | `c0 80` | overlong encoding of U+0000 |
| U-02 | `e0 80 af` | overlong three-byte encoding |
| U-03 | `ed a0 80` | encoded surrogate U+D800 |
| U-04 | `e2 82` | truncated three-byte sequence |
| U-05 | `c3 28` | invalid continuation byte |
| U-06 | `80` | stray continuation byte |
| U-07 | `f4 90 80 80` | code point above U+10FFFF |
| U-08 | `f5 80 80 80` | invalid lead byte |
| U-09 | `00` | U+0000, prohibited primitive-wide (section 3.8) |
| U-10 | `61 00 62` | U+0000 inside otherwise valid text |

**Complete TEXT wrappers for U-01 to U-10 [Proposed] (added 2026-12-04, section 13.9).** Each must be rejected as a TEXT field. The JSON string and JSON key contexts of U-01 to U-10 belong to P2 and are not repeated here.

| ID | Complete TEXT wrapper (hex) | Expected |
|---|---|---|
| UT-01 | `20 00000002 c080` | reject: overlong encoding (invalid lead byte `C0`) |
| UT-02 | `20 00000003 e080af` | reject: overlong encoding |
| UT-03 | `20 00000003 eda080` | reject: encoded surrogate |
| UT-04 | `20 00000002 e282` | reject: truncated sequence |
| UT-05 | `20 00000002 c328` | reject: invalid continuation byte |
| UT-06 | `20 00000001 80` | reject: stray continuation byte |
| UT-07 | `20 00000004 f4908080` | reject: code point above U+10FFFF |
| UT-08 | `20 00000004 f5808080` | reject: invalid lead byte |
| UT-09 | `20 00000001 00` | reject: U+0000, prohibited primitive-wide |
| UT-10 | `20 00000003 610062` | reject: U+0000 inside otherwise valid text |

**Unicode noncharacter, accepted [Owner-approved 2026-12-04] (section 1).** Positive vector for the section 3.8 noncharacter rule, in the same three contexts as U-01 to U-10. A decoder must **accept** it in all three; rejecting it is non-conformant. Each SHA-256 is computed over the complete wrapper bytes shown. Unlike the other vectors in this section, U-11 is approved, not proposed. Its three hashes were recomputed by a second method (`printf` and `openssl`) and matched; that check shares an author with this specification.

| ID | Code point | Payload bytes | Context | Complete wrapper bytes (hex) | Expected | SHA-256 |
|---|---|---|---|---|---|---|
| U-11 | U+10FFFF | `f4 8f bf bf` | TEXT | `20 00000004 f48fbfbf` | accept | `bc84d2f176820feebb27cd010410a60558bef95ccf3f12963dd6d5ca50c7c1c1` |
| U-11 | U+10FFFF | `f4 8f bf bf` | JSON string | `30 44 00000004 f48fbfbf` | accept | `ac55d4219f2c7ea1063af7c093163a1c6317c625285b3d8a0ad01a8c026ef131` |
| U-11 | U+10FFFF | `f4 8f bf bf` | JSON object key | `30 46 00000001 00000004 f48fbfbf 40` | accept | `841f8845aa35c571a51a4090c5a746081b8ece5b64444629820e302e03f2a7d8` |

*Cross-reference (2026-12-05):* the JSON string and JSON object-key encodings used by U-11's JSON forms (`0x30`, `0x44`, `0x46`) were subsequently owner-approved by P2-2 and P2-4 (section 1). U-11's status is unchanged, and the other vectors in this section remain **[Proposed]**.

**JSON object keys (section 4).** Decoder rejections:

| ID | Bytes (hex) | Expected |
|---|---|---|
| K-01 | `30 46 00000002 00000001 62 40 00000001 61 40` (keys `b`, `a`) | reject: not in ascending bytewise order |
| K-02 | `30 46 00000002 00000001 61 40 00000001 61 40` (keys `a`, `a`) | reject: duplicate key |
| K-03 | `30 46 00000002 00000002 7a7a 40 00000001 62 40` (keys `zz`, `b`) | reject: PostgreSQL's length-first order is not the canonical order |
| K-04 | `30 46 00000002 00000001 7a 40 00000002 c3a9 40` (keys `z`, `é`) | accept: ascending bytewise (`7a` < `c3a9`) |

**Nesting depth (section 4).** Built as `30`, then *n* − 1 repetitions of `45 00000001` (an array with one element), then `45 00000000` (an empty array):

| ID | Depth *n* | Length | Expected | SHA-256 |
|---|---|---|---|---|
| D-01 | 256 | 1,281 bytes | accept | `4efc14d77e0acfc13e939b13aec11b528fd6ecd04f6caa384b8da7e0edda8a31` |
| D-02 | 257 | 1,286 bytes | reject: depth limit | — |
| D-03 **[Proposed]** | 256: 256 nested arrays, the innermost containing `null` | 1,282 bytes | accept: scalars and object keys add no depth | `2324db689139730fa75b4bccc4aa0c4c9552a2a4ca83457bc522762e848d9375` |
| D-03b **[Proposed]** | 257: 257 nested arrays, the innermost containing `null` | 1,287 bytes | reject: depth limit | `3627ac6afb35c3cccdbd5665de0cd12936c75e5464643f5e6f3f91752868fcc6` |
| D-04a **[Proposed]** | 256: alternating arrays and objects (128 arrays, 128 objects); innermost is an empty object | 1,916 bytes | accept | `7756e870205e79064870993a3e64d3d7c6b9523a537c0b42c54e374394047447` |
| D-04b **[Proposed]** | 257: the same alternation through level 257 (129 arrays, 128 objects); innermost is an empty array | 1,926 bytes | reject: depth limit | `dba0f95936b1d1e0461b718517b30bf251a9c43e82068453ada3383d3308d86b` |

**Constructions for D-03 to D-04b [Proposed].**

- **D-03:** `30`, then `45 00000001` repeated 256 times, then `40`. The 256th array's single element is the scalar `null`, which adds no depth.
- **D-03b:** `30`, then `45 00000001` repeated 257 times, then `40`.
- **D-04a and D-04b:** `30`, then one container per level from level 1. Odd levels are arrays and even levels are objects. Each non-innermost array contains one element, the next container: `45 00000001`. Each non-innermost object contains one member with key `"k"` (`6b`), whose value is the next container: `46 00000001 00000001 6b`. The innermost container is empty: for D-04a, level 256 is an empty object (`46 00000000`); for D-04b, level 256 is an object containing one member with key `"k"` and level 257 is an empty array (`45 00000000`).

The SHA-256 of each is computed over its complete serialized bytes, from the leading `30` to the last byte. Like every vector in this section, these were generated by the draft's author; the builder, the parser used to check their depth and this specification share one author, and the vectors have not been independently verified against an implementation. The 256-level limit itself remains **[Proposed]** (section 4).

*Cross-reference (2026-12-05):* the depth definition and the 256-level limit were subsequently owner-approved by P2-6 (section 1). Vectors D-01 to D-04b remain **[Proposed]**.

**Header and domain-identifier vectors (section 3.9) [Proposed].** Added 2026-12-04 with the owner's section 3.9 decisions. The table contains 38 vectors, H-01 to H-38, all **[Proposed]**. Under D-H10 (owner-approved 2026-12-04 and extended the same day to H-31 to H-38, section 1), H-01 to H-38, and N-10 (section 13.5), remain **[Proposed]** until their byte representations, declared lengths, expected outcomes and rule coverage have been mechanically checked and independently verified; completion of those checks does not itself approve them, and explicit project-owner approval is still required. H-31 to H-38 were added later on 2026-12-04 as documentation entries only (the owner approved recording them, not the vectors). None of these vectors is approved. Byte lengths and hex were computed by ASCII encoding arithmetic only; no implementation has exercised them, and they are not independently verified. Inputs are standalone header fields unless marked "in V-E1" (V-E1 with only the header changed). The step is the section 3.9 dispatch step that decides the outcome. Vectors whose expected outcome is integrity incident (4) assume the current approved-identifier set (exactly `F20.request_event.v1` and `F20.request_baseline_marker.v1`, section 3.9); approval of any identifier they use under B6 would change their expected outcome. A later independent review of these vectors and N-10 is recorded in section 13.10: it reported no mechanical discrepancies, classified H-29 and H-37 as unresolved and H-30 as not independently verifiable, and found that D-H10 is not yet fully satisfied. The statement above that the vectors are not independently verified describes their status before that review. The review is not owner approval, and every vector remains **[Proposed]**.

| ID | Case | Input | Expected outcome (step) |
|---|---|---|---|
| H-01 | Non-TEXT tag | in V-E1: byte 0 changed from `20` to `10` | invalid structure (1) |
| H-02 | NULL header | in V-E1: header field replaced by `01` | invalid structure (1) |
| H-03 | Empty | `20 00000000` | invalid structure (2) |
| H-04 | 7 bytes | `20 00000007 4632302e612e76` (`F20.a.v`) | invalid structure (2) |
| H-05 | 129 bytes | `20 00000081 4632302e`, then `61` repeated 122 times, then `2e7631` | invalid structure (2) |
| H-06 | Declared length exceeds the data | `20 00000014 4632302e726571756573745f6576656e742e76` (19 bytes follow, followed by end of input) | invalid structure (2) |
| H-07 | Lower-case `f` prefix | `20 00000014 6632302e726571756573745f6576656e742e7631` | invalid structure (3) |
| H-08 | Upper case after the prefix | `20 00000014 4632302e524551554553545f4556454e542e7631` | invalid structure (3) |
| H-09 | Suffix `v01` | `20 00000015 4632302e726571756573745f6576656e742e763031` | invalid structure (3) |
| H-10 | Suffix `v0` | `20 00000014 4632302e726571756573745f6576656e742e7630` | invalid structure (3) |
| H-11 | Trailing space | `20 00000015 4632302e726571756573745f6576656e742e763120` | invalid structure (3) |
| H-12 | No version | `20 00000011 4632302e726571756573745f6576656e74` | invalid structure (3) |
| H-13 | No prefix | `20 00000010 726571756573745f6576656e742e7631` | invalid structure (3) |
| H-14 | Non-ASCII `é` | `20 00000015 4632302e726571756573745fc3a976656e742e7631` | invalid structure (3) |
| H-15 | `0x00` | `20 00000015 4632302e726571756573745f6576656e742e763100` | invalid structure (3); the bytes are also prohibited by the approved primitive-wide U+0000 rule (section 3.8), and the outcome is invalid structure whichever check applies first |
| H-16 | 10-digit version | `20 0000001d 4632302e726571756573745f6576656e742e7631303030303030303030` | invalid structure (3) |
| H-17 | Component `v1` | `20 00000009 4632302e76312e7631` | invalid structure (3) |
| H-18 | Component `v01` | `20 0000000a 4632302e7630312e7631` | invalid structure (3) |
| H-19 | Component `v0` | `20 00000009 4632302e76302e7631` | invalid structure (3) |
| H-20 | Reserved name, no version (fails for the same reason as H-12, a missing version segment; documents the D-H6 rule that unversioned reserved names are malformed) | `20 00000014 4632302e636865636b706f696e745f6261746368` | invalid structure (3) |
| H-21 | Empty component | `20 00000009 4632302e2e612e7631` (`F20..a.v1`) | invalid structure (3) |
| H-22 | Component starts with a digit | `20 0000000b 4632302e316162632e7631` | invalid structure (3) |
| H-23 | Reserved name, versioned | `20 00000017 4632302e636865636b706f696e745f62617463682e7631` | integrity incident (4) |
| H-24 | Minimum length, 8 bytes | `20 00000008 4632302e612e7631` | integrity incident (4) |
| H-25 | Maximum length, 128 bytes | `20 00000080 4632302e`, then `61` repeated 121 times, then `2e7631` | integrity incident (4) |
| H-26 | Maximum version | `20 0000001c 4632302e726571756573745f6576656e742e76393939393939393939` | integrity incident (4) |
| H-27 | Component `v1a` (permitted) | `20 0000000a 4632302e7631612e7631` | integrity incident (4) |
| H-28 | Several components, reserved family | `20 00000023 4632302e696e7665737469676174696f6e5f7265636f72642e7061796d656e742e7631` | integrity incident (4) |
| H-29 | Approved identifier of the wrong expected structure type | the V-M1 bytes (actual header: the approved `F20.request_baseline_marker.v1`), decoded with the expected structure name `request_event` (D-H11), supplied by a test context that establishes a request-event structure as expected; the verifier implements both `F20.request_event.v1` and `F20.request_baseline_marker.v1` | integrity incident (D-H5, Option A); the header passes steps 1–4, and the marker payload is not parsed in that context |
| H-30 | Approved but unsupported (future template) | an approved identifier that the verifier does not implement, in a context that does not establish an expected structure; not executable until a second identifier is approved | `verification incomplete` (5) |
| H-31 **[Proposed]** | Version marker with no digits | `20 00000008 4632302e61622e76` (`F20.ab.v`) | invalid structure (3) |
| H-32 **[Proposed]** | Upper-case version marker | `20 00000014 4632302e726571756573745f6576656e742e5631` (`F20.request_event.V1`) | invalid structure (3) |
| H-33 **[Proposed]** | Wrong prefix digits | `20 00000014 4632312e726571756573745f6576656e742e7631` (`F21.request_event.v1`) | invalid structure (3) |
| H-34 **[Proposed]** | Hyphen in component | `20 0000000a 4632302e612d622e7631` (`F20.a-b.v1`) | invalid structure (3) |
| H-35 **[Proposed]** | Length prefix cut short | `20 0000`, followed by end of input | invalid structure (2) |
| H-36 **[Proposed]** | Declared length far above 128, no payload | `20 ffffffff`, followed by end of input | invalid structure (2) |
| H-37 **[Proposed]** | Approved identifier of the wrong expected structure type, in reverse | V-E1 bytes (actual header: the approved `F20.request_event.v1`), decoded with the expected structure name `request_baseline_marker` (D-H11), supplied by a test context that establishes a D27 marker structure as expected; the verifier implements both `F20.request_event.v1` and `F20.request_baseline_marker.v1` | integrity incident (D-H5, Option A); the header passes steps 1–4, and the request-event payload is not parsed in that context. This is a decoder-level test with an explicit expected-structure input; whether the scenario occurs in an actual chain-verification flow remains **[Open]**, because section 12 recomputes the D27 marker from `request_id` and it is not established whether marker bytes are ever decoded (D-H11, item 8) |
| H-38 **[Proposed]** | Component `v` (permitted), minimum length | `20 00000008 4632302e762e7631` (`F20.v.v1`) | integrity incident (4), because the identifier is syntactically valid but is not currently approved: the component `v` is permitted under D-H2, and the step-4 outcome reflects the current approved-identifier set |

### 13.7 UUID and INT64 verification (executed 2026-12-04)

**Authorization and scope.** The project owner authorized this check on 2026-12-04, limited to the UUID and INT64 primitives (section 3.5) in a disposable PostgreSQL environment. It records executed results only. It does not change the owner-approved UUID byte-order, UUID validity or INT64 definitions (section 1), and it does not approve the vectors below, the UUID payload encoding as a whole, or the rest of P1.

**Environment [Observed, disposable PostgreSQL 17.12, 2026-12-04].** One new container from the official image `postgres:17.12` pinned by digest `sha256:97fb53376be3e4fb1a8a61421daa69dcc3bf2fa39bda3259f5245f9a455af1a9`; `PostgreSQL 17.12 (Debian 17.12-1.pgdg13+1) on aarch64-unknown-linux-gnu`; server encoding `UTF8`. The container ran with no network (`--network none`), a random throwaway password, no project files mounted (its only mount was the image's own anonymous data volume) and removal on stop; it was removed after the run. No project migrations, schema or tables were used; the queries used literals only. This is **not** hosted-environment verification: hosted version, build and configuration remain unverified.

**Method.** Three sources were compared for every case:

1. **PostgreSQL:** `encode(uuid_send(x::uuid), 'hex')` and `encode(int8send(x::int8), 'hex')`, giving payload bytes without the tag.
2. **Fresh encoder:** a new Python script written for this check. It builds bytes by hand with exact integer arithmetic only (no `struct` or `uuid` module, no floating point): UUID bytes are taken from the 32 hex digits of the canonical text in order; INT64 bytes are the value modulo 2^64, emitted big-endian, after a range check. It does not import or call the earlier Python vector generator or the JavaScript implementation of section 13.1.
3. **Existing JavaScript implementation** (section 13.1), called unmodified through its exported encoders, giving tagged field bytes.

**Limitation on independence.** The fresh encoder, the existing JavaScript implementation, the original vector generator and this specification share one author. The fresh encoder is a separate implementation, but this is **not** independent-authorship verification. PostgreSQL's `uuid_send` and `int8send` are the only sources here not written by that author.

**UUID results.** Payload bytes (without the `0x10` tag). All four inputs were accepted by PostgreSQL's `uuid` type, by the fresh encoder and by the existing implementation; no version or variant check was applied, as the approved UUID validity rule requires.

| Case | Input | Expected payload (fresh encoder) | PostgreSQL `uuid_send` | Existing implementation | Match | Accepted |
|---|---|---|---|---|---|---|
| Nil UUID | `00000000-0000-0000-0000-000000000000` | `00000000000000000000000000000000` | `00000000000000000000000000000000` | `10` + same | yes | yes |
| All-`ff` UUID | `ffffffff-ffff-ffff-ffff-ffffffffffff` | `ffffffffffffffffffffffffffffffff` | `ffffffffffffffffffffffffffffffff` | `10` + same | yes | yes |
| Non-RFC version and variant (version nibble `0`, variant nibble `0`) | `12345678-9abc-0def-0123-456789abcdef` | `123456789abc0def0123456789abcdef` | `123456789abc0def0123456789abcdef` | `10` + same | yes | yes |
| Byte order (a mixed-endian GUID layout would give `33221100554477668899aabbccddeeff`) | `00112233-4455-6677-8899-aabbccddeeff` | `00112233445566778899aabbccddeeff` | `00112233445566778899aabbccddeeff` | `10` + same | yes | yes |

**INT64 results.** Payload bytes (without the `0x11` tag).

| Value | Expected payload (fresh encoder) | PostgreSQL `int8send` | Existing implementation | Match |
|---|---|---|---|---|
| 0 | `0000000000000000` | `0000000000000000` | `11` + same | yes |
| 1 | `0000000000000001` | `0000000000000001` | `11` + same | yes |
| −1 | `ffffffffffffffff` | `ffffffffffffffff` | `11` + same | yes |
| −2^63 (−9,223,372,036,854,775,808) | `8000000000000000` | `8000000000000000` | `11` + same | yes |
| 2^63−1 (9,223,372,036,854,775,807) | `7fffffffffffffff` | `7fffffffffffffff` | `11` + same | yes |

**INT64 out-of-range results.** Every case failed closed; none produced a wrapped, truncated or coerced value.

| Source | Input | Result |
|---|---|---|
| PostgreSQL text cast | `'9223372036854775808'::int8` | error: value out of range for type bigint |
| PostgreSQL text cast | `'-9223372036854775809'::int8` | error: value out of range for type bigint |
| PostgreSQL `numeric` cast | `9223372036854775808::numeric::int8` | error: bigint out of range |
| PostgreSQL `numeric` cast | `(-9223372036854775809)::numeric::int8` | error: bigint out of range |
| PostgreSQL arithmetic | `9223372036854775807::int8 + 1` | error: bigint out of range |
| PostgreSQL arithmetic | `(-9223372036854775808)::int8 - 1` | error: bigint out of range |
| Fresh encoder | 2^63, −2^63−1, 2^64, −2^64 | rejected (outside signed 64-bit range) |
| Existing implementation | 2^63, −2^63−1, 2^64, −2^64 | rejected (INT64 out of range) |

**Vectors from this check [Proposed].** Complete tagged field bytes and the SHA-256 of exactly those bytes. These are single-field digests, not structure hashes (S-8). Each digest was computed twice (`openssl dgst -sha256` and Python `hashlib`) and the two agreed. These vectors are **[Proposed]**, like every vector except U-11; passing these checks does not approve them. I-02 and I-03 reproduce the existing P-02 and P-03 bytes and digests and are listed for completeness only.

| ID | Input | Serialized bytes (hex) | SHA-256 (hex) |
|---|---|---|---|
| UU-01 | UUID nil | `1000000000000000000000000000000000` | `82830c09e49f57e034d2254494f5363ad00db13849ac383e0a05769ddc2940d6` |
| UU-02 | UUID all-`ff` | `10ffffffffffffffffffffffffffffffff` | `b5d49178dc096948a71987497e9a1ef8bd560b3145b694c0065b9513187dc067` |
| UU-03 | UUID `12345678-9abc-0def-0123-456789abcdef` (non-RFC version and variant) | `10123456789abc0def0123456789abcdef` | `f8cfaf534595b7500ce9ca1248dc85e71cf3083c5eaad85bc15ec6bfacb49634` |
| UU-04 | UUID `00112233-4455-6677-8899-aabbccddeeff` (byte order) | `1000112233445566778899aabbccddeeff` | `1298922f00fc440890b3215d06b03d70279235b01dc9c7affa852270d1e65438` |
| I-01 | INT64 0 | `110000000000000000` | `06a630fc148a94f4c50d65fd167c9b1d4fb5063e164b9e21e0db7e837476ec28` |
| I-02 | INT64 1 (same as P-02) | `110000000000000001` | `846b54b6a66b9884c29359a58ddb2a91c0e4e7cf54e2b1967f74a8d68130c916` |
| I-03 | INT64 −1 (same as P-03) | `11ffffffffffffffff` | `bfe2ee19dc21f12588ed65cec1e894a13108becfdda59a9792c61aaa0456a02b` |
| I-04 | INT64 −2^63 | `118000000000000000` | `233b013826a2285d098d1b44aeb6d3b6188fed3aab3202d1560a0cfec06093f6` |
| I-05 | INT64 2^63−1 | `117fffffffffffffff` | `7a3c650ffb679c25124469e22e92a981c27e5dd2dc1559c101207872195d16e1` |
| I-06 | encoder input 2^63 | — | encoder rejects: outside the signed 64-bit range |
| I-07 | encoder input −2^63−1 | — | encoder rejects: outside the signed 64-bit range |

**Limitations.** One disposable instance of one PostgreSQL build; hosted parity, client drivers and PostgREST were not checked. No project schema was loaded. The implementations compared share an author with this specification, so the agreement above is not independent-authorship verification. The check covered only the encodings and range behaviour listed here.

### 13.8 DECIMAL verification (executed 2026-12-04)

**Authorization and scope.** The project owner authorized this check on 2026-12-04, limited to the DECIMAL primitive (section 3.6) in a disposable PostgreSQL environment. It records executed results and adds **[Proposed]** vectors P-23 to P-29 (section 13.4) and N-14 to N-19 (section 13.5). It does not change the owner-approved DECIMAL rules (the signed `i16` scale, negative-scale default-deny, and the digit and canonical-form validation rules, section 1), and it does not approve the DECIMAL payload layout, any vector, or the rest of P1.

**Environment [Observed, disposable PostgreSQL 17.12, 2026-12-04].** One new container from the official image `postgres:17.12` pinned by digest `sha256:97fb53376be3e4fb1a8a61421daa69dcc3bf2fa39bda3259f5245f9a455af1a9`; `PostgreSQL 17.12 (Debian 17.12-1.pgdg13+1) on aarch64-unknown-linux-gnu`; server encoding `UTF8`. Before use it was confirmed to run with no network (`--network none`), automatic removal on stop, a random throwaway password, and no project files mounted (its only mount was the image's own anonymous data volume); it was removed after the run. The queries used literals and one temporary table only; no project migrations or schema were loaded. This is **not** hosted-environment verification.

**Method.**

1. **PostgreSQL observations:** for each source literal, the stored text (`::text`), `scale()`, and `numeric_send`. `numeric_send` is PostgreSQL's own binary format, not the F20 DECIMAL encoding; it was used only to read PostgreSQL's stored display scale (its `dscale` field), which agreed with `scale()` for every finite value.
2. **Fresh encoder and decoder:** a new Python script written for this check, using exact string and integer handling only (no floating point, no `decimal` or `struct` module). The encoder takes PostgreSQL's stored text: scale = number of digits after the point; digits = integer and fraction digits with leading zeros removed (`0` for zero); it rejects `NaN`, `Infinity` and `-Infinity`, rejects non-canonical source text (such as `-0.00` or `007.10`) rather than normalizing it, and rejects negative scale unless explicitly permitted. The decoder checks, in order: tag, sign byte, scale, digit length and truncation, digit bytes `0x30`–`0x39`, empty digits, leading zeros, negative zero, negative scale (default-deny) and trailing bytes. It does not import or call the earlier Python vector generator or the JavaScript implementation.
3. **Existing JavaScript implementation** (section 13.1), called unmodified: its encoder on the same stored texts, and its standalone parser on the malformed inputs.

**Limitation on independence.** The fresh encoder, the existing JavaScript implementation, the original vector generator and this specification share one author. This is **not** independent-authorship verification. PostgreSQL contributed the stored values and scales only; it does not implement the F20 DECIMAL encoding.

**PostgreSQL stored values and scales.**

| Column type | Source literal | Stored text | `scale()` | Numerically equal to |
|---|---|---|---|---|
| unconstrained | `1500.00` | `1500.00` | 2 | `1500` |
| unconstrained | `1500` | `1500` | 0 | `1500.00` |
| unconstrained | `1.5` | `1.5` | 1 | `1.50` (`1.5 = 1.50` is true) |
| unconstrained | `1.50` | `1.50` | 2 | `1.5` |
| unconstrained | `0` | `0` | 0 | `0.00` (`0 = 0.00` is true) |
| unconstrained | `0.00` | `0.00` | 2 | `0` |
| unconstrained | `-0.05` | `-0.05` | 2 | — |
| unconstrained | `10.100` | `10.100` | 3 | — |
| unconstrained | `0.000` | `0.000` | 3 | `0` |
| unconstrained | `-1500.00` | `-1500.00` | 2 | — |
| unconstrained | `-0.00` | `0.00` | 2 | no negative zero is stored |
| unconstrained | `NaN` / `Infinity` / `-Infinity` | same | NULL | accepted by unconstrained `numeric` |
| `numeric(12,2)` | `1500` | `1500.00` | 2 | typmod-forced scale |
| `numeric(12,2)` | `1.5` | `1.50` | 2 | typmod-forced scale |
| `numeric(12,2)` | `1.505` | `1.51` | 2 | rounded |
| `numeric(12,2)` | `-0.001` | `0.00` | 2 | rounded; sign not kept |
| `numeric(12,2)` | `NaN` | `NaN` | — | accepted |
| `numeric(12,2)` | `Infinity` / `-Infinity` | — | — | rejected: numeric field overflow |
| `numeric(5,-2)` | `12345` | `12300` | 0 | negative typmod rounds; stored scale 0 |
| `numeric(5,-2)` | `12350` | `12400` | 0 | stored scale 0 |
| `numeric(5,-2)` | `49` | `0` | 0 | stored scale 0 |

Numerically equal values were stored with different scales (`1.5` and `1.50`; `0`, `0.00` and `0.000`), and no stored value had a negative display scale.

**Positive and zero encodings.** Input is PostgreSQL's stored text. The fresh encoder and the existing implementation produced identical bytes for all 21 stored values, including the rejection of `NaN`, `Infinity` and `-Infinity`.

| Stored value | Sign | Scale | Digit length | Digits | Serialized bytes (hex) | Vector |
|---|---|---|---|---|---|---|
| `1500.00` | `00` | `0002` | 6 | `150000` | `1200000200000006313530303030` | P-04 (match) |
| `1500` | `00` | `0000` | 4 | `1500` | `120000000000000431353030` | P-05 (match) |
| `1.5` | `00` | `0001` | 2 | `15` | `12000001000000023135` | P-23 |
| `1.50` | `00` | `0002` | 3 | `150` | `1200000200000003313530` | P-24 |
| `0` | `00` | `0000` | 1 | `0` | `120000000000000130` | P-07 (match) |
| `0.00` | `00` | `0002` | 1 | `0` | `120000020000000130` | P-08 (match) |
| `0.000` | `00` | `0003` | 1 | `0` | `120000030000000130` | P-26 |
| `-0.05` | `01` | `0002` | 1 | `5` | `120100020000000135` | P-06 (match) |
| `10.100` | `00` | `0003` | 5 | `10100` | `12000003000000053130313030` | P-25 |
| `-1500.00` | `01` | `0002` | 6 | `150000` | `1201000200000006313530303030` | P-27 |
| `1.51` (`numeric(12,2)` from `1.505`) | `00` | `0002` | 3 | `151` | `1200000200000003313531` | P-28 |
| `12300` (`numeric(5,-2)` from `12345`) | `00` | `0000` | 5 | `12300` | `12000000000000053132333030` | P-09 (match) |
| `12400` (`numeric(5,-2)` from `12350`) | `00` | `0000` | 5 | `12400` | `12000000000000053132343030` | P-29 |

Scale is preserved: `1.5` and `1.50` (P-23, P-24) and `0`, `0.00` and `0.000` (P-07, P-08, P-26) encode differently although they are numerically equal. The digests of P-23 to P-29 were computed twice (`openssl dgst -sha256` and Python `hashlib`) and agreed. These are single-field digests, not structure hashes (S-8).

**Malformed and special-value results.** Every case failed closed in the fresh implementation; none was normalized into a valid encoding.

| Case | Input | Fresh implementation: rejection point | Existing JavaScript implementation | Vector |
|---|---|---|---|---|
| Non-digit byte | `12 00 0000 00000002 3161` | decoder: non-digit byte `0x61` | rejected (`DECIMAL_DIGITS`) | N-14 |
| Non-digit byte | `12 00 0000 00000003 312e35` | decoder: non-digit byte `0x2e` | rejected (`DECIMAL_DIGITS`) | N-15 |
| Empty digit string | `12 00 0000 00000000` | decoder: empty digit string | rejected (`DECIMAL_DIGITS`) | N-16 |
| Invalid sign byte | `12 02 0000 00000001 31` | decoder: sign byte `0x02` | rejected (`DECIMAL_SIGN`) | N-17 |
| Invalid sign byte | `12 ff 0000 00000001 31` | decoder: sign byte `0xff` | rejected (`DECIMAL_SIGN`) | N-18 |
| Negative zero | `12 01 0000 00000001 30` | decoder: negative zero | rejected (`DECIMAL_NEG_ZERO`) | N-06 |
| Leading zeros | `12 00 0000 00000003 303037` | decoder: leading zero | rejected (`DECIMAL_DIGITS`) | N-07 |
| Standalone negative scale | P-10 bytes `1200fffe00000003313233` | decoder: negative scale, default-deny | **accepted** (see below) | N-19 |
| Standalone negative scale | P-11 bytes `1201fffd000000023435` | decoder: negative scale, default-deny | **accepted** (see below) | N-19 |
| Negative scale at the encoder | sign 0, scale −2, digits `123`; sign 1, scale −3, digits `45` | encoder: negative scale not permitted by any approved structure | not exercised | — |
| `NaN` | stored `NaN` | encoder: no DECIMAL encoding | rejected (`DECIMAL_SPECIAL`) | N-04 |
| `Infinity` | stored `Infinity` | encoder: no DECIMAL encoding | rejected (`DECIMAL_SPECIAL`) | N-05 |
| `-Infinity` | stored `-Infinity` | encoder: no DECIMAL encoding | rejected (`DECIMAL_SPECIAL`) | N-05 |
| Non-canonical source text | `-0.00`, `007.10` (not produced by PostgreSQL) | encoder: rejected, not normalized | **normalized** to `0.00` and `7.10` and encoded | — |

**Negative scale: representation, rule and illustrations.** With negative scale explicitly permitted, the fresh encoder reproduced the P-10 and P-11 bytes exactly, which confirms the signed `i16` representation. With the approved default-deny rule applied, both the fresh encoder and the fresh decoder rejected them. P-10 and P-11 therefore remain illustrations of the bytes a future permitting structure version would use; they are not valid under any currently approved structure version.

**Findings about the existing JavaScript implementation.** That scratch implementation predates the negative-scale default-deny rule and the instruction not to normalize. Its standalone parser accepts negative scale, and its encoder normalizes non-canonical source text (`-0.00`, `007.10`). PostgreSQL never stores either text, so encoding of PostgreSQL-stored values was unaffected; but neither behaviour conforms to the approved rules for arbitrary inputs. The implementation is not project code and was not modified.

**Limitations.** One disposable instance of one PostgreSQL build; hosted parity, client drivers and PostgREST were not checked. No project schema or project constraints were loaded. `numeric_send` was used only to observe stored scale; it was not compared with F20 bytes, because it is a different format. The implementations compared share an author with this specification, so the agreement is not independent-authorship verification. The decoder-side rejection order is that of the fresh implementation; the specification does not fix an order, only that each case is rejected.

### 13.9 TEXT and HASH32 verification (executed 2026-12-04)

**Authorization and scope.** The project owner authorized this check on 2026-12-04, limited to the TEXT and HASH32 primitives (section 3.8), including the TEXT UTF-8 rules, in a disposable PostgreSQL environment. It records executed results and adds **[Proposed]** vectors P-30 and P-31 (section 13.4), N-20 to N-24 (section 13.5) and UT-01 to UT-10 (section 13.6), and corrects U-09's reason to the approved primitive-wide U+0000 scope. It does not approve the TEXT payload, the HASH32 payload, the well-formed UTF-8 rule, U-01 to U-10 or any new vector; their statuses remain separate and **[Proposed]**. U-11 remains owner-approved.

**Environment [Observed, disposable PostgreSQL 17.12, 2026-12-04].** One new container from the official image `postgres:17.12` pinned by digest `sha256:97fb53376be3e4fb1a8a61421daa69dcc3bf2fa39bda3259f5245f9a455af1a9`; `PostgreSQL 17.12 (Debian 17.12-1.pgdg13+1) on aarch64-unknown-linux-gnu`; server encoding `UTF8`. Before use it was confirmed to run with no network (`--network none`), automatic removal on stop, a random throwaway password and no project files mounted (its only mount was the image's own anonymous data volume); it was removed after the run. Literals only; no project schema. This is **not** hosted-environment verification; the hosted server encoding remains unverified (section 3.8).

**Method.**

1. **PostgreSQL observations:** stored UTF-8 bytes (`convert_to(t, 'UTF8')`), `octet_length` and `char_length` for each text; `convert_from(bytes, 'UTF8')` for each invalid sequence; `sha256()` of a `bytea` for a non-zero 32-byte value. These establish PostgreSQL's stored bytes and acceptance only; they do not show that any F20 serializer conforms.
2. **Fresh encoder and decoder:** a new Python script written for this check, using exact byte handling. UTF-8 is checked by a hand-written RFC 3629 validator that also applies the approved U+0000 prohibition and permits noncharacters; Python's own UTF-8 codec was run only as a secondary comparison. The TEXT decoder checks tag, length prefix, declared length against available bytes, UTF-8, then trailing bytes. The HASH32 decoder checks tag, exactly 32 bytes, then trailing bytes. It does not import or call the earlier Python vector generator or the JavaScript implementation.
3. **Existing JavaScript implementation** (section 13.1), called unmodified: its TEXT and HASH32 encoders and its standalone parser.

**Limitation on independence.** The fresh implementation, the existing JavaScript implementation, the original vector generator and this specification share one author. This is **not** independent-authorship verification.

**TEXT encodings.** Payload bytes are PostgreSQL's stored bytes; the fresh encoder and the existing implementation produced identical complete fields for every case.

| Case | PostgreSQL stored bytes | Bytes / characters | Complete TEXT field | Vector |
|---|---|---|---|---|
| Empty | (none) | 0 / 0 | `2000000000` | P-20 (match) |
| ASCII `abc` | `616263` | 3 / 3 | `2000000003616263` | P-30 |
| `café`, precomposed | `636166c3a9` | 5 / 4 | `2000000005636166c3a9` | P-17 (match) |
| `café`, decomposed | `63616665cc81` | 6 / 5 | `200000000663616665cc81` | P-18 (match) |
| `€😀` | `e282acf09f9880` | 7 / 2 | `2000000007e282acf09f9880` | P-19 (match) |
| U+10FFFF (noncharacter) | `f48fbfbf` | 4 / 1 | `2000000004f48fbfbf` | U-11 (match) |
| U+FDD0 (noncharacter) | `efb790` | 3 / 1 | `2000000003efb790` | — |

The length prefix counts bytes, not characters. PostgreSQL compared the precomposed and decomposed strings as unequal (`false`), and both were kept byte for byte; no normalization, trimming, case folding, replacement or repair occurred in any implementation.

**TEXT length-prefix boundaries.**

| Case | Input | Fresh implementation | Existing implementation | Vector |
|---|---|---|---|---|
| Exact length | `20 00000003 616263` | accepted | accepted | P-30 |
| Declared length exceeds input | `20 00000005 616263` | rejected: declared length 5 exceeds the 3 bytes available | rejected (truncated) | N-20 |
| Declared length shorter than data | `20 00000002 616263` | rejected: 1 trailing byte | rejected (trailing) | N-21 |
| Length prefix cut short | `20 000000` | rejected: truncated length prefix | rejected (truncated) | N-22 |
| Source longer than the `u32` maximum | 2^32 bytes | rejected by the encoder's explicit guard, tested with a declared length of 2^32 without allocating that memory | not executed; code inspection shows a guard rejecting lengths above `0xffffffff` | — |

A real source value of 2^32 bytes was not tested. PostgreSQL `text` values are limited to 1 GB, so a stored value cannot reach the `u32` limit.

**UTF-8 validation in complete TEXT wrappers.**

| ID | Payload | PostgreSQL `convert_from` | Fresh implementation | Existing implementation | Python codec (secondary) |
|---|---|---|---|---|---|
| UT-01 | `c080` | error: invalid byte sequence | rejected: invalid lead byte `C0` (overlong) | rejected | rejects |
| UT-02 | `e080af` | error | rejected: overlong encoding | rejected | rejects |
| UT-03 | `eda080` | error | rejected: encoded surrogate | rejected | rejects |
| UT-04 | `e282` | error | rejected: truncated sequence | rejected | rejects |
| UT-05 | `c328` | error | rejected: invalid continuation byte `0x28` | rejected | rejects |
| UT-06 | `80` | error | rejected: stray continuation byte | rejected | rejects |
| UT-07 | `f4908080` | error | rejected: code point above U+10FFFF | rejected | rejects |
| UT-08 | `f5808080` | error | rejected: invalid lead byte `F5` | rejected | rejects |
| UT-09 | `00` | error | rejected: U+0000 | **accepted** | **accepts** |
| UT-10 | `610062` | error | rejected: U+0000 at offset 1 | **accepted** | **accepts** |
| U-11 | `f48fbfbf` | accepted, unchanged | accepted | accepted | accepts |
| — | `efb790`, `efbfbe`, `f09fbfbf` (U+FDD0, U+FFFE, U+1FFFF) | U+FDD0 accepted (others observed earlier, section 13.1) | accepted | accepted | accepts |

**Library discrepancies.** Python's codec and the existing JavaScript implementation (which relies on a fatal WHATWG UTF-8 decoder) both accept U+0000, which the approved primitive-wide rule prohibits; neither can serve as the sole oracle for that rule. Both accept noncharacters, as the approved rule requires. The existing implementation predates the U+0000 rule and was not modified.

**HASH32.**

| Case | Input | Fresh implementation | Existing implementation | Vector |
|---|---|---|---|---|
| 32 zero bytes | encoder and decoder | accepted; `14` + 32 bytes `00`, unchanged | accepted, same bytes | P-21 (match) |
| Non-zero 32 bytes: SHA-256(`abc`), observed in PostgreSQL as 32 bytes `ba7816bf…15ad` | encoder and decoder | accepted; `14ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad`, unchanged | accepted, same bytes | P-31 |
| 31-byte payload | encoder | rejected: needs exactly 32 bytes | rejected | — |
| 31-byte payload | decoder | rejected: truncated (31 of 32 bytes) | rejected (truncated) | N-23 |
| 33-byte payload | encoder | rejected: needs exactly 32 bytes | rejected | — |
| 33-byte payload | decoder | rejected: 1 trailing byte | rejected (trailing) | N-24 |
| TEXT tag before 32 hash bytes | `20` + 32 bytes, read where HASH32 is expected | rejected on the tag; not reinterpreted as TEXT | covered by N-11 | N-11 |

HASH32 has no length prefix and is never converted to hexadecimal text inside the encoding; the digests of P-30 and P-31 were computed twice (`openssl dgst -sha256` and Python `hashlib`) and agreed. These are single-field digests, not structure hashes (S-8).

**Limitations and untested cases.** One disposable instance of one PostgreSQL build; hosted parity, the hosted server encoding, client drivers and PostgREST were not checked. A real 2^32-byte source value was not tested (see above). The JSON string and JSON key contexts of U-01 to U-10 were not re-run; they belong to P2. The implementations compared share an author with this specification, so the agreement is not independent-authorship verification.

### 13.10 Independent review of header vectors H-01 to H-38 and N-10

**Status.** This section records independent-review evidence for the vectors covered by D-H10 (section 1). It is **not** project-owner approval: it approves no vector, changes no decision, and all 39 vectors remain **[Proposed]**. D-H10 is not fully satisfied (see "Effect on D-H10" below), and explicit project-owner approval is still required after the outstanding verification requirements are addressed.

**Reviewer and independence.** The project owner obtained the review from a separate GPT-5.3-Codex session that, according to the project owner, had not taken part in writing this specification, creating the vectors or performing the earlier audits. The report states that the review was performed directly from this design document, without using prior audit conclusions, scratchpads or correction proposals, and that no prior authorship of these vectors was performed in the review session and no conflict was identified. The report does not state a review date, so none is recorded here.

**Distinction from earlier checks.** Earlier mechanical and semantic checks of these vectors (2026-12-04) were performed by the author of this specification and of the vectors. They are same-author checks, not independent verification, and they are not part of this review.

**Scope.** All 39 vectors covered by D-H10: H-01 to H-38 (section 13.6) and N-10 (section 13.5), reviewed from this design document. The report states that the semantic results were assessed against the approved six-step dispatch and the D-H5 conditions; it does not declare a more specific review scope.

**Results as reported.** The classifications below are the reviewer's own; none has been changed.

| Vectors | Mechanical classification | Semantic classification |
|---|---|---|
| H-01 to H-28, H-31 to H-36, H-38, N-10 | PASS | PASS (for H-23 to H-28, H-38 and N-10, conditional on the current approved-identifier set) |
| H-29 | PASS (references the V-M1 header bytes correctly; context-dependent scenario) | **UNRESOLVED**: the D-H5 outcome is correct if an expected-structure context is established, but that context mechanism is still undefined |
| H-37 | PASS (references the V-E1 header bytes correctly; context-dependent scenario) | **UNRESOLVED**: the reverse D-H5 mismatch outcome is correct if an expected-structure context is established, but that mechanism remains undefined |
| H-30 | **NOT INDEPENDENTLY VERIFIABLE**: no concrete bytes; a future template only | **NOT INDEPENDENTLY VERIFIABLE**: depends on a future approved identifier and an implementation and support matrix |

- *Mechanical:* no byte-length or hex arithmetic discrepancies were found in the explicitly specified header vectors.
- *Semantic:* dispatch outcomes were reported as mostly consistent with the approved six-step dispatch and the D-H5 conditions. No mechanical or semantic contradictions were found in the 39 vector definitions themselves.
- *Unresolved or not independently verifiable:* H-30 has no concrete bytes and is a future template; H-29 and H-37 require an external mechanism to establish the expected structure type, which is not yet defined; the step-4 outcomes of H-23 to H-28, H-38 and N-10 depend on the current approved-identifier set and would change if approvals change.

**Coverage assessment as reported.**

- Malformed identifiers: strong coverage (H-01 to H-22, H-31 to H-36).
- Unapproved identifiers: covered (H-23 to H-28, H-38, N-10).
- Approved but unsupported identifiers: template coverage only (H-30), not executable now.
- Wrong expected structure type (D-H5): covered conceptually (H-29, H-37), with the context-establishment dependency still open.
- Valid and supported structures: not represented in this 39-vector subset by an explicit acceptance vector.
- Redundancy: some malformed-version and malformed-component cases overlap (acceptable but redundant).
- Main gaps: no concrete, executable approved-but-unsupported vector, and no explicit vector showing a valid, supported header passing dispatch to step 6 within this subset.
- D-H9 (encoder-side behaviour) is not assessed by the report, so encoder-side coverage is not established by this review.

**Effect on D-H10.** The report concludes that D-H10 is not fully satisfied for H-01 to H-38 and N-10, because at least H-30 is not independently verifiable as a concrete test case and H-29 and H-37 remain dependent on an undefined context mechanism. This record does not define that mechanism, does not resolve the step 5 versus D-H5 precedence question, and does not change any vector, decision or status. All 39 vectors remain **[Proposed]**; approval of any of them requires an explicit project-owner decision after the outstanding verification requirements are addressed.

*Historical status note (2026-12-05):* At the time of this independent review, the expected-structure context mechanism was undefined. The project owner subsequently approved D-H11 on 2026-12-05 (sections 1 and 3.9), which now defines that mechanism. This later approval does not alter the reviewer's findings or classifications recorded above, and the reviewer did not evaluate D-H11; the review remains evidence about the earlier state of this document. H-29 and H-37 remain **[Proposed]**, and D-H10 remains not fully satisfied. A later independent review of the revised H-29 and H-37 definitions is recorded in section 13.11. The step 5 versus D-H5 precedence question, which this review record did not resolve when it was written, was subsequently decided by DG-3, approved by the project owner on 2026-12-05 (section 1).

### 13.11 Independent review of revised H-29 and H-37 (recorded 2026-12-05)

**Status.** This section records independent-review evidence for the revised H-29 and H-37 definitions (section 13.6). It is **not** project-owner approval: it approves no vector and changes no decision. H-29 and H-37 remain **[Proposed]**, and D-H10 is not fully satisfied. The earlier review of all 39 header vectors is recorded in section 13.10 and is not repeated here.

**Reviewer and date.** The report was provided by the project owner and recorded on 2026-12-05. It does not name the reviewer or state a review date, so neither is recorded here.

**Independence declaration as reported.** The reviewer states that they did not participate in writing D-H1 to D-H11 or the header vectors, and did not previously audit H-29 or H-37. The earlier review conclusions in section 13.10 were accessible to the reviewer, because they are part of this document, but the reviewer states that they were not relied on as authority and that the vectors were reconstructed independently from the current approved text. The reviewer claims independence from authorship and from earlier audits; the report does not claim a blind review.

**Scope.** The revised H-29 and H-37 rows of section 13.6, the V-M1 and V-E1 bytes they reference (section 13.4), D-H5 Option A, the D-H8 dispatch and D-H11 (section 3.9).

**Results as reported.** The classifications below are the reviewer's own; none has been changed.

| Check | H-29 | H-37 |
|---|---|---|
| Independence | PASS | PASS (same basis as H-29) |
| Byte reconstruction | PASS: V-M1 header reconstructed as `20 0000001e 4632302e726571756573745f626173656c696e655f6d61726b65722e7631` | PASS: V-E1 header reconstructed as `20 00000014 4632302e726571756573745f6576656e742e7631` |
| Header length | PASS: tag `0x20`; declared length 30; 30-byte identifier `F20.request_baseline_marker.v1` | PASS: tag `0x20`; declared length 20; 20-byte identifier `F20.request_event.v1` |
| Identifier grammar | PASS | PASS |
| Expected-structure input | PASS: `request_event` supplied as a structure name, separate from the serialized bytes (D-H11 item 1) | PASS: `request_baseline_marker` supplied as a structure name, separate from the serialized bytes; comparison is structure-name based |
| Dispatch steps 1–4 | PASS | PASS |
| Verifier-support assumption | PASS: both layouts assumed implemented | PASS: both layouts assumed implemented |
| D-H5 classification | PASS: expected `request_event`, actual `request_baseline_marker`, giving an integrity incident (D-H5 Option A) | PASS: expected `request_baseline_marker`, actual `request_event`, giving an integrity incident (D-H5 Option A) |
| Payload parsing | PASS: the marker payload is not parsed in that context | PASS: the request-event payload is not parsed in that context |
| Actual chain-flow applicability | **UNRESOLVED**: depends on the open decoding-flow question (D-H11 items 8 and 9) | **UNRESOLVED**: section 12 recomputes the D27 marker from `request_id`, and whether marker bytes are ever decoded is undecided |

**Conclusions as reported.**

- *H-29:* PASS for mechanical correctness and for the decoder-level semantic outcome under D-H5, D-H8 and D-H11; chain-flow applicability remains UNRESOLVED.
- *H-37:* PASS for mechanical correctness and for the decoder-level semantic outcome under D-H5, D-H8 and D-H11; applicability to actual chain verification remains UNRESOLVED.
- *Discrepancies:* none found in the revised H-29 and H-37 definitions or in their referenced bytes.

**Unresolved dependencies, as reported.** These remain **[Open]**, and this record does not resolve them:

1. the precedence between step 5 (verifier support) and the D-H5 comparison;
2. which verification flows decode serialized bytes rather than re-serializing stored values;
3. whether D27 marker bytes are actually decoded in chain verification.

**Decoder-level verification versus chain-flow representativeness.** The report independently verifies H-29 and H-37 as decoder-level test cases, with an explicit expected-structure input and the stated verifier-support assumption. It does not show that either scenario occurs in an actual chain-verification flow; that remains UNRESOLVED, especially for H-37. Nothing here records actual chain-verification behaviour as independently verified.

**Effect on D-H10.** This review addresses decoder-level independent verification of H-29 and H-37 only. H-30 remains not independently verifiable (section 13.10), the chain-flow questions above remain open, and explicit project-owner approval is still required before any vector is approved. D-H10 is not fully satisfied, and H-29 and H-37 remain **[Proposed]**.

*Historical status note (2026-12-05):* Unresolved dependency 1 above, the precedence between step 5 and the D-H5 comparison, was subsequently decided by DG-3 (section 1). The reviewer's findings and classifications are unchanged, dependencies 2 and 3 remain **[Open]**, H-29 and H-37 remain **[Proposed]**, and D-H10 remains not fully satisfied. The reconstruction-based verification direction approved on 2026-12-05 (section 1) later made stored structured values the source for verifying protected events; it does not decide whether any flow decodes serialized bytes or whether D27 marker bytes are decoded, so dependencies 2 and 3 remain open.

## 14. Production rollout constraints

Some of these constraints have approved design directions, but none is implemented or verified. Production activation cannot proceed while any required constraint remains unmet.

> **Production activation blocker: mutable `actor_user_id` (B5) [Owner-approved 2026-12-04: direction decided; remains a blocker until implemented and verified].**
> `workflow_events_actor_user_id_fkey … ON DELETE SET NULL NOT VALID` (`20261015140000_f6_automated_record_linking.sql:35-37`; inventory gaps G3 and G4) lets deletion of an auth user rewrite `actor_user_id` on hashed events. Because hashes cover values as stored (D119(5)), every affected event would then fail verification and appear tampered. The serialization format cannot and does not solve this: encoding the actor differently would hide a real change to a protected record. It must be resolved through the append-only and foreign-key work before production activation.
> B5 (section 1), following D3 and D263(5), decides that the foreign key is removed and `actor_user_id` stays a UUID that account deletion never changes. The foreign key still exists until a migration removes it (FU7); hosted state is unverified; and the `request_id ON DELETE CASCADE` hazard (G2, G4) is separate and unresolved.

Other constraints:

| Constraint | Status |
|---|---|
| U3: activate chains, positions and the first hashed version together (option a) or allow an unhashed sequenced period (option b) | **[Owner-approved 2026-12-04]**: option (a), through inert deployment and one coordinated activation switch with checkpointing (B8) and the other prerequisites ready; no sequenced-but-unhashed protected events (section 1). Direction only; not implemented. U6, FU38 and FU70 remain open |
| B8: whether external checkpointing must exist before activation | **[Owner-approved 2026-12-04]**: required before production activation; first external anchor at or immediately after activation; later outages handled under D128(5), D138(6) and D42, with events after the latest checkpoint explicitly unanchored (D31); no `verified` status before anchoring (D39) (section 1). A production-activation prerequisite; not implemented. FU10, FU11, FU12, FU39, FU40 and FU42 remain open |
| B3: hash computation location | **[Owner-approved 2026-12-04]**: inside the trusted database-side append mechanism, in the same transaction as the event insertion (section 1). Design decision only; not implemented |
| B4: hash storage representation (required for tombstones, section 10) | **[Owner-approved 2026-12-04]**: `bytea`, exactly 32 raw bytes, for event hashes, any per-event previous hashes and the chain head's last hash; lowercase hex only for presentation and export (section 1). Representation only; per-row previous-hash storage, historical rows and tombstone storage remain open; not implemented. Per-row previous-hash storage was subsequently decided on 2026-12-05 (section 1); historical rows and tombstone storage remain open |
| 4B: `operation_id` generation and propagation (D307, D312) must be delivered so B9 can be met without failing every operation | **[Open]** |
| D311(9) enforcement distinguishing historical NULLs from newly missing identities | **[Open]** (FU64, FU70) |
| All writers switch to the append path in one rollout step (design §10, §13) | **[Open]** (FU70) |
| Approved-version list and vectors retained before the first protected event (B6) | Required by B6; mechanism **[Open]** |
| U6: D27 marker materialization timing | **[Open]** |
| Hosted database server encoding is `UTF8` (section 3.8); the disposable 17.12 instance used `UTF8`, the hosted database has not been checked | **[Open]** verification requirement; must be confirmed before production activation |

---

## 15. Open decisions, dependencies and deferred topics

### 15.1 Proposed defaults grouped for owner review

| Batch | Proposed defaults (sections) | Decides |
|---|---|---|
| **P1 Primitive encoding** (boundary with P2 **[Owner-approved 2026-12-04]**, section 1) | tagged fields; big-endian; `u32` lengths; tag table except `0x30` and `0x40`–`0x46` (P2); INT64; DECIMAL as sign + signed `i16` scale + ASCII digits with the stored-scale, zero and rejection rules; TIMESTAMP as signed INT64 µs since 1970 UTC with pre-epoch, conversion and infinity rules; ABSENT invalid in fixed layouts and fail-closed on invalid tags; TEXT as raw UTF-8; HASH32; NULL/ABSENT tags; `F20.<structure>.v<N>` identifiers; SHA-256 over the plain concatenation (3.1–3.10). Within P1, the U+0000 prohibition, negative-scale default-deny, tag immutability, the signed `i16` DECIMAL scale representation and the TIMESTAMP design (representation, range, `timestamptz`-only scope, exact arithmetic and fail-closed validation), the UUID validity rule (any 16 bytes), the DECIMAL digit and canonical-form validation rules, the tagged-field structure, big-endian byte order and `u32` length-prefix rules, and the primitive tag assignments (`0x00`, `0x01`, `0x10`–`0x14`, `0x20`) with the NULL/ABSENT semantics, the UUID byte-order definition (canonical text-form order, RFC 9562), the INT64 payload encoding (signed big-endian `i64`, full range, exact arithmetic, out-of-range values fail closed), the complete DECIMAL payload encoding (`0x12`, sign, signed `i16` scale, `u32` digit length, ASCII digits), the complete TEXT payload definition (`0x20`, `u32` byte length, exact UTF-8 bytes, RFC 3629 validation, U+0000 prohibited, noncharacters permitted), the complete HASH32 payload definition (`0x14`, exactly 32 raw bytes, no length prefix, never hex), the complete UUID payload definition (`0x10`, exactly 16 raw bytes, canonical byte order, never text, every pattern valid), the header and domain-identifier decisions D-H1 to D-H9 (section 3.9), and the SHA-256 input decisions S-1 to S-10 (section 3.10, for the two P3-approved structures only) are **[Owner-approved 2026-12-04]** (section 1). S-1 to S-10 approve only the section 3.10 SHA-256 input rule for `F20.request_event.v1` and `F20.request_baseline_marker.v1`. P1 as a batch remains **[Proposed]**, and any P1 material not individually owner-approved remains **[Proposed]**; P2 remains **[Proposed]** (next row) | The shared standard required by B1 |
| **P2 JSONB canonicalization** (boundary with P1 **[Owner-approved 2026-12-04]**, section 1) | JSON tags `0x30` and `0x40`–`0x46`; bytewise UTF-8 key order; duplicate-key rejection; nesting-depth restrictions, including the 256-level limit; stored-scale numbers; JSON null versus absent key (3.3, 3.4, 4) | FU8 key-ordering rule. P2-1 to P2-6 **[Owner-approved 2026-12-05]** (section 1); the J-, K- and D-vectors remain **[Proposed]** |
| **P3 Request event v1 and D27 marker** **[Owner-approved 2026-12-04]** for sections 5 and 6.1 (section 1) | field list and order with `operation_id` at position 6 and `chain_id` at position 1; validation rules; marker = header + `request_id` (approved); no stored D27 record in v1 (6.2; still a recommendation, open under FU38) | FU8 field order (settled); part of FU38 (storage still open); gate for U3 (met) |
| **P4 Verification and governance mechanics** | stored-versus-hashed check; staging exclusions; tombstone verification analysis; verifier requirements; vector set and its independent reproduction; proposed registry (7, 8, 10–13) | Mechanics under B6; feeds FU5, FU6, FU42 |

### 15.2 Dependencies

```
P1 ──► P2 ──► P3 (layouts approved 2026-12-04; P1 primitive encodings and the section 3.10 input rule owner-approved, see section 15.3; P2 encodings proposed until P2-1 to P2-6 were owner-approved on 2026-12-05, section 1) ──► U3 (direction decided 2026-12-04)
P1 ──► FU42, FU55, FU56, FU64 layouts (deferred; reuse of the P1 primitive encodings per B1; each structure's hashing requirement is defined in its own approved version under B6, S-4)
B4 (decided 2026-12-04: `bytea`, 32 bytes; representation only) ──► tombstone verification (section 10) and verifier step 3
B3 (decided 2026-12-04: database-side append) ──► where the stored-versus-hashed check runs
4B (D307, D312) ──► B9 can be satisfied in production
B5 (decided 2026-12-04: remove the actor foreign key, per D3 and D263(5); not implemented) ──► production activation (blocker until removed and verified)
U6 ◄──► FU38 storage of the D27 marker
```

### 15.3 Still open or deferred

*Historical status note (2026-12-04):* Earlier records and status lines that describe the section 3.10 SHA-256 input rule as **[Proposed]** were accurate when written. S-1 to S-10 approved that rule on 2026-12-04 for the two P3-approved structures. P1 as a batch and P2 remain **[Proposed]**.

- **[Owner-approved 2026-12-04]** B3, hash computation inside the trusted database-side append mechanism (section 1); design decision only, not implemented.
- **[Owner-approved 2026-12-04]** B4, hash storage representation as `bytea` of exactly 32 bytes (section 1); representation only, not implemented. Per-row previous-hash storage, historical-row handling and tombstone storage stay open.
  *Cross-reference (2026-12-05):* Per-row previous-hash storage was subsequently decided by the per-event previous-hash preservation decision (next entries); historical-row handling and tombstone storage stay open.
- **[Owner-approved 2026-12-04]** B5, removal of the `actor_user_id` foreign key with the UUID retained, per D3 and D263(5) (section 1); not implemented. FU7 mechanics, D17 UUID erasure handling, insert-time actor validation, hosted-state verification and the G2/G4 `request_id` cascade hazard stay open.
- **[Owner-approved 2026-12-04]** B8, external checkpointing required before production activation (section 1); a prerequisite, not implemented. Provider, signing, key custody, storage, interval and manifest format (FU10, FU11, FU12, FU39, FU40, FU42) stay open.
- **[Owner-approved 2026-12-04]** P3, the request-event v1 layout (section 5) and the D27 marker v1 layout (section 6.1) (section 1); design approval only. Their P1 and P2 encodings stay proposed.
  *Cross-reference (2026-12-04):* The P1 primitive encodings used by the two P3-approved layouts have since been individually owner-approved (section 1). P1 as a batch remains **[Proposed]**, and the JSONB encoding (P2) remains **[Proposed]**.
  *Cross-reference (2026-12-05):* The JSONB encoding (P2) was subsequently owner-approved by P2-1 to P2-6 (section 1).
- **[Owner-approved 2026-12-04]** P1/P2 scope boundary (section 1): JSON tags, key ordering, duplicate-key rejection and nesting depth (including the 256-level limit) belong to P2; everything else in section 3 belongs to P1. Scope only; P1 and P2 both remain **[Proposed]**.
  *Cross-reference (2026-12-05):* The P2 rules were subsequently owner-approved, to the extent stated, by P2-1 to P2-6 (section 1); the boundary is unchanged.
- **[Owner-approved 2026-12-04]** P1 primitive rules (section 1): U+0000 prohibited primitive-wide in TEXT, JSON string and JSON key bytes (section 3.8); negative DECIMAL scale default-deny unless an approved structure version explicitly permits it (section 3.6). The rest of P1, and all of P2 including the 256-level limit, remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 tag-immutability rule (sections 1 and 3.3): approved tag semantics are immutable; any change in meaning, accepted bytes or decoding behaviour needs a new tag under B6. No new tag is assigned; the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 signed `i16` DECIMAL scale representation (sections 1 and 3.6): scale stays a signed big-endian `i16`; negative scale stays default-deny, permitted only where an approved structure version says so (none currently does). Representation only; the rest of the DECIMAL encoding, the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 TIMESTAMP design (sections 1 and 3.7): signed big-endian `i64` microseconds since the Unix epoch; accepted range −210,866,803,200,000,000 to 9,223,372,036,854,775,807; `timestamptz` only; exact integer conversion; fail-closed rejection of infinities and out-of-range values. Vectors T-01 to T-06 and P-12 to P-16 keep their existing status; the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 UUID validity rule (sections 1 and 3.5): any 16-byte value is valid, with no version or variant checks; nil and all-`ff` UUIDs are valid; exact bytes preserved; serialization only. The UUID payload encoding and P-01 are unchanged; the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 DECIMAL digit and canonical-form validation rules (sections 1 and 3.6): ASCII `0x30`–`0x39` digits only; no empty digit string; no leading zeros except zero as exactly `0`; no negative zero; sign byte exactly `0x00` or `0x01`; stored scale preserved; negative scale default-deny. Payload structure and all vectors unchanged; the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 tagged-field structure, byte order and length-prefix rules (sections 1, 3.1, 3.2 and 3.4): header then fixed version-defined fields; one-byte tag per field, position identifies the field; big-endian integers; `u32` byte-count length prefixes; tag checked before payload; truncation and trailing bytes invalid, with no separate length-mismatch condition. Tag values, payloads and vectors unchanged; P2 JSON tags and rules, section 3.3 tag assignments, the header grammar, the SHA-256 input rule, the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 primitive tag assignments and NULL/ABSENT semantics (sections 1, 3.3 and 3.4): `0x00` ABSENT, `0x01` NULL, `0x10` UUID, `0x11` INT64, `0x12` DECIMAL, `0x13` TIMESTAMP, `0x14` HASH32, `0x20` TEXT; NULL and ABSENT valid only where an approved layout explicitly permits them, never inferred; ABSENT invalid in fixed layouts. The P2 tags `0x30` and `0x40`–`0x46`, payload definitions still labelled **[Proposed]**, the header grammar, the SHA-256 input rule and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 UUID byte-order definition (sections 1, 3.3 and 3.5): the 16 bytes follow the 32 hex digits of the canonical text form (RFC 9562), matching `uuid_send`; no mixed-endian field swapping. The UUID payload encoding as a whole, the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 INT64 payload encoding (sections 1 and 3.5): `0x11` + exactly 8 bytes, signed two's-complement big-endian, full range −2^63 to 2^63−1, exact integer arithmetic, out-of-range values fail closed (never wrapped, truncated or coerced); structure-specific constraints such as sequence ≥ 1 stay with each layout. No vectors added or changed; the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 DECIMAL payload encoding (sections 1 and 3.6): `0x12`, one-byte sign, signed big-endian `i16` stored scale, `u32` digit-byte length, ASCII digits of the unscaled absolute value; stored scale preserved; negative scale default-deny; non-canonical and special values fail closed. Subject to tag immutability. All DECIMAL vectors remain **[Proposed]**; JSON-number use (`0x43`) stays in P2; the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 TEXT payload definition (sections 1 and 3.8): `0x20`, `u32` byte-length prefix, exact stored UTF-8 bytes with no normalization, RFC 3629 validation, U+0000 prohibited primitive-wide, noncharacters permitted, malformed or unrepresentable lengths fail closed. Subject to tag immutability. Vectors remain **[Proposed]** except U-11; the RFC 3629 rule's JSON contexts stay in P2; HASH32, the rest of P1 and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 HASH32 payload definition (sections 1 and 3.8): `0x14` + exactly 32 raw bytes; no length prefix; never hex; every 32-byte pattern valid; shorter or longer payloads fail closed; never reinterpreted as TEXT. Subject to tag immutability. Vector statuses unchanged; the UUID payload as a whole, the header and grammar, the SHA-256 input rule, P1 as a batch and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 UUID payload definition (sections 1 and 3.5): `0x10` + exactly 16 raw bytes; no length prefix; canonical byte order matching `uuid_send`, no mixed-endian swapping; never 36-character text; every 16-byte pattern valid, no version or variant checks; truncation fails closed; trailing bytes fail enclosing-structure validation. Subject to tag immutability. New vectors N-25 to N-27 and all other vectors except U-11 remain **[Proposed]**; the header and grammar, the SHA-256 input rule, P1 as a batch and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** P1 header and domain-identifier decisions D-H1 to D-H9 (sections 1 and 3.9): character set and grammar; multiple components with version-shaped components prohibited; versions 1 to 999999999; 8 to 128 bytes; expected-type mismatch is an integrity incident (Option A); reserved names not approved; cross-references beside sections 5 and 6.1; six-step dispatch; encoders emit only approved, implemented identifiers. Unsupported-version continued checks and the registry's publication, location and anchoring remain **[Open]**; H-01 to H-38 and N-10 remain **[Proposed]** (D-H10 is owner-approved; see the next entry); the SHA-256 input rule, P1 as a batch and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** D-H10, header-vector approval and verification gate (sections 1, 3.9 and 13.6; scope extended on 2026-12-04 from H-01 to H-30 to H-01 to H-38): H-01 to H-38 and N-10 remain **[Proposed]** until their byte representations, declared lengths, expected outcomes and rule coverage have been mechanically checked and independently verified; completion of those checks does not itself approve them, and explicit project-owner approval is still required. The gate is approved; the vectors are not.
- **[Owner-approved 2026-12-05]** D-H11, expected-structure context for decoder dispatch (sections 1 and 3.9): an optional expected-structure input naming exactly one structure (structure name, not full identifier), established independently of the bytes decoded; chain verification must supply it wherever its verification position establishes one, and is responsible for detecting a missing required expectation; context-free decoding may omit it; malformed, unapproved, ambiguous or missing-required expectations (ambiguity concerns the input itself; several approved versions sharing one structure name do not make it ambiguous) are caller or configuration errors that fail closed (never `verified`) and are reported separately from integrity findings and `verification incomplete`. Approved 2026-12-05 exactly as written in section 3.9; design approval only, not implemented. D-H5, D-H8, D-H9 and the six-step dispatch are unchanged. Still **[Open]**: the status name for caller or configuration errors and its relationship to the verification-status model; the step 5 versus D-H5 precedence; and which verification flows decode serialized bytes rather than re-serializing stored values, including whether D27 marker bytes are ever decoded (H-37). H-29, H-30 and H-37 keep their existing statuses, and all 39 header vectors remain **[Proposed]**.
  *Cross-reference (2026-12-05):* The step 5 versus D-H5 precedence listed above as **[Open]** was subsequently decided by DG-3 (section 1). The other items listed as **[Open]** remain open; the reconstruction-based verification direction (section 1) makes stored structured values the verification source for protected events but does not decide whether any flow decodes serialized bytes.
- **[Owner-approved 2026-12-04]** P1 SHA-256 input decisions S-1 to S-10 (sections 1 and 3.10): header then every layout field in order, with all tag bytes, payload bytes and payload-level prefixes and counts; no outer framing; applies to `F20.request_event.v1` and `F20.request_baseline_marker.v1` only, with future structures defining their own hashing under B6; header-first domain separation; SHA-256, 32 raw bytes, `bytea`, HASH32 when embedded, hex for presentation only; values as stored (D119(5), D137(3)); standalone-field digests are not structure hashes; tombstones keep their original hash. Section 7, V-M1, V-E1 and V-E2 remain **[Proposed]**; tombstone serialization remains **[Open]** (FU5, FU6); deferred-structure hashing remains **[Deferred]**; P1 as a batch and all of P2 remain **[Proposed]**.
- **[Owner-approved 2026-12-04]** U3, option (a) through option C: chain IDs, positions, previous hashes and event hashes activated together by one coordinated switch after inert deployment (section 1); direction only, not implemented. U6, FU38 and FU70 stay open.
- **[Owner-approved 2026-12-05]** Per-event serialization identifier design direction (section 1): each protected event retains its complete, originally assigned serialization identifier; historical identifiers and their serialization implementations remain available indefinitely; verification uses the originally assigned identifier when reconstructing canonical bytes and comparing against the original stored hash. Direction only: whether serialized bytes or structured values are stored (including "Option B") is not approved, and no schema, migration or implementation is approved.
  *Cross-reference (2026-12-05):* Reconstruction-based verification was subsequently approved as a separate design direction (next entries); whether serialized bytes are also persisted remains undecided.
- **[Owner-approved 2026-12-05]** A-1 to A-3, per-event serialization identifier (section 1): recorded as part of the protected event's own record, under the same protections (A-1); written by the trusted append mechanism in the same transaction as the hash and insertion, from the encoder's exact header bytes, never written or updated afterwards, failing closed otherwise (A-2); exact bytes preserved, with byte-exact comparison and no transformation (A-3). No schema, column type or migration is approved (FU13).
- **[Owner-approved 2026-12-05]** DG-1 to DG-6, downgrade protection (section 1): the authoritative verifier implements every approved identifier in its scope (DG-1); no emission before the authoritative verifier implements it (DG-2); the D-H5 comparison applies before and regardless of step 5 (DG-3); other verifiers report `verification incomplete` under D119(9) with an unsupported-identifier reason (DG-4); cross-check against protected prior verification records (DG-5); manifest identifier information to be considered when FU42 is designed, with D24 unchanged (DG-6).
- **[Owner-approved 2026-12-05]** Reconstruction-based verification direction (section 1): verification reconstructs canonical serialized bytes from the protected event's stored structured values using its originally assigned serialization identifier, recomputes the hash and compares it with the original stored hash; persisted serialized bytes are not required as the verification source. Direction only: no database type, column definition, schema, migration, storage mechanism or implementation is approved; whether serialized bytes are also persisted, whether the previous hash is stored per event or derived, and which values must be preserved remain undecided.
- **[Owner-approved 2026-12-05]** Per-event previous-hash preservation (section 1): the exact 32-byte previous hash used in each protected request event's canonical serialization is stored as part of that event's own protected structured values, obtained by the trusted append mechanism from the chain registry head in the same transaction as sequence allocation, hashing and insertion; verification uses it to reconstruct canonical bytes but independently compares it with the predecessor's retained event hash or, for a chain's first event, the applicable marker hash; a missing or malformed value fails closed. No column, storage type, schema, migration or implementation is selected (FU13); tombstone retention remains subject to FU5 and FU6.
- **[Owner-approved 2026-12-05]** P2-1 to P2-6, JSON serialization for request_event version 1 (section 1): the stored JSON value after storage normalization is serialized, not the input text (P2-1); tags `0x30` and `0x40`–`0x46` and their layouts (P2-2); unsigned bytewise UTF-8 key order with decoder rejection of out-of-order or duplicate keys (P2-3); TEXT byte rules for JSON strings and keys (P2-4); DECIMAL payload with stored scale, no negative scale, negative zero, NaN or infinity (P2-5); depth definition and fixed 256-level limit, failing closed (P2-6). FU13, the verifier's read path, metadata allowlists, total-size limits, NaN-like string policy and the top-level object-only question remain open; the J-, K- and D-vectors remain **[Proposed]**.
- **[Owner-approved 2026-12-05]** V-1 to V-4, verifier independence (section 1): any verifier implements canonical serialization, SHA-256 hashing and chain-linkage comparison itself, separate from the trusted append mechanism, without obtaining bytes, hashes or linkage conclusions from database-side serialization or hashing functions (V-1); the retrieval channel remains open, retrieved values must be exact and the verifier validates them itself (V-2); trust rests on hash recomputation, independent linkage checks and external checkpoints, not the retrieval mechanism (V-3); writer-side post-insert checks are trusted writing, not independent verification (V-4). Sections 7 and 12 remain **[Proposed]**; no retrieval architecture, schema or implementation is approved.
- **[Owner-approved 2026-12-05]** RC-1 to RC-13, verifier exact-representation contract (section 1): the verifier receives the recorded identifier, layout fields 1–11 and the stored event hash, never database-computed bytes, hashes or linkage results (RC-1); explicit presence, with SQL NULL distinct from omitted, empty, JSON `null` and default values (RC-2); exact identifier bytes through a byte-transparent carrier (RC-3); UUIDs as 16 bytes or strictly decoded canonical 8-4-4-4-12 text in either hex case, without version or variant checks (RC-4); exact signed 64-bit integers (RC-5); exact UTF-8 TEXT bytes or fatal decoding (RC-6); exact microsecond timestamps, preferably integer with a declared epoch, any text form covering the full range with an explicit UTC offset and at most six fractional digits (RC-7); 32-byte hashes, with strictly decoded lossless transport encodings permitted but not as stored representation (RC-8); exact JSON numbers, strings, keys, order and null/absent distinction, exponent forms accepted only where the exact stored value and scale are recoverable, with P2-3 and P2-6 applied by the verifier (RC-9); no channel-side filtering, repair, validation or reordering relied on, with the verifier ordering by sequence and checking linkage itself (RC-10); excluded values never hashed (RC-11); contract violations fail closed, status name **[Open]** (RC-12); expected structure, request and chain identity from verification context, not the row (RC-13). No retrieval channel, schema, storage mechanism or implementation is approved; FU13 and the verifier's identity, scope and execution location remain open; sections 7 and 12 remain **[Proposed]**.
- **[Owner-approved 2026-12-05]** VR-1 to VR-5, verifier retrieval architecture (section 1): direct PostgreSQL connection from a process separate from the application and the trusted append mechanism; retrieval returns stored values only, with serialization, hashing, validation and linkage checks in the verifier (VR-1); a dedicated role with only the necessary `SELECT` privileges and no write privileges, RLS kept enabled with a verifier-specific read policy, and never `postgres`, `service_role`, migration or application credentials (VR-2); each chain and its registry facts read in one `REPEATABLE READ READ ONLY` transaction (VR-3); RC-1 to RC-13 transport with no lossy driver conversion and UTF-8 client encoding confirmed (VR-4); disposable-database tests must pass, and hosted feasibility is checked only with explicit owner authorization, neither yet performed (VR-5). Retrieval channel only: no schema, column type, migration, role or policy text, implementation or hosted access is approved. Role name and creation, the exact policy and grants, credential custody, pooler use, snapshot scope across chains, retention of retrieved inputs, verifier identity, language, location and ownership, FU62, FU5, FU6, FU38, RC-12 status naming, audit logging of verifier reads and transaction-length limits remain **[Open]**.
- **[Owner-approved 2026-12-05]** PE-1 to PE-5, FU13 protected-event column specification (section 1): `chain_id` `uuid`, `chain_sequence` `bigint`, `previous_hash` `bytea`, `event_hash` `bytea`, `serialization_identifier` `bytea` and `operation_id` `uuid` (D306) (PE-1); a protected event is identified by `chain_id IS NOT NULL`, historical rows have all five protected columns NULL, an all-or-none invariant applies to them, no marker column is required, and the verifier fails closed on partial or malformed protected records and checks chain membership against trusted registry information (PE-2); 32-byte hashes, `chain_sequence >= 1`, unique `(chain_id, chain_sequence)`, non-NULL `operation_id` on every protected event, `operation_id` not unique and not required to be NULL on unprotected rows, historical NULLs preserved without backfill, exact identifier bytes preserved (PE-3); `bytea` identifier with grammar and approved-value validation by the verifier, the proposed 8–128 byte check being defense in depth (PE-4); new events must be protected after activation, while the `NOT VALID` constraint, its implementation and timing (FU70, U3) and D194 detection remain **[Open]** (PE-5). Design decision only: no migration, schema change, role, grant, policy, function or code is authorized; FU62, the verifier role and policy (FU50), the append function, `operation_id` propagation, immutability enforcement, persisted serialized bytes, FU5, FU6, FU7 and migration and hosted deployment remain open.
- **[Owner-approved 2026-12-05]** RG-1 to RG-7, FU62 minimum protected-chain registry (section 1): table `request_event_chains` with `chain_id` `uuid` (primary key), `request_id` `uuid`, `predecessor_chain_id` `uuid` (NULL only for a first chain), `chain_state` `text`, `baseline_marker_id` `uuid` (NULL for a first chain), `head_sequence` `bigint` (nonnegative; zero means no events) and `head_hash` `bytea` (exactly 32 bytes) (RG-1); `head_hash` is the next event's `previous_hash`, the baseline-marker hash at sequence zero, kept on the registry row and never NULL, and is observed stored state, not a checkpoint (RG-2); states `active` and `frozen` only, frozen chains permanently closed (RG-3); `ON DELETE RESTRICT` to `financial_requests(id)` (RG-4); integrity requirements R1 to R7, including at most one successor per chain, one first chain and at most one active chain per request, and the composite foreign key from `workflow_events (chain_id, request_id)` (RG-5); lifecycle representations, including D129(11)'s final sequence 0 (RG-6); verifier reads of registry lineage and events in one `REPEATABLE READ READ ONLY` transaction, independent checks, RC-13 identity from context and registry, and the registry's own protection (D152, D172) stated as an unresolved limitation of any real-schema proof (RG-7). Design decision only: no migration, table, constraint, index, foreign key, role, grant, policy, function or code is authorized. Registry protection, serialization and checkpoint representation (FU42), the routing-reference column, U6, FU38 marker storage, FU5, FU6, additional states, U13, VR-2, migration authorization, FU70 and hosted infrastructure remain open.
- **[Owner-approved 2026-12-05]** VA-1 to VA-6, verifier access design (section 1): NOLOGIN privilege role `f20_chain_verifier` and separate LOGIN identity `f20_chain_verifier_login`, joined by `GRANT … WITH INHERIT TRUE, SET FALSE, ADMIN FALSE`, with no relation to `anon`, `authenticated`, `service_role` or `authenticator` (VA-1); every `workflow_events` row is visible to the verifier, including historical, partial, malformed and unexpectedly unprotected rows, without column-value filtering (VA-2, H1); only `USAGE` on `public` and table-level `SELECT` on `public.workflow_events` and `public.request_event_chains` (VA-3); additive permissive `USING (true)` SELECT policies for the privilege role on both tables, with existing authenticated-user policies unchanged and actual behaviour still to be proven (VA-4); `TEMPORARY` through `PUBLIC` accepted as a residual, mitigated by schema-qualified relations (VA-5); separate from the FU50 writing identity (VA-6). Design only: no DDL, role, grant, policy, proof-only disposable DDL or implementation is authorized. Credentials, hosted access, connection mode, TLS, network restrictions, read auditing, limits, deployment, U13 registry privileges and the real-schema proof remain **[Open]**; the D152 and D172 limitation stands.
- **[Open]** Per-event identifier and downgrade-protection details (section 1): the authoritative verifier's identity, verification scope and execution location; the verifier's retrieval channel and architecture (V-2); the DG-1 alert mechanism and thresholds (FU47); how verification records capture identifiers (FU45, FU49); tombstone retention of the identifier and DG-5 for tombstoned events (FU5, FU6); FU13 schema, column type and migration; how D-H8 steps 1 and 2 apply to a stored identifier; the outcome for a missing or malformed stored identifier; how protected events are distinguished from pre-protection rows; the meaning of "adopted" under D119(8); the reported outcome, beyond failing closed, for a missing or malformed stored previous-hash value. FU42 remains **[Deferred]**, and D24 is unchanged.
  *Cross-reference (2026-12-05):* the verifier's retrieval channel and architecture listed above were subsequently selected by VR-1 to VR-5 (section 1); the open sub-decisions listed in the VR-1 to VR-5 entry remain **[Open]**, and the other items above are unchanged.
  *Cross-reference (2026-12-05):* the FU13 column names and types listed above were subsequently approved by PE-1 to PE-5 (section 1); FU13's migration and the other items above remain **[Open]**.
  *Cross-reference (2026-12-05):* the verifier role and access controls were subsequently approved as a design decision by VA-1 to VA-6 (section 1); the authoritative verifier's identity, verification scope and execution location, and the other items above, remain **[Open]**.
- **[Open]** U6, FU38 (D27 storage; successor marker layout), FU8 (JSONB key-ordering rule until P2 approval, now decided by P2-3 on 2026-12-05; field order settled by P3), FU5/FU6 (tombstone fields), 4B propagation, D311(9) enforcement, B6 registry mechanism and publication location.
- **[Deferred]** FU42 manifests and checkpoint batches; FU55 investigation-record layouts; FU56 investigation marker; FU52 record-type list; FU60 record and reference structures; FU64 fingerprints; FU62 registry; FU65/FU66 specification and governance records; FU69 event content.
  *Cross-reference (2026-12-05):* the minimum registry table, columns, head and integrity requirements of FU62 were subsequently approved as a design decision by RG-1 to RG-7 (section 1); the registry's serialization, protection and checkpoint representation and the rest of FU62 remain as listed.
- **[Open], unrelated to 4D:** U21b, the numeric retry deadline.

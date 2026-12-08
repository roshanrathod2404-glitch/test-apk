# SmartFit Wellness Firestore Security Specification (Phase 0)

## 1. Data Invariants

1. **Zero Privilege Escalation (`/admins`, `/users`)**: A verified signed-in user (`email_verified == true`) may only create or read their own `/users/{uid}` document and cannot grant themselves admin privileges. Admin privilege (`isAdmin()`) requires either an existing `/admins/{uid}` document or verified bootstrapped admin email (`roshanrathod2404@gmail.com` with `email_verified == true`).
2. **PII Isolation (`/users/{uid}`, `/customers/{customerUid}`, `/coachProfile/primary`)**:
   - All `get`, `list`, `create`, `update`, and `delete` operations require `isVerifiedUser()` (`request.auth != null && request.auth.token.email_verified == true`).
   - Standard users may NEVER list `/users`, `/customers`, `/admins`, `/groups`, or `/adminReminders`.
   - `/users/{uid}` and `/customers/{customerUid}` `get` are strictly restricted to `isOwner(uid)` or `isAdmin()`.
   - Standard users list ONLY their own records (`resource.data.uid == request.auth.uid` for `/customers` and `resource.data.customerUid == request.auth.uid` for `/reports`).
   - Coach availability and phone in `/coachProfile/primary` exclude sensitive email/PII and allow `get` only to verified signed-in users on document `'primary'`, writable exclusively by `isAdmin()`.
3. **Master Gate on Subcollections (`/customers/{customerUid}/messages`, `/groups/{groupId}/messages`)**:
   - Customers cannot create messages inside `/customers/{customerUid}/messages` if parent `/customers/{customerUid}` does not exist or has `isBlocked == true`.
   - Non-admin users cannot access `/groups/{groupId}` or any subcollection under `/groups` unless listed in `/groups/{groupId}/members/{uid}`.
4. **Immutable Ownership, Identity Binding & Monotonic Counters**:
   - `id`, `uid`, `customerUid`, `createdByUid`, `senderUid`, and `createdAt` are strictly immutable on `update`.
   - `createdAt == request.time` on `create` and `updatedAt == request.time` on both `create` and `update`.
   - User-created profiles, customer threads, and report submissions enforce `matchesAuthEmailOrEmpty(...)` so an account cannot spoof another person's email.
   - Standard users cannot overwrite Admin's custom `savedName` on `/customers/{uid}` and cannot decrement `unreadByAdmin` (`incoming().unreadByAdmin >= existing().unreadByAdmin && incoming().unreadByUser == 0`).
5. **Terminal State Locking on Reports (`/reports/{reportId}`)**:
   - Non-admin users can only transition a report they own from `status == 'pending'` to `status == 'submitted'` using the explicit submission keys allowlist. Once `'submitted'` or `'reviewed'`, standard users cannot modify it again.
6. **ID, Media URL Scheme & Volumetric Poisoning Protection**:
   - Every single-doc `get`, `create`, `update`, `delete` enforces `isValidId()` (`^[a-zA-Z0-9_\-]+$`, `<= 128` chars) and every string, list, and map enforces bounded `.size()`.
   - Every stored URL field (`photoURL`, `avatar`, `wallpaperCustomImageUrl`, `media.url`) enforces `isSafeUrlOrEmpty(...)`, blocking `javascript:`, `vbscript:`, `http://`, `data:text/html`, and `data:image/svg+xml`.

---

## 2. The "Dirty Dozen+" Malicious Payloads (All Must Return `PERMISSION_DENIED`)

1. **Payload 1 (Self-Admin Escalation)**: Standard user `uid=userA` attempts `create` on `/admins/userA` with valid fields -> `PERMISSION_DENIED`.
2. **Payload 2 (Unverified Token Read/Write)**: User with `email_verified: false` (even matching admin email) attempts any `get`, `list`, or `write` -> `PERMISSION_DENIED`.
3. **Payload 3 (Shadow/Ghost Field Injection on User Profile)**: `userA` creates `/users/userA` including extra shadow key `{ role: 'admin' }` -> `PERMISSION_DENIED` (blocked by `keys().hasOnly(...)`).
4. **Payload 4 (Cross-User PII Read)**: `userA` attempts `get` on `/users/userB` or `list` on `/users` -> `PERMISSION_DENIED`.
5. **Payload 5 (Blocked Customer Message Bypass)**: Blocked customer `userA` (`customers/userA.isBlocked == true`) attempts `create` on `/customers/userA/messages/m1` -> `PERMISSION_DENIED` (Master Gate).
6. **Payload 6 (Sender Impersonation in Customer Chat)**: `userA` attempts `create` on `/customers/userA/messages/m2` with `senderUid: 'admin_uid'` and `senderRole: 'admin'` -> `PERMISSION_DENIED`.
7. **Payload 7 (Orphaned Message Creation)**: `userA` attempts `create` on `/customers/userA/messages/m3` when `/customers/userA` parent doc does not exist -> `PERMISSION_DENIED`.
8. **Payload 8 (Client Timestamp Forgery)**: `userA` creates `/reports/rep1` with backdated `createdAt: Timestamp(2020-01-01)` instead of `request.time` -> `PERMISSION_DENIED`.
9. **Payload 9 (Post-Submission Report Tampering)**: `userA` attempts `update` on `/reports/rep1` after `existing.status == 'submitted'` -> `PERMISSION_DENIED`.
10. **Payload 10 (Update-Gap Privileged Field / `savedName` / `unreadByAdmin` Mutation)**: `userA` updates `/customers/userA` trying to set `isBlocked: false`, overwrite `savedName`, or reset `unreadByAdmin: 0` -> `PERMISSION_DENIED`.
11. **Payload 11 (Invalid Oversized ID Poisoning)**: `userA` writes `/reports/<200-char-invalid!id>` -> `PERMISSION_DENIED`.
12. **Payload 12 (Blanket List Scraping on Reports)**: `userA` executes `getDocs(collection(db, 'reports'))` without `where('customerUid', '==', 'userA')` -> `PERMISSION_DENIED`.
13. **Payload 13 (XSS / SVG Media URL Injection)**: `userA` writes `javascript:alert(1)` or `data:image/svg+xml,...` into `photoURL`, `avatar`, `wallpaperCustomImageUrl`, or `media.url` -> `PERMISSION_DENIED`.
14. **Payload 14 (Email Spoof on Report/Thread Creation)**: `userA` (`usera@gmail.com`) submits `/reports/rep2` with `submittedByEmail: 'victim@gmail.com'` -> `PERMISSION_DENIED`.

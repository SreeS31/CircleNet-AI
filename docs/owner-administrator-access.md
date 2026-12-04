# Owner administration

The application's full administrator permission set is `ADMIN`. The operator-
approved account owner is identified separately and shown as **Owner / Super
Admin** in setup and navigation. Once enrolled, the owner can use Launch board,
administrator invitations, project inputs, moderation, and security tools.

Ordinary administrator invitations continue to require verified phone and
confirmed authenticator enrollment. The explicit owner's request for full
administration is handled through a separate operator-approved bootstrap,
because beta SMS delivery is not configured. This exception never marks a phone
verified and never disables administrator MFA.

Migration 88 creates `owner_administrator_authorization`. Its singleton check
and unique account ID permit one account owner. No application endpoint can
insert or update this authorization. A scoped operator action verifies the exact
existing account and records the authorization and audit event. Both the
authorization row and the account-bound `OWNER_AUTHORIZED` event are required.
There is no email comparison or owner switch supplied by a browser request.

An authorized owner still needs an active invitation, an active registered
account, a current encrypted setup secret and a valid authenticator code.
The existing five-attempt limit and 15-minute setup expiry apply. Failed proof
cannot promote an account. Successful confirmation promotes to `ADMIN`, records
`OWNER_ENROLLED`, and revokes existing sessions. The next login requires password
and authenticator code. Setup keys and codes belong only in the protected app
and the owner's authenticator, never in chat, repository files, or logs.

Before confirmation, navigation offers **Launch board setup**; privileged APIs
remain inaccessible. After confirmation and fresh login, owner administration
appears. Other users cannot use the owner's authorization, even if an invite
request includes an `owner` field. Owners can invite other administrators through
the existing account-bound invitation flow; that does not create another owner.

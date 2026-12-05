# Launch board delivery — 5 December 2026

The administrator Launch board now has coloured delivery lanes and a separate Module status view on the web, with matching grouped delivery/module views in Flutter. Both clients use the existing versioned administrator API and the same saved task records.

## Behaviour

- Planned, In progress, Needs input and Done lanes show task IDs, module, priority, owner, concise scope and status. Blocked tasks open their required-input details; completed tasks retain their verification evidence.
- Drag-and-drop and a keyboard/touch Move to menu save through the same version-checked API. Marking a task done requires recorded evidence. Editing, duplicate review, module creation and history remain available.
- Module status expands into task tables with completion meters and owner/status/priority controls. Totals use recorded task completion; separate coding/testing/integration results are not invented from a single status field.
- Desktop columns fit the page; narrower screens use two columns and phones stack the lanes. Colour supplements readable labels. The full 90-item checklist was audited for WCAG AA in board and expanded-module views at desktop/mobile widths.
- Administrator-only navigation and server authorization remain enforced. This release does not change MFA, account roles, provider credentials or the approved 72-hour antivirus signature-age limit.

## Work tracking

The [4 December review](REVIEW-2026-12-04.md) reconciled historical implementation tasks and beta infrastructure evidence. The live snapshot after the owner's new Finance idea was refined contains **91 tasks: 62 done, six ready and 23 blocked**, with 92 history records. These totals include previously delivered implementation work; they do not represent 62 newly implemented features or complete Instagram/WhatsApp parity.

The new task is titled **Household financial planning and long-term projections**. Its original request is preserved. Its refined scope covers recurring income/costs, reviewed dependant suggestions, editable assumptions, deterministic monthly calculations, 5/10/15/20/25/30-year horizons, accessible charts/exports and optional consent-based AI explanations. It is ready for implementation, not completed. Scenarios must distinguish assumptions from guaranteed outcomes and keep forecasts separate from actual statement transactions.

The five existing engineering acceptance gates and the remaining provider/device/policy/independent-review requirements remain open. Requirements are recorded individually in the live board and Project inputs.

## Release and verification

Application frontend source: `1263977a0006d2aeed399b89eb13e5cbf5070625`, tag `beta-20261205-launch-board-r2`. The [release manifest](../../infrastructure/production/launch-board-images-20261205.json) records immutable deployed images, the unchanged backend/schema identity, validation and Android artifact hash.

[Source CI](https://github.com/SreeS31/MyAaptha/actions/runs/47459826943) and [image build/security validation](https://github.com/SreeS31/MyAaptha/actions/runs/47459831378) passed. The image workflow's transient Maven HTTP 429 failure was retried; security checks were retained. The GCP rollout verified the exact running frontend digest, HTTPS and backend health, schema 88, preserved task history, active owner MFA and anonymous administration denial.

Local validation included 32 focused backend cases, three operator-reconciliation tests, three native widget cases, clean native analysis and TypeScript, 11 desktop/mobile browser cases, and two full-checklist accessibility cases. The Android beta APK was built against the HTTPS beta API. Physical-device, push/call-network, provider and store acceptance remain separate requirements.

Hosted browser checks use intercepted synthetic API responses to exercise the actual deployed UI without editing real tasks. Actual deployed identities, database status/history, administrator/MFA state and anonymous denial are independently checked against the live runtime. These UI fixtures do not replace real provider/native bearer transport acceptance.

Final hosted verification passed **11 browser cases and two full-checklist WCAG AA cases**. The touch project uses its tested Move to menu; the desktop drag-and-drop case is intentionally excluded from touch execution. A test-only viewport assumption was corrected to use each project's actual width; the deployed application image did not need to change.

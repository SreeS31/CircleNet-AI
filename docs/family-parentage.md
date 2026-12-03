# Family parentage

The relationship editor supports private contact details, gender, birth and death details, an anniversary date, notes, visibility, the primary relationship anchor and the other parent. Set `changeRelativeTo: true` to change the primary anchor; `relativeToUserId: null` then means the signed-in owner. Omitted date, gender, notes and deceased fields preserve prior values; empty date/notes strings explicitly clear them. Cleared birth/death dates do not fall back to old profile dates. Notes and the deceased override are stored per relationship (schema 85); notes use field encryption.

Only a managed person's guardian can update their managed category. Registered account credentials and public profile data are not changed by private relationship edits. Changing an anchor revalidates parent choices, ownership and parent-child cycles before committing. The editor stays open after a failed save so the draft can be corrected or retried.

Relationships retain their existing primary anchor. A parent/child relationship can also store `coParentUserId`; existing records are not backfilled or reassigned.

`GET /api/network/relationships/parent-options?parentUserId=123` returns the current owner's eligible partners/co-parents for that person. Omit the parameter for the signed-in person. Choices are limited to people in that owner's relationship tree and exclude blocked users.

When adding a Son/Daughter/Child, zero eligible partners keeps a single-parent link; one selects that partner; two or more require `coParentUserId` or an explicit `otherParentUnknown: true`. Web and native forms show the selector only for multiple choices. Quick edit also supports correcting the other parent on Father/Mother records. Invalid pairs, self-parentage and parent-child cycles are rejected before commit. Re-adding a person cannot silently replace their existing relationship or anchor.

The family diagram groups children by their exact parent set. Four siblings share a parent bus, with spouses alongside each sibling. Each spouse pair has its own child branch. Null parentage stays unspecified when multiple partners exist. Sibling parent links inferred from one confirmed parent pair use dashed lines; they are a display aid, not newly saved parentage. Multiple ambiguous Father/Mother records are not paired automatically.

The web layout packs households by generation and subtree width. Initial focus shows ancestors, sibling households and immediate children; branch controls, person search, zoom and fit expose larger trees. Modern, Heritage and Compact remain available. Regression fixtures cover four sibling households, multiple spouses with separate children, legacy ambiguity, cycles and more than 500 people.

New additions and edited people are revealed in their saved branch. Searching a person or opening `?person=ID` reveals the connecting path even through collapsed spouse/ancestor branches. A latest-addition shortcut is shown when the most recent relationship is hidden. Revealing a node changes the view only; its parent links and other collapsed branches are preserved.

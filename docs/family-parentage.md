# Family parentage

Relationships retain their existing primary anchor. A parent/child relationship can also store `coParentUserId`; existing records are not backfilled or reassigned.

`GET /api/network/relationships/parent-options?parentUserId=123` returns the current owner's eligible partners/co-parents for that person. Omit the parameter for the signed-in person. Choices are limited to people in that owner's relationship tree and exclude blocked users.

When adding a Son/Daughter/Child, zero eligible partners keeps a single-parent link; one selects that partner; two or more require `coParentUserId` or an explicit `otherParentUnknown: true`. Web and native forms show the selector only for multiple choices. Quick edit also supports correcting the other parent on Father/Mother records. Invalid pairs, self-parentage and parent-child cycles are rejected before commit. Re-adding a person cannot silently replace their existing relationship or anchor.

The family diagram groups children by their exact parent set. Four siblings share a parent bus, with spouses alongside each sibling. Each spouse pair has its own child branch. Null parentage stays unspecified when multiple partners exist. Sibling parent links inferred from one confirmed parent pair use dashed lines; they are a display aid, not newly saved parentage. Multiple ambiguous Father/Mother records are not paired automatically.

The web layout packs households by generation and subtree width. Initial focus shows ancestors, sibling households and immediate children; branch controls, person search, zoom and fit expose larger trees. Modern, Heritage and Compact remain available. Regression fixtures cover four sibling households, multiple spouses with separate children, legacy ambiguity, cycles and more than 500 people.

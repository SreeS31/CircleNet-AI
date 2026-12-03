const workspacePrimaryLabels = <String>[
  'Relationship tree',
  'Dashboard',
  'Feed',
  'Messages',
  'My life',
  'My profile',
  'Account & tools'
];
const workspacePrimaryIndexes = <int>[8, 0, 13, 2, 9, 6, 7];
const workspaceParentIndexes = <int, int>{
  1: 13,
  17: 13,
  18: 13,
  19: 13,
  3: 2,
  16: 2,
  10: 9,
  11: 9,
  12: 9,
  14: 9,
  22: 9,
  15: 6,
  4: 7,
  20: 7
};
const workspaceMenuMoves = <({String old, String destination, String path})>[
  (old: "Dashboard", destination: "Dashboard > Overview", path: "/dashboard"),
  (
    old: "Relationship tree",
    destination: "Relationship tree",
    path: "/relationship-tree"
  ),
  (
    old: "Diary & memories",
    destination: "Feed > Diary & memories",
    path: "/feed"
  ),
  (
    old: "Following & followers",
    destination: "Feed > My posts > Following",
    path: "/following"
  ),
  (
    old: "Messages",
    destination: "Messages > Chats",
    path: "/messages"
  ),
  (old: "My circles", destination: "Messages > My circles", path: "/circles"),
  (
    old: "My contacts",
    destination: "Messages > My contacts",
    path: "/contacts"
  ),
  (
    old: "Life timeline",
    destination: "My life > Life timeline",
    path: "/timeline"
  ),
  (old: "Money & insights", destination: "Finance", path: "/finance"),
  (old: "Health records", destination: "Health", path: "/health"),
  (
    old: "Trust center",
    destination: "My profile > Trust center",
    path: "/trust"
  ),
  (old: "My profile", destination: "My profile", path: "/profile"),
  (
    old: "Settings",
    destination: "Account & tools > Settings",
    path: "/settings"
  ),
  (
    old: "Account sessions",
    destination: "Account & tools > Account sessions",
    path: "/session"
  ),
  (
    old: "AI controls",
    destination: "Account & tools > AI controls",
    path: "/ai-activity"
  ),
  (
    old: "Ask MyAaptha",
    destination: "Account & tools > Ask MyAaptha",
    path: "/help"
  ),
  (
    old: "My reports",
    destination: "Account & tools > My reports",
    path: "/reports"
  ),
  (
    old: "Moderation",
    destination: "Administration > Moderation",
    path: "/moderation"
  ),
  (
    old: "Security & errors (administrators)",
    destination: "Administration > Security & errors",
    path: "/security-reports"
  ),
];

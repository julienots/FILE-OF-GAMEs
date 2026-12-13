// Groupes de collision Rapier partagés par tous les modules.
export const G_WORLD = 0x0001, G_PROP = 0x0002, G_CHAR = 0x0004, G_RAGDOLL = 0x0008;
export const groups = (member, filter) => ((member << 16) | filter) >>> 0;
export const GR_STATIC = groups(G_WORLD, 0xffff);
export const GR_PROP = groups(G_PROP, 0xffff);
export const GR_CHAR = groups(G_CHAR, G_WORLD | G_PROP);
export const GR_RAGDOLL = groups(G_RAGDOLL, G_WORLD | G_PROP | G_RAGDOLL);

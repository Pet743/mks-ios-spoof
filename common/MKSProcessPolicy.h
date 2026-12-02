#ifndef MKS_PROCESS_POLICY_H
#define MKS_PROCESS_POLICY_H
#include <string.h>
// Preserve native USB pairing identity even when a stale filter loads MKS.
static inline int MKSShouldInstallIdentityHooks(const char *name) {
    return !name || strcmp(name,"lockdownd") != 0;
}
#endif

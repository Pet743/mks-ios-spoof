#ifndef MKS_PROCESS_POLICY_H
#define MKS_PROCESS_POLICY_H
#include <string.h>

static inline int MKSShouldInstallIdentityHooks(const char *processName) {
#if defined(MKS_ROOTHIDE)
    // USB pairing must not install identity hooks.
    // storekitd follows the regular constructor when a loader selects it.
    if (processName && !strcmp(processName,"lockdownd")) return 0;
#else
    (void)processName;
#endif
    return 1;
}
#endif

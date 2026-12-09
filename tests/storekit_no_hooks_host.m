#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <string.h>

static unsigned loads, lookups, hooks;
static CFTypeRef nativeAnswer(CFStringRef key, uint32_t *type) {
    (void)key;
    if (type) *type = 0;
    return NULL;
}
static void installFunction(void *target, void *replacement, void **original) {
    (void)target; (void)replacement;
    hooks++;
    *original = (void *)nativeAnswer;
}
static void installMessage(Class cls, SEL selector, IMP replacement, IMP *original) {
    (void)cls; (void)selector; (void)replacement; (void)original;
    hooks++;
}
void *MKSTestDlopen(const char *path, int mode) {
    (void)path; (void)mode;
    loads++;
    return (void *)1;
}
void *MKSTestDlsym(void *handle, const char *name) {
    (void)handle;
    lookups++;
    if (!strcmp(name, "MSHookFunction")) return (void *)installFunction;
    if (!strcmp(name, "MSHookMessageEx")) return (void *)installMessage;
    return NULL;
}
const char *jbroot(const char *path) { return path; }
NSString * __attribute__((overloadable)) jbroot(NSString *path) { return path; }

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 3) return 2;
        NSProcessInfo.processInfo.processName = @(argv[2]);
        void *library = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
        if (!library) { fprintf(stderr, "%s\n", dlerror()); return 2; }
        BOOL excluded = !strcmp(argv[2], "lockdownd");
        BOOL passed = excluded ? !loads && !lookups && !hooks : loads > 0 && lookups > 2;
        printf("HOOK_ENTRY process=%s loads=%u lookups=%u hooks=%u result=%s; host hooks=0\n",
               argv[2], loads, lookups, hooks, passed ? "PASS" : "FAIL");
        // Keep the library loaded: production queues an image-loaded callback.
        return passed ? 0 : 1;
    }
}

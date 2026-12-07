// Exercise the production respring entry point with every system action stubbed.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <spawn.h>
#include <sys/wait.h>
#include <errno.h>
#include "MKSProcessRefresh.h"

static int checks, failures, launches, desktops, refreshes, waits;
static int missing, spawnError, exitError, waitError, interrupted, refreshError;
static int argsOK, orderOK;
static const char *lastCommand;
#define CHECK(c,label) do { checks++; if (!(c)) { failures++; printf("FAIL %s\n",label); } } while (0)

static FILE *fakeOpen(const char *path,const char *mode) { (void)path;(void)mode;return NULL; }
static int fakeUnlink(const char *path) { (void)path;return 0; }
static int fakeAccess(const char *path,int mode) {
    (void)mode;
    if (missing && strstr(path,"launchctl")) { errno=ENOENT;return -1; }
    return 0;
}
static int fakeSpawn(pid_t *pid,const char *path,const posix_spawn_file_actions_t *actions,
                     const posix_spawnattr_t *attr,char *const argv[],char *const env[]) {
    (void)actions;(void)attr;(void)env;
    lastCommand=strstr(path,"launchctl")?"launchctl":"killall";
    if (!strcmp(lastCommand,"launchctl")) {
        launches++;
        argsOK &= argv[1] && !strcmp(argv[1],"kickstart") && argv[2] && !strcmp(argv[2],"-k") &&
                  argv[3] && !strcmp(argv[3],"system/com.apple.storekitd") && !argv[4];
#ifdef MKS_ROOTHIDE
        orderOK &= refreshes==1 && desktops==0;
#else
        orderOK &= refreshes==0 && desktops==0;
#endif
        if (spawnError) { spawnError--;return ENOENT; }
    } else {
        desktops++;
        argsOK &= argv[1] && !strcmp(argv[1],"-9") && argv[2] && !strcmp(argv[2],"SpringBoard") && !argv[3];
        orderOK &= launches>0;
    }
    *pid=42000;return 0;
}
static pid_t fakeWait(pid_t pid,int *status,int options) {
    (void)options;waits++;
    if (!strcmp(lastCommand,"launchctl")) {
        if (interrupted) { interrupted=0;errno=EINTR;return -1; }
        if (waitError) { errno=ECHILD;return -1; }
        *status=exitError==2?SIGTERM:(exitError?1<<8:0);
    } else *status=0;
    return pid;
}
const char *MKSStatus(void) { return "DISABLED"; }
void MKSCleanerStartServer(void) {}
void MKSHTTPStartServer(void) {}
int MKSHTTPConfigureDeviceID(const char *value) { (void)value;return 0; }
int MKSRefreshIdentityProcesses(MKSRefreshResult *result) {
    memset(result,0,sizeof(*result));refreshes++;return refreshError;
}
#ifdef MKS_ROOTHIDE
const char *jbroot(const char *path) { return path; }
#endif
#define main daemon_main
#define fopen fakeOpen
#define unlink fakeUnlink
#define access fakeAccess
#define posix_spawn fakeSpawn
#define waitpid fakeWait
#include MKS_DAEMON_SOURCE
#undef main
#undef fopen
#undef unlink
#undef access
#undef posix_spawn
#undef waitpid

static void reset(void) {
    launches=desktops=refreshes=waits=0;
    missing=spawnError=exitError=waitError=interrupted=refreshError=0;
    argsOK=orderOK=1;
}
int main(void) {
    reset();
    CHECK(MKSRespring()==0,"normal restart succeeds");
    CHECK(launches==1 && desktops==1,"restart StoreKit exactly once before desktop");
    CHECK(argsOK && orderOK,"exact service arguments and refresh ordering");
    reset();
    CHECK(MKSRespring()==0 && launches==1,"next operation restarts StoreKit again");
    reset();missing=1;
    CHECK(MKSRespring()!=0 && desktops==0,"missing launchctl fails without desktop restart");
    reset();spawnError=1;
    CHECK(MKSRespring()==0 && launches==2 && desktops==1,"spawn failure tries next executable");
    reset();spawnError=100;
    CHECK(MKSRespring()!=0 && launches>0 && desktops==0,"all spawn failures propagate");
    reset();exitError=1;
    CHECK(MKSRespring()!=0 && launches==1 && desktops==0,"nonzero launchctl exit is failure");
    reset();exitError=2;
    CHECK(MKSRespring()!=0 && desktops==0,"terminated launchctl is failure");
    reset();interrupted=1;
    CHECK(MKSRespring()==0 && waits==3 && launches==1,"interrupted wait retries without duplicate restart");
    reset();waitError=1;
    CHECK(MKSRespring()!=0 && desktops==0,"wait error propagates");
#ifdef MKS_ROOTHIDE
    reset();refreshError=-1;
    CHECK(MKSRespring()!=0 && launches==0 && desktops==0,"identity refresh failure propagates");
    const char *scheme="roothide";
#else
    const char *scheme="rootless";
#endif
    printf("STOREKIT_RESTART %s checks=%d failures=%d; host commands=0\n",scheme,checks,failures);
    return failures?1:0;
}

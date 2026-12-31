#include <dispatch/dispatch.h>
#include <errno.h>
#include <fcntl.h>
#include <libproc.h>
#include <net/if.h>
#include <net/route.h>
#include <notify.h>
#include <signal.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef MARKER
#define MARKER "/var/run/io.unom.punktfunk.clone.airdrop.down"
#endif
#ifndef SPACE
// Link: "io.unom.punktfunk.clone.airdrop" is also used in AirRadioChannel.swift.
#define SPACE "io.unom.punktfunk.clone.airdrop"
#endif
#ifndef RETRY_MS
#define RETRY_MS 1000
#endif
#define RETRIES 5
#define PROTOCOL 2
#define NO_SUCH_SERVICE 113

#ifndef OLD_PLIST
#define OLD_PLIST "/Library/LaunchDaemons/io.unom.punktfunk.clone.radio.plist"
#define OLD_PROGRAM "/Library/PrivilegedHelperTools/io.unom.punktfunk.clone.radio"
#define OLD_SERVICE "system/io.unom.punktfunk.clone.radio"
#define OLD_MARKER "/var/run/io.unom.punktfunk.clone.radio.down"
#define LAUNCHCTL "/bin/launchctl"
#endif

// MARK: - status
// Root helper that pauses the AirDrop radio for FluxArc.
enum status { IDLE = 1, PAUSED, ALREADY_OFF, NO_RADIO, RESTORING, PAUSE_FAILED, RESTORE_FAILED };
enum radio { RADIO_OFF, RADIO_ON, RADIO_MISSING, RADIO_UNREADABLE };

static int hold_token, ready_token, status_token, hello_token, control;
static char program[PROC_PIDPATHINFO_MAXSIZE];
static struct stat started_as;
static dispatch_source_t holder;
static bool owed;
static int tries;
static uint64_t turn;
// End: status

#ifdef FAKE

// MARK: - read_radio
// Read and write the awdl0 interface.
static enum radio read_radio(void) {
    char text[16] = {0};
    if (access(FAKE "/fail-read", F_OK) == 0) return RADIO_UNREADABLE;
    FILE *f = fopen(FAKE "/radio", "r");
    if (!f) return RADIO_MISSING;
    fgets(text, sizeof text, f);
    fclose(f);
    return strncmp(text, "up", 2) == 0 ? RADIO_ON : RADIO_OFF;
}

static void write_radio(bool up) {
    printf("%s\n", up ? "up" : "down");
    fflush(stdout);
    if (access(FAKE "/fail-write", F_OK) == 0) return;
    FILE *f = fopen(FAKE "/radio", "w");
    if (!f) return;
    fputs(up ? "up" : "down", f);
    fclose(f);
}
#else
static enum radio read_radio(void) {
    struct ifreq r = {0};
    strlcpy(r.ifr_name, "awdl0", sizeof r.ifr_name);
    if (ioctl(control, SIOCGIFFLAGS, &r) != 0) return errno == ENXIO ? RADIO_MISSING : RADIO_UNREADABLE;
    return r.ifr_flags & IFF_UP ? RADIO_ON : RADIO_OFF;
}

static void write_radio(bool up) {
    struct ifreq r = {0};
    strlcpy(r.ifr_name, "awdl0", sizeof r.ifr_name);
    if (ioctl(control, SIOCGIFFLAGS, &r) != 0) return;
    r.ifr_flags = up ? r.ifr_flags | IFF_UP : r.ifr_flags & ~IFF_UP;
    if (ioctl(control, SIOCSIFFLAGS, &r) != 0) fprintf(stderr, "set awdl0: %s\n", strerror(errno));
}
#endif

static bool set_radio(bool up) {
    write_radio(up);
    return read_radio() == (up ? RADIO_ON : RADIO_OFF);
}
// End: read_radio

// MARK: - tell
// Reports the state to the app.
static void tell(enum status status) {
    uint64_t pid = holder ? dispatch_source_get_handle(holder) : 0;
    notify_set_state(status_token, pid << 8 | status);
    notify_post(SPACE ".status");
}
// End: tell

// MARK: - remember
// Marker on disk: the radio is owed back to the user.
static bool remember(void) {
    int f = open(MARKER, O_WRONLY | O_CREAT | O_CLOEXEC, 0600);
    if (f < 0) return false;
    bool saved = fsync(f) == 0;
    close(f);
    if (!saved) unlink(MARKER);
    return saved;
}

static void forget(void) {
    unlink(MARKER);
    owed = false;
}

static void after_retry(void (*step)(void)) {
    uint64_t mine = turn;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, RETRY_MS * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (mine == turn) step();
    });
}
// End: remember

// MARK: - pause_radio
// Pause and restore the radio.
static void pause_radio(void) {
    if (!holder) return;
    switch (read_radio()) {
    case RADIO_OFF: tell(owed ? PAUSED : ALREADY_OFF); return;
    case RADIO_MISSING: tell(NO_RADIO); return;
    case RADIO_ON:
        if (!owed && !(owed = remember())) break;
        if (set_radio(false)) {
            tries = 0;
            tell(PAUSED);
            return;
        }
        if (read_radio() == RADIO_ON) forget();
        break;
    case RADIO_UNREADABLE: break;
    }
    tell(PAUSE_FAILED);
    if (++tries < RETRIES) after_retry(pause_radio);
}

static void restore_radio(void) {
    if (holder) return;
    if (!owed) {
        tell(IDLE);
        return;
    }
    if (read_radio() == RADIO_ON || set_radio(true)) {
        forget();
        tell(IDLE);
        return;
    }
    bool more = ++tries < RETRIES;
    tell(more ? RESTORING : RESTORE_FAILED);
    if (more) after_retry(restore_radio);
}
// End: pause_radio

// MARK: - drop_holder
// Who holds the pause: only the FluxArc process.
static void drop_holder(void) {
    if (!holder) return;
    dispatch_source_cancel(holder);
    dispatch_release(holder);
    holder = NULL;
}

static void release_radio(void) {
    drop_holder();
    turn++;
    tries = 0;
    restore_radio();
}

static bool is_fluxarc(pid_t pid) {
#ifdef FAKE
    return kill(pid, 0) == 0;
#else
    char path[PROC_PIDPATHINFO_MAXSIZE] = {0}, app[PROC_PIDPATHINFO_MAXSIZE];
    strlcpy(app, program, sizeof app);
    char *inside = strstr(app, "/Contents/Resources/Radio/");
    if (!inside) return false;
    strlcpy(inside, "/Contents/MacOS/Punktfunk", sizeof app - (size_t)(inside - app));
    return proc_pidpath(pid, path, sizeof path) > 0 && strcmp(path, app) == 0;
#endif
}

static void apply_hold(void) {
    uint64_t pid = 0;
    if (notify_get_state(hold_token, &pid) != NOTIFY_STATUS_OK) pid = 0;
    if (pid <= 1 || pid > INT32_MAX || !is_fluxarc((pid_t)pid)) {
        release_radio();
        return;
    }
    if (!holder || dispatch_source_get_handle(holder) != pid) {
        drop_holder();
        dispatch_source_t mine = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)pid,
                                                        DISPATCH_PROC_EXIT, dispatch_get_main_queue());
        holder = mine;
        dispatch_source_set_event_handler(mine, ^{
            if (holder == mine) release_radio();
        });
        dispatch_resume(mine);
        if (kill((pid_t)pid, 0) != 0) {
            release_radio();
            return;
        }
    }
    turn++;
    tries = 0;
    pause_radio();
}

static void radio_changed(void) {
    if (holder && read_radio() == RADIO_ON) {
        turn++;
        tries = 0;
        pause_radio();
    } else if (!holder && owed && read_radio() == RADIO_ON) {
        turn++;
        restore_radio();
    }
}
// End: drop_holder

// MARK: - launchctl
// Removes the old helper of build 253.
static int launchctl(char *verb) {
    char *args[] = {"launchctl", verb, OLD_SERVICE, NULL};
    char *env[] = {NULL};
    int code = 0;
    pid_t pid;
    if (posix_spawn(&pid, LAUNCHCTL, NULL, NULL, args, env) != 0) return -1;
    while (waitpid(pid, &code, 0) < 0 && errno == EINTR) {}
    return WIFEXITED(code) ? WEXITSTATUS(code) : -1;
}

static void remove_build_253_helper(void) {
    if (access(OLD_PLIST, F_OK) != 0) return;
    launchctl("bootout");
    if (launchctl("print") != NO_SUCH_SERVICE) return;
    unlink(OLD_PROGRAM);
    unlink(OLD_MARKER);
    unlink(OLD_PLIST);
}
// End: launchctl

// MARK: - replaced
// Exits when an update replaced this file.
static bool replaced(void) {
    struct stat now;
    return stat(program, &now) != 0 || now.st_ino != started_as.st_ino || now.st_dev != started_as.st_dev;
}

static void quit(void) {
    drop_holder();
    turn++;
    for (tries = 0; owed && tries < RETRIES;) {
        restore_radio();
        if (owed) usleep(100000);
    }
    notify_set_state(ready_token, 0);
    notify_post(SPACE ".ready");
    _exit(0);
}

static void watch_signal(int number) {
    signal(number, SIG_IGN);
    dispatch_source_t s = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, (uintptr_t)number, 0,
                                                 dispatch_get_main_queue());
    dispatch_source_set_event_handler(s, ^{ quit(); });
    dispatch_resume(s);
}
// End: replaced

// MARK: - main
// Start: listens to the app's notifications (AirRadioChannel.swift).
int main(void) {
    control = socket(AF_INET, SOCK_DGRAM, 0);
    int route = socket(PF_ROUTE, SOCK_RAW, 0);
    if (control < 0 || route < 0) return 1;
    if (proc_pidpath(getpid(), program, sizeof program) <= 0 || stat(program, &started_as) != 0) return 1;
    remove_build_253_helper();
    watch_signal(SIGTERM);
    watch_signal(SIGINT);
    owed = access(MARKER, F_OK) == 0;

    dispatch_source_t changes = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)route, 0,
                                                       dispatch_get_main_queue());
    dispatch_source_set_event_handler(changes, ^{
        char message[2048];
        ssize_t n = read(route, message, sizeof message);
        const struct if_msghdr *m = (const void *)message;
        if (n < (ssize_t)sizeof *m || m->ifm_type != RTM_IFINFO) return;
        char name[IF_NAMESIZE] = {0};
        if (if_indextoname(m->ifm_index, name) && strcmp(name, "awdl0") == 0) radio_changed();
    });
    dispatch_resume(changes);
#ifdef FAKE
    signal(SIGUSR1, SIG_IGN);
    dispatch_source_t faked = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGUSR1, 0,
                                                     dispatch_get_main_queue());
    dispatch_source_set_event_handler(faked, ^{ radio_changed(); });
    dispatch_resume(faked);
#endif

    if (notify_register_dispatch(SPACE ".hold", &hold_token, dispatch_get_main_queue(),
                                 ^(int token) { (void)token; apply_hold(); }) != NOTIFY_STATUS_OK)
        return 1;
    if (notify_register_check(SPACE ".ready", &ready_token) != NOTIFY_STATUS_OK) return 1;
    if (notify_register_check(SPACE ".status", &status_token) != NOTIFY_STATUS_OK) return 1;
    if (notify_register_dispatch(SPACE ".hello", &hello_token, dispatch_get_main_queue(),
                                 ^(int token) { (void)token; if (replaced()) quit(); }) != NOTIFY_STATUS_OK)
        return 1;
    notify_set_state(ready_token, (uint64_t)getpid() << 8 | PROTOCOL);
    notify_post(SPACE ".ready");
    apply_hold();
    dispatch_main();
}
// End: main

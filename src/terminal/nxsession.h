#ifdef _WIN32
#include "winsession.h"
#else
#include <stdarg.h>
#include <signal.h>
#include "nxwire.h"
#include <spawn.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#include <errno.h>
#include <limits.h>
#include <fcntl.h>
extern char **environ;

typedef struct { FILE *io; pid_t pid; } Session;
static Session sessions[8];
static int depth;

static int launch(char **argv) {
    int fd[2];
    struct timeval limit = {30,0};
    if (depth == 8 || socketpair(AF_UNIX,SOCK_STREAM,0,fd)) return 0;
#ifdef SO_NOSIGPIPE
    int yes = 1;
    setsockopt(fd[0],SOL_SOCKET,SO_NOSIGPIPE,&yes,sizeof yes);
#endif
    setsockopt(fd[0],SOL_SOCKET,SO_RCVTIMEO,&limit,sizeof limit);
    setsockopt(fd[0],SOL_SOCKET,SO_SNDTIMEO,&limit,sizeof limit);
    fcntl(fd[0],F_SETFD,FD_CLOEXEC);
    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    posix_spawn_file_actions_adddup2(&actions,fd[1],3);
    if (fd[1]!=3) posix_spawn_file_actions_addclose(&actions,fd[1]);
    for (int i=0;i<3;i++) posix_spawn_file_actions_addopen(&actions,i,"/dev/null",O_RDWR,0);
    Session *s = sessions+depth;
    int err = posix_spawn(&s->pid,argv[0],&actions,NULL,argv,environ);
    posix_spawn_file_actions_destroy(&actions);
    close(fd[1]);
    if (err) { close(fd[0]); return 0; }
    s->io = fdopen(fd[0],"r");
    if (!s->io) { close(fd[0]); kill(s->pid,SIGKILL); waitpid(s->pid,NULL,0); return 0; }
    depth++;
    return 1;
}

static void reap(int stop) {
    Session s = sessions[--depth];
    fclose(s.io);
    if (stop) kill(s.pid,SIGKILL);
    while (waitpid(s.pid,NULL,0)<0 && errno==EINTR) {}
}

// A closed macro socket must not deliver SIGPIPE to the editor.
static void send_macro(const char *format, ...) {
    va_list args;
    va_start(args,format);
    char *data = NULL;
    int length = vasprintf(&data,format,args);
    va_end(args);
    int fd = fileno(sessions[depth-1].io);
    for (int sent=0; sent<length;) {
        ssize_t n = send(fd,data+sent,length-sent,MSG_NOSIGNAL);
        if (n<0 && errno==EINTR) continue;
        if (n<=0) { shutdown(fd,SHUT_RDWR); break; }
        sent += n;
    }
    if (length<0) shutdown(fd,SHUT_RDWR);
    else free(data);
}

static char *receive_record(void) {
    FILE *io = sessions[depth-1].io;
    char *data = record(io);
    if (!data || *data!='C') reap(!data);
    return data ? data : strdup("EMacro failed or timed out");
}

#endif
static int resolve(char *path, const char *name) {
    const char *home = getenv("NEPMHOME");
    if (!home || !*name) return 0;
    const char *ext = strrchr(name,'.');
    int explicit_name = ext && (!strcmp(ext,".x") || !strcmp(ext,".crexx"));
    if (explicit_name) {
        if (snprintf(path,PATH_MAX,"%s",name)<PATH_MAX && !access(path,R_OK)) return 1;
        if (strchr(name,'/')) return 0;
    }
    const char *folders[] = {"xmacros","macros","src/terminal/xmacros","orig/xmacros",NULL};
    const char *suffixes[] = {explicit_name ? "" : ".x", explicit_name ? NULL : ".crexx", NULL};
    for (int j=0;suffixes[j];j++) {
        for (int i=0;folders[i];i++)
            if (snprintf(path,PATH_MAX,"%s/%s/%s%s",home,folders[i],name,suffixes[j])<PATH_MAX &&
                !access(path,R_OK)) return 1;
    }
    return 0;
}
PROCEDURE(start_macro) {
    char path[PATH_MAX],host[PATH_MAX],binary[PATH_MAX];
    const char *bin = getenv("NX2_BIN");
#ifdef _WIN32
    snprintf(host,sizeof host,"%s/nxhost.exe",bin);
#else
    snprintf(host,sizeof host,"%s/nxhost",bin);
#endif
    snprintf(binary,sizeof binary,"%s/nxdriver.rxbin",bin);
    char *args[] = {host,binary,path,GETSTRING(ARG1),NULL};
    char *answer = !resolve(path,GETSTRING(ARG0)) ? strdup("EUnknown command or macro") :
                   !launch(args) ? strdup("ECannot launch macro") : receive_record();
    SETSTRING(RETURN,answer);
    free(answer);
    RESETSIGNAL
}
PROCEDURE(assign_macro) {
    if (depth) send_macro("V%s=%s%c",GETSTRING(ARG0),GETSTRING(ARG1),0);
    RESETSIGNAL
}
PROCEDURE(reply_macro) {
    char *answer = NULL;
    if (depth) {
        if (GETINT(ARG0)==-9999) reap(1);
        else {
            send_macro("R%d%c",(int)GETINT(ARG0),0);
            answer = receive_record();
        }
    }
    SETSTRING(RETURN,answer ? answer : "EStopped");
    free(answer);
    RESETSIGNAL
}

PROCEDURE(run_filter) {
    char script[PATH_MAX];
#ifdef _WIN32
    snprintf(script,sizeof script,"%s/nxfilter.exe",getenv("NX2_BIN"));
    char *args[] = {script,GETSTRING(ARG0),NULL};
#else
    snprintf(script,sizeof script,"%s/../src/terminal/nxfilter.sh",getenv("NX2_BIN"));
    char *args[] = {"/bin/sh",script,GETSTRING(ARG0),NULL};
#endif
    char *result = NULL;
    if (launch(args)) {
        send_macro("%s\n",GETSTRING(ARG1));
        result = receive_record();
    }
    SETSTRING(RETURN,result ? result : "EFilter failed");
    free(result);
    RESETSIGNAL
}

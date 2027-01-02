/* Both editors start an isolated VM. Swift passes its socket on stdin. */
#include "nxwire.h"
#include "crexxsaa.h"
#include <fcntl.h>
#ifdef _WIN32
#include <io.h>
#else
#include <unistd.h>
#include <limits.h>
#include <stdlib.h>
#endif

#include <errno.h>
#include <sys/stat.h>
#ifdef _WIN32
#include <windows.h>
#include <process.h>
#else
#include <sys/wait.h>
#endif

/* nxhost runs one trusted macro. Keep compiler output private and leave
   the macro's working directory unchanged. */
static char workspace[4096];

static void cleanup(void) {
    if (!*workspace) return;
    const char *files[] = {"editor.crexx","editor.rxas","editor.rxbin",NULL};
    char path[4128];
    for (int i=0;files[i];i++) {
        snprintf(path,sizeof path,"%s/%s",workspace,files[i]);
        remove(path);
    }
    rmdir(workspace);
}

static int compile_step(const char *tools,const char *tool,const char *file) {
    char path[4096];
#ifdef _WIN32
    if (snprintf(path,sizeof path,"%s/%s.exe",tools,tool)>=sizeof path) return 0;
    char cwd[4096];
    if (!getcwd(cwd,sizeof cwd) || chdir(workspace)) return 0;
    intptr_t status = _spawnl(_P_WAIT,path,tool,file,NULL);
    return !chdir(cwd) && status==0;
#else
    if (snprintf(path,sizeof path,"%s/%s",tools,tool)>=sizeof path) return 0;
    pid_t pid = fork();
    if (!pid) {
        if (!chdir(workspace)) execl(path,tool,file,(char *)NULL);
        _exit(127);
    }
    if (pid<0) return 0;
    int status;
    while (waitpid(pid,&status,0)<0) if (errno!=EINTR) return 0;
    return WIFEXITED(status) && WEXITSTATUS(status)==0;
#endif
}

/* Each invocation has a fresh VM. Share only completed builds, including
   the source snapshot so a cache-key collision cannot select other code. */
static unsigned long long fingerprint(unsigned long long h, const void *bytes, size_t n) {
    const unsigned char *p = bytes;
    while (n--) h = (h ^ *p++) * 1099511628211ULL;
    return h;
}

static int cache_dir(char *dir, const char *tools, unsigned long long key) {
    char root[4096], file[8192];
#ifdef _WIN32
    const char *base = getenv("LOCALAPPDATA");
    if (!base || snprintf(root,sizeof root,"%s/nepm-macros",base)>=sizeof root) return 0;
    if (!CreateDirectoryA(root,NULL) && GetLastError()!=ERROR_ALREADY_EXISTS) return 0;
    const char *inputs[] = {"rxc.exe","rxas.exe","library.rxbin",NULL};
#else
    const char *base = getenv("TMPDIR");
    if (snprintf(root,sizeof root,"%s/nepm-macros-%lu",base && *base ? base : "/tmp",
                 (unsigned long)getuid())>=sizeof root) return 0;
    if (mkdir(root,0700) && errno!=EEXIST) return 0;
    struct stat owner;
    if (lstat(root,&owner) || !S_ISDIR(owner.st_mode) || owner.st_uid!=getuid() ||
        (owner.st_mode & 077)) return 0;
    const char *inputs[] = {"rxc","rxas","library.rxbin",NULL};
#endif
    key = fingerprint(key,tools,strlen(tools));
    for (int i=0;inputs[i];i++) {
        struct stat st;
        if (snprintf(file,sizeof file,"%s/%s",tools,inputs[i])>=sizeof file || stat(file,&st)) return 0;
        long long id[] = {st.st_size,st.st_mtime,st.st_ctime,st.st_ino};
        key = fingerprint(key,id,sizeof id);
    }
    return snprintf(dir,4096,"%s/v1-%016llx",root,key)<4096;
}

static int same_source(const char *source,const char *dir) {
    char file[4128];
    snprintf(file,sizeof file,"%s/editor.crexx",dir);
    FILE *a = fopen(file,"rb");
    if (!a) return 0;
    FILE *b = fopen(source,"rb");
    int equal = 0;
    if (b) {
        char x[8192], y[8192];
        for (;;) {
            size_t n = fread(x,1,sizeof x,a);
            if (n!=fread(y,1,sizeof y,b) || memcmp(x,y,n)) break;
            if (!n) { equal = feof(a) && feof(b); break; }
        }
        fclose(b);
    }
    fclose(a);
    return equal;
}

static const char *compile_macro(const char *tools,const char *source) {
#ifdef _WIN32
    char tmp[MAX_PATH];
    DWORD n = GetTempPathA(sizeof tmp,tmp);
    if (!n || n>=sizeof tmp) return NULL;
    snprintf(workspace,sizeof workspace,"%snxmacro-%lu-%lu",tmp,GetCurrentProcessId(),GetTickCount());
    if (!CreateDirectoryA(workspace,NULL)) return NULL;
#else
    const char *tmp = getenv("TMPDIR");
    if (snprintf(workspace,sizeof workspace,"%s/nxmacro.XXXXXX",tmp && *tmp ? tmp : "/tmp")>=sizeof workspace ||
        !mkdtemp(workspace)) return NULL;
#endif
    atexit(cleanup);
    static char path[4128];
    snprintf(path,sizeof path,"%s/editor.crexx",workspace);
    FILE *in = fopen(source,"rb");
    if (!in) return NULL;
    FILE *out = fopen(path,"wb");
    if (!out) { fclose(in); return NULL; }
    char data[16384];
    size_t count;
    unsigned long long key = 14695981039346656037ULL;
    while ((count=fread(data,1,sizeof data,in)) && fwrite(data,1,count,out)==count)
        key = fingerprint(key,data,count);
    int failed = count || ferror(in);
    fclose(in);
    if (fclose(out) || failed) return NULL;
    char dir[4096];
    static char cached[4128];
    int cacheable = cache_dir(dir,tools,key);
    if (cacheable) {
        snprintf(cached,sizeof cached,"%s/editor.rxbin",dir);
        if (!access(cached,R_OK) && same_source(path,dir)) return cached;
    }
    if (!compile_step(tools,"rxc","editor.crexx") ||
        !compile_step(tools,"rxas","editor.rxas")) return NULL;
    if (cacheable) {
        snprintf(path,sizeof path,"%s/editor.rxas",workspace);
        remove(path);
        /* Atomic publication. A racing compiler or unavailable cache is harmless. */
        if (!rename(workspace,dir)) {
            *workspace = 0;
            return cached;
        }
    }
    snprintf(path,sizeof path,"%s/editor.rxbin",workspace);
    return path;
}

static FILE *replies;

static int dispatch(const crexxsaa_address_request *req,
                    crexxsaa_address_response *response, void *data) {
    FILE *channel = data;
    fprintf(channel, "C%s%c", req->command, 0);
    fflush(channel);
    for (;;) {
        char *reply = record(replies);
        if (!reply) exit(1);
        if (*reply == 'R') {
            response->rc = atoi(reply+1);
            free(reply);
            return 0;
        }
        char *value = strchr(reply,'=');
        if (*reply != 'V' || !value) exit(1);
        *value++ = 0;
        if (req->context && crexxsaa_address_variable_set(req->context,reply+1,value,strlen(value))) exit(1);
        free(reply);
    }
}

int main(int argc, char **argv) {
#ifdef _WIN32
    // Reserve the binary pipes for ADDRESS X, keeping SAY out of the protocol.
    FILE *channel = _fdopen(_dup(1),"wb");
    replies = _fdopen(_dup(0),"rb");
    if (!replies || !channel || !freopen("NUL","r",stdin) || !freopen("NUL","w",stdout)) return 1;
    _setmode(_fileno(channel),_O_BINARY);
    _setmode(_fileno(replies),_O_BINARY);
    const char *tools = getenv("NX2_TOOLS");
    char library[4096];
    if (!tools || snprintf(library,sizeof library,"%s/library.rxbin",tools)>=sizeof library) return 1;
#else
#ifdef NX_BUNDLED
    char tools[PATH_MAX], library[PATH_MAX];
    if (!realpath(argv[0],tools)) return 1;
    *strrchr(tools,'/') = 0;
    if (snprintf(library,sizeof library,"%s/library.rxbin",tools)>=sizeof library) return 1;
#else
    const char *tools = TOOLS, *library = TOOLS "/library.rxbin";
#endif
    FILE *channel;
    if (argc == 5 && !strcmp(argv[4],"--stdio")) {
        channel = fdopen(dup(STDOUT_FILENO),"w");
        replies = fdopen(dup(STDIN_FILENO),"r");
        if (!channel || !replies || !freopen("/dev/null","r",stdin) ||
            !freopen("/dev/null","w",stdout)) return 1;
        fcntl(fileno(channel),F_SETFD,FD_CLOEXEC);
        fcntl(fileno(replies),F_SETFD,FD_CLOEXEC);
        argc--;
    } else {
        int channel_fd = 3;
        if (argc == 5 && !strcmp(argv[4],"--stdin-socket")) {
            channel_fd = dup(STDIN_FILENO);
            if (channel_fd < 0 || !freopen("/dev/null","r",stdin)) return 1;
            argc--;
        }
        fcntl(channel_fd,F_SETFD,FD_CLOEXEC);
        channel = fdopen(channel_fd,"r+");
        replies = channel;
    }
#endif
    crexxsaa_context *ctx = NULL;
    int rc = 0;
    if (argc != 4 || !channel || crexxsaa_create(tools,library,&ctx)) return 1;
    const char *ext = strrchr(argv[2],'.');
    const char *program = ext && !strcmp(ext,".crexx") ? compile_macro(tools,argv[2]) : argv[1];
    if (!program) fprintf(channel,"ECannot compile Level B macro %s%c",argv[2],0);
    else if (crexxsaa_register_address_environment(ctx,"X",dispatch,channel) ||
        crexxsaa_set_address_environment(ctx,"X") ||
        crexxsaa_run_rxbin(ctx,program,2,(const char **)(argv+2),&rc))
        fprintf(channel,"E%s%c",crexxsaa_last_error(ctx),0);
    else if (rc) fprintf(channel,"EMacro exited with RC %d%c",rc,0);
    else {
        /* Show a pending list on successful exit. There is no live variable pool. */
        crexxsaa_address_request pending = {"X","WINWAIT",NULL};
        crexxsaa_address_response response = {0};
        dispatch(&pending,&response,channel);
        fprintf(channel,"D%c",0);
    }
    fclose(channel);
    crexxsaa_destroy(ctx);
    return 0;
}

// DSLSH's editor serializer and token reader, with a private stdio connection.
// posix_spawn avoids running library code in a forked AppKit process.
#include "dsl.h"
#include "dslsyntax_common.h"
#include "dslsyntax_editor.h"
#include "serialization.h"
#ifdef _WIN32
#include "src/terminal/winpipes.h"
struct Parser { HANDLE process, input, output; };

Parser *parser_open(const char *compiler) {
    char path[4096];
    const char *tools=getenv("NX2_TOOLS");
    int n = tools && *tools && !strpbrk(compiler,"/\\")
        ? snprintf(path,sizeof path,"%s/%s",tools,compiler)
        : snprintf(path,sizeof path,"%s",compiler);
    if (n<0 || (size_t)n>=sizeof path) return NULL;
    char *args[]={path,"--syntaxhighlight",NULL};
    Parser *p=calloc(1,sizeof *p);
    if (!p) return NULL;
    p->process=pipe_child(args,&p->input,&p->output);
    if (!p->process) { free(p); return NULL; }
    return p;
}

void parser_interrupt(Parser *p) { TerminateProcess(p->process,1); }

void parser_close(Parser *p) {
    if (!p) return;
    CloseHandle(p->input);
    CloseHandle(p->output);
    if (WaitForSingleObject(p->process,200)!=WAIT_OBJECT_0) parser_interrupt(p);
    CloseHandle(p->process);
    free(p);
}

static int transfer(Parser *p,char *data,size_t n,int sending) {
    while (n) {
        DWORD step;
        BOOL ok=sending ? WriteFile(p->input,data,(DWORD)n,&step,NULL)
                        : ReadFile(p->output,data,(DWORD)n,&step,NULL);
        if (!ok || !step) return 0;
        data+=step;
        n-=step;
    }
    return 1;
}
#else
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#ifdef __APPLE__
#include <crt_externs.h>
#define PARSER_ENV (*_NSGetEnviron())
#else
extern char **environ;
#define PARSER_ENV environ
#endif

struct Parser { int fd; pid_t pid; };

Parser *parser_open(const char *compiler) {
    int pair[2];
    if (socketpair(AF_UNIX,SOCK_STREAM,0,pair)) return NULL;
    struct timeval duration={10,0};
#ifdef SO_NOSIGPIPE
    int yes=1;
    setsockopt(pair[0],SOL_SOCKET,SO_NOSIGPIPE,&yes,sizeof yes);
#endif
    fcntl(pair[0],F_SETFD,FD_CLOEXEC);
    fcntl(pair[1],F_SETFD,FD_CLOEXEC);
    setsockopt(pair[0],SOL_SOCKET,SO_RCVTIMEO,&duration,sizeof duration);
    setsockopt(pair[0],SOL_SOCKET,SO_SNDTIMEO,&duration,sizeof duration);
    posix_spawn_file_actions_t io;
    posix_spawn_file_actions_init(&io);
    posix_spawn_file_actions_adddup2(&io,pair[1],STDIN_FILENO);
    posix_spawn_file_actions_adddup2(&io,pair[1],STDOUT_FILENO);
    posix_spawn_file_actions_addopen(&io,STDERR_FILENO,"/dev/null",O_WRONLY,0);
    posix_spawnattr_t attr;
    posix_spawnattr_init(&attr);
#ifdef POSIX_SPAWN_CLOEXEC_DEFAULT
    posix_spawnattr_setflags(&attr,POSIX_SPAWN_CLOEXEC_DEFAULT);
#endif
    char *args[]={(char *)compiler,"--syntaxhighlight",NULL};
    Parser *p=calloc(1,sizeof *p);
    if (p && posix_spawn(&p->pid,compiler,&io,&attr,args,PARSER_ENV)) {
        free(p);
        p=NULL;
    }
    posix_spawnattr_destroy(&attr);
    posix_spawn_file_actions_destroy(&io);
    close(pair[1]);
    if (p) p->fd=pair[0]; else close(pair[0]);
    return p;
}

void parser_interrupt(Parser *p) { shutdown(p->fd,SHUT_RDWR); }

void parser_close(Parser *p) {
    if (!p) return;
    close(p->fd);
    for (int i=0;i<20;i++) {
        pid_t status=waitpid(p->pid,NULL,WNOHANG);
        if (status==p->pid || (status<0 && errno==ECHILD)) { free(p); return; }
        usleep(10000);
    }
    kill(p->pid,SIGKILL);
    while (waitpid(p->pid,NULL,0)<0 && errno==EINTR) {}
    free(p);
}

static int transfer(Parser *p,char *data,size_t n,int sending) {
    int fd=p->fd;
    while (n) {
        ssize_t step=sending ? send(fd,data,n,MSG_NOSIGNAL) : read(fd,data,n);
        if (step<0 && errno==EINTR) continue;
        if (step<=0) return 0;
        data+=step;
        n-=step;
    }
    return 1;
}

#endif

static const char *role(CB_NodeType t) {
    switch (t) {
        case LEXER_PREPROCESSOR: return "DIRECTIVE";
        case LEXER_COMMENT: return "COMMENT";
        case LEXER_STRING_LITERAL: return "STRING";
        case LEXER_NUMBER_LITERAL: return "NUMBER";
        case LEXER_KEYWORD: return "KEYWORD";
        case LEXER_OPERATOR: case LEXER_OPERATOR_ASSIGN:
        case LEXER_OPERATOR_ARITHMETIC: case LEXER_OPERATOR_LOGICAL: return "OPERATOR";
        case LEXER_IDENTIFIER: return "IDENTIFIER";
        case LEXER_TYPE_IDENTIFIER: return "TYPE";
        case LEXER_FUNCTION_IDENTIFIER: return "FUNCTION";
        case LEXER_CONSTANT_IDENTIFIER: return "CONSTANT";
        default: return NULL;
    }
}

int parser_scan(Parser *p,const char *text,TokenSink emit,void *context) {
    InitialLoad *input=create_initial_load("nepm.crexx",text);
    char *body=cb_serialize_initial_load(input);
    free_initial_load(input);
    if (!body) return 0;
    size_t size=strlen(body);
    char header[11];
    snprintf(header,sizeof header,"%08xI|",(unsigned)(size+2));
    int ok=transfer(p,header,10,1) && transfer(p,body,size,1);
    free(body);
    if (!ok || !transfer(p,header,8,0)) return 0;
    header[8]=0;
    char *end;
    size=strtoul(header,&end,16);
    if (*end || !size || size>64*1024*1024) return 0;
    char *reply=malloc(size+1);
    if (!reply || !transfer(p,reply,size,0)) { free(reply); return 0; }
    reply[size]=0;
    CB_TokenStream *tokens=cb_deserialize_token_stream(reply);
    free(reply);
    if (!tokens) return 0;
    for (size_t i=0;i<tokens->count;i++) {
        CB_SerializedToken *t=&tokens->tokens[i];
        const char *name=role(t->type);
        if (name && t->length) emit(context,name,t->pos,t->length);
    }
    cb_free_token_stream(tokens);
    return 1;
}

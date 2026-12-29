// Run a trusted .rexx filter in a private directory. No shell is involved.
#include "winprocess.h"
#include <io.h>
#include <fcntl.h>

static int run(const char *dir,const char *tool,char *file,HANDLE input,HANDLE output) {
    char path[4096];
    snprintf(path,sizeof path,"%s/%s.exe",getenv("NX2_TOOLS"),tool);
    char *args[]={path,file,NULL};
    STARTUPINFOA si={sizeof si};
    si.dwFlags=STARTF_USESTDHANDLES;
    si.hStdInput=input;
    si.hStdOutput=output;
    si.hStdError=GetStdHandle(STD_ERROR_HANDLE);
    return wait_child(start_child(args,&si,dir));
}

int main(int argc,char **argv) {
    char temp[MAX_PATH],dir[MAX_PATH],name[MAX_PATH+32];
    if (argc!=2 || !getenv("NX2_TOOLS")) return 1;
    DWORD length=GetTempPathA(sizeof temp,temp);
    if (!length || length>MAX_PATH-24) return 1;
    snprintf(dir,sizeof dir,"%snx2-%lu-%lu",temp,GetCurrentProcessId(),GetTickCount());
    if (!CreateDirectoryA(dir,NULL)) return 1;
    int status=1;
    HANDLE discard=GetStdHandle(STD_ERROR_HANDLE);
    SECURITY_ATTRIBUTES sa={sizeof sa,NULL,TRUE};
    snprintf(name,sizeof name,"%s/filter.rexx",dir);
    if (!CopyFileA(argv[1],name,TRUE)) goto cleanup;
    snprintf(name,sizeof name,"%s/out",dir);
    HANDLE output=CreateFileA(name,GENERIC_WRITE|GENERIC_READ,0,&sa,CREATE_NEW,0,NULL);
    if (output==INVALID_HANDLE_VALUE) goto cleanup;
    if (!run(dir,"rxc","filter.rexx",discard,discard) &&
        !run(dir,"rxas","filter.rxas",discard,discard) &&
        !run(dir,"rxvm","filter.rxbin",GetStdHandle(STD_INPUT_HANDLE),output)) {
        SetFilePointer(output,0,NULL,FILE_BEGIN);
        _setmode(1,_O_BINARY);
        putchar('D');
        char buf[8192];
        DWORD n;
        while (ReadFile(output,buf,sizeof buf,&n,NULL) && n)
            for (DWORD i=0;i<n;++i) if (buf[i]!='\r' && buf[i]!='\n') putchar(buf[i]);
        putchar(0);
        status=0;
    }
    CloseHandle(output);
cleanup:
    const char *files[]={"filter.rexx","filter.rxas","filter.rxbin","out",NULL};
    for (int i=0;files[i];i++) {
        snprintf(name,sizeof name,"%s/%s",dir,files[i]);
        DeleteFileA(name);
    }
    RemoveDirectoryA(dir);
    return status;
}

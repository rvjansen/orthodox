#include "winprocess.h"
#include <io.h>

static void normalise(char *path) {
    for (;*path;path++) if (*path=='\\') *path='/';
}

int main(int argc,char **argv) {
    char bin[MAX_PATH],root[MAX_PATH],tools[MAX_PATH],vm[MAX_PATH];
    DWORD size=GetModuleFileNameA(NULL,bin,sizeof bin);
    if (!size || size>=sizeof bin) return 1;
    normalise(bin);
    *strrchr(bin,'/')=0;
    strcpy(root,bin);
    char *slash=strrchr(root,'/');
    if (!slash) return 1;
    *slash=0;
    if (!getenv("NEPMHOME")) _putenv_s("NEPMHOME",root);
    if (!getenv("HOME") && getenv("USERPROFILE")) _putenv_s("HOME",getenv("USERPROFILE"));
    _putenv_s("NX2_BIN",bin);
    _putenv_s("NX2_OS_NAME","Windows");
    OSVERSIONINFOA version={sizeof version};
    char release[64]="";
    if (GetVersionExA(&version))
        snprintf(release,sizeof release,"%lu.%lu.%lu",version.dwMajorVersion,version.dwMinorVersion,version.dwBuildNumber);
    _putenv_s("NX2_OS_RELEASE",release);

    int first=1;
    if (argc>1 && !strcmp(argv[1],"--help")) {
        char help[4096];
        snprintf(help,sizeof help,"%s/src/terminal/help.txt",getenv("NEPMHOME"));
        FILE *f=fopen(help,"r");
        if (!f) return 1;
        while (fgets(help,sizeof help,f)) fputs(help,stdout);
        fclose(f);
        return 0;
    }
    if (!_isatty(0) || !_isatty(1)) {
        fprintf(stderr,"nx2 needs an interactive Windows console\n");
        return 1;
    }
    int profile=1;
    if (argc>1 && (!strcmp(argv[1],"--profile") || !strcmp(argv[1],"/P"))) {
        if (argc<3) { fprintf(stderr,"Expected profile filename\n"); return 2; }
        _putenv_s("NX2_PROFILE",argv[2]);
        first=3;
    } else if (argc>1 && !strcmp(argv[1],"--no-profile")) {
        _putenv_s("NX2_PROFILE","");
        first=2;
        profile=0;
    } else if (argc>1 && !strcmp(argv[1],"--")) first=2;
    if (profile && !getenv("NX2_PROFILE") && getenv("HOME")) {
        char file[4096];
        snprintf(file,sizeof file,"%s/.nx2.pro",getenv("HOME"));
        if (!_access(file,4)) _putenv_s("NX2_PROFILE",file);
    }

    // A portable installation keeps its matching cREXX runtime beside nx2.
    size=SearchPathA(bin,"rxvme.exe",NULL,sizeof vm,vm,NULL);
    if (!size) size=SearchPathA(getenv("PATH"),"rxvme.exe",NULL,sizeof vm,vm,NULL);
    if (!size || size>=sizeof vm) {
        fprintf(stderr,"Add the cREXX bin directory to PATH (rxvme.exe not found)\n");
        return 1;
    }
    strcpy(tools,vm);
    normalise(tools);
    *strrchr(tools,'/')=0;
    _putenv_s("NX2_TOOLS",tools);
    // rxvme lives in the cREXX directory. Its two plugins share our PDCurses DLL.
    char path[32768];
    const char *oldPath=getenv("PATH");
    if (snprintf(path,sizeof path,"%s;%s",bin,oldPath ? oldPath : "")>=sizeof path) return 1;
    _putenv_s("PATH",path);
    char editor[MAX_PATH+20],curses[MAX_PATH+20],native[MAX_PATH+20];
    snprintf(editor,sizeof editor,"%s/nx2b",bin);
    snprintf(curses,sizeof curses,"%s/rxcurses",bin);
    snprintf(native,sizeof native,"%s/rxnxnative",bin);
    char **args=calloc(argc+6,sizeof *args);
    if (!args) return 1;
    args[0]=vm; args[1]=editor; args[2]=curses; args[3]=native; args[4]="-a";
    for (int i=first;i<argc;i++) args[5+i-first]=argv[i];
    STARTUPINFOA si={sizeof si};
    HANDLE in=GetStdHandle(STD_INPUT_HANDLE),out=GetStdHandle(STD_OUTPUT_HANDLE);
    DWORD inMode,outMode;
    if (!GetConsoleMode(in,&inMode) || !GetConsoleMode(out,&outMode)) return 1;
    HANDLE child=start_child(args,&si,NULL);
    free(args);
    if (!child) { fprintf(stderr,"Cannot start rxvme.exe\n"); return 1; }
    int status=wait_child(child);
    SetConsoleMode(in,inMode);
    SetConsoleMode(out,outMode);
    return status;
}

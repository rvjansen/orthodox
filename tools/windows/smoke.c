// Run in a private console so test keystrokes never reach the user's shell.
#include "winprocess.h"

static int key(HANDLE input,WORD vk,WCHAR ch,DWORD modifiers) {
    INPUT_RECORD pair[2]={0};
    pair[0].EventType=KEY_EVENT;
    pair[0].Event.KeyEvent=(KEY_EVENT_RECORD){TRUE,1,vk,(WORD)MapVirtualKey(vk,0),{ch},modifiers};
    pair[1]=pair[0];
    pair[1].Event.KeyEvent.bKeyDown=FALSE;
    DWORD sent=0;
    return WriteConsoleInputW(input,pair,2,&sent) && sent==2;
}

int main(void) {
    FILE *log=stderr;
    char path[MAX_PATH],file[MAX_PATH];
    if (!GetTempPathA(MAX_PATH,path) || !GetTempFileNameA(path,"n x",0,file)) return 1;
    FILE *initial=fopen(file,"wb");
    if (!initial) return 1;
    fputs("bc\r\n",initial);
    fclose(initial);
    FreeConsole();
    if (!AllocConsole()) { fprintf(log,"Cannot allocate a test console\n"); return 1; }
    HANDLE input=CreateFileA("CONIN$",GENERIC_READ|GENERIC_WRITE,FILE_SHARE_READ|FILE_SHARE_WRITE,NULL,OPEN_EXISTING,0,NULL);
    if (input==INVALID_HANDLE_VALUE) { fprintf(log,"No console input %lu\n",GetLastError()); return 1; }
    // CTest redirects the standard handles. Attach the editor to the private
    // console explicitly while keeping the test log on CTest's stderr.
    SECURITY_ATTRIBUTES inherit={sizeof inherit,NULL,TRUE};
    HANDLE screen=CreateFileA("CONOUT$",GENERIC_READ|GENERIC_WRITE,FILE_SHARE_READ|FILE_SHARE_WRITE,&inherit,OPEN_EXISTING,0,NULL);
    if (screen==INVALID_HANDLE_VALUE || !SetHandleInformation(input,HANDLE_FLAG_INHERIT,HANDLE_FLAG_INHERIT)) {
        fprintf(log,"Cannot attach test console %lu\n",GetLastError());
        return 1;
    }
    STARTUPINFOA si={sizeof si};
    si.dwFlags=STARTF_USESTDHANDLES;
    si.hStdInput=input;
    si.hStdOutput=si.hStdError=screen;
    char *args[]={".\\nx2.exe","--no-profile",file,NULL};
    HANDLE child=start_child(args,&si,NULL);
    CloseHandle(screen);
    if (!child) { fprintf(log,"Launcher failed %lu\n",GetLastError()); return 1; }
    int ok=0;
    for (int i=0;i<600;i++) {
        if (WaitForSingleObject(child,100)==WAIT_OBJECT_0) break;
        char line[24];
        DWORD n;
        // PDCurses switches the active console buffer during initscr().
        HANDLE output=CreateFileA("CONOUT$",GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_WRITE,NULL,OPEN_EXISTING,0,NULL);
        if (output==INVALID_HANDLE_VALUE) continue;
        BOOL readOK=ReadConsoleOutputCharacterA(output,line,sizeof(line)-1,(COORD){0,0},&n);
        CloseHandle(output);
        if (!readOK) continue;
        line[n]=0;
        if (i%50==0) fprintf(log,"Console: %.23s\n",line);
        if (!strstr(line,"nx2 1/1")) continue;
        if (!key(input,'A','a',0) || !key(input,VK_ESCAPE,27,0)) break;
        Sleep(300);
        for (const char *p="xupper";*p;p++) key(input,*p-'a'+'A',*p,0);
        if (!key(input,VK_RETURN,13,0) || !key(input,VK_F4,0,0) || !key(input,'Q',17,LEFT_CTRL_PRESSED)) break;
        if (WaitForSingleObject(child,60000)!=WAIT_OBJECT_0) break;
        FILE *f=fopen(file,"rb");
        if (f) {
            char bytes[8]={0};
            ok=fread(bytes,1,sizeof bytes,f)==5 && !memcmp(bytes,"ABC\r\n",5);
            if (!ok) fprintf(log,"Unexpected saved text: %.8s\n",bytes);
            fclose(f);
        }
        break;
    }
    if (!ok) {
        DWORD code;
        GetExitCodeProcess(child,&code);
        fprintf(log,"nx2 console smoke test failed, launcher status %lu\n",code);
        if (code==STILL_ACTIVE) TerminateProcess(child,1);
    }
    CloseHandle(child);
    CloseHandle(input);
    DeleteFileA(file);
    return ok ? 0 : 1;
}

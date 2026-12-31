/* Terminal-only RXPA bridge to the existing keyword/DSLSH scanner.
   crxcurses and this module share the process's system ncurses screen. */
#ifdef __linux__
#define _GNU_SOURCE
#endif
#ifdef _WIN32
#include "winprocess.h"
#undef MOUSE_MOVED
#endif
#include <wchar.h>
#include <ncurses.h>
#include <stdlib.h>
#include <string.h>
#include "crexxpa.h"
#include "keywords.h"

static KeywordSet *syntax;
static const ColourSpan *spans;
static size_t span_count;
static short pairs[256];
static int next_pair, colours, extended_colours;
/* Translate CRLF in one pass. A lone CR is the invalid-input marker. */
PROCEDURE(convert_eol) {
    const char *src = GETSTRING(ARG0);
    int encode = GETINT(ARG1);
    size_t bytes = strlen(src);
    if (encode) for (const char *p = src; *p; ++p) bytes += *p == '\n';
    char *out = malloc(bytes+1);
    if (!out) RETURNSIGNAL(SIGNAL_FAILURE,"Cannot allocate newline conversion buffer")
    char *dst = out;
    while (*src) {
        if (encode) {
            if (*src == '\n') *dst++ = '\r';
        } else if (*src == '\r' && src[1] == '\n') ++src;
        else if (*src == '\n' || *src == '\r') {
            dst = out;
            *dst++ = '\r';
            break;
        }
        *dst++ = *src++;
    }
    *dst = 0;
    SETSTRING(RETURN,out);
    free(out);
    RESETSIGNAL
}


static short pair_for(int bg, int fg) {
    static const int pc[] = {0,4,2,6,1,5,3,7,8,12,10,14,9,13,11,15};
    if (!colours) return 0;
    int ink = fg < 0 ? 15 : pc[fg];
    static const short vivid[] = {244,111,120,87,210,213,227,231};
    if (extended_colours && fg >= 8) ink = vivid[fg-8];
    for (int i = 11; i < next_pair; ++i)
        if (pairs[i] == (bg+1)*17+fg+1) return i;
    if (next_pair >= COLOR_PAIRS || next_pair >= 256) return 1;
    /* Unspecified syntax backgrounds inherit the active DATA colour. */
    short unused, paper = COLOR_BLUE;
    if (bg < 0) pair_content(1,&unused,&paper);
    else paper = pc[bg];
    if (init_pair(next_pair, ink % COLORS, paper % COLORS) == ERR) return 1;
    pairs[next_pair] = (bg+1)*17+fg+1;
    return next_pair++;
}

/* Profile colours use OS/2 PC indices. Keep syntax pairs separate so
   switching profiles restores the default nx2 palette as well. */
static int bright[11];
static int styled;

static void defaults(void) {
    short blue = extended_colours ? 18 : COLOR_BLUE;
    init_pair(1,COLOR_WHITE,blue);
    init_pair(2,COLOR_WHITE,extended_colours ? 244 : COLOR_BLACK);
    init_pair(3,COLOR_WHITE,extended_colours ? 30 : COLOR_CYAN);
    init_pair(4,COLOR_CYAN,blue);
    init_pair(5,COLOR_YELLOW,blue);
    init_pair(6,COLOR_GREEN,blue);
    init_pair(7,extended_colours ? 249 : COLOR_WHITE,blue);
    for (int i=8; i<=10 && i<COLOR_PAIRS; ++i) init_pair(i,COLOR_CYAN,blue);
    for (int i=1; i<=10; ++i) bright[i] = i != 7;
    next_pair = 11;
    styled = 0;
}

PROCEDURE(set_palette) {
    int id = GETINT(ARG0), fg = GETINT(ARG1), bg = GETINT(ARG2);
    static const short pc[] = {0,4,2,6,1,5,3,7,8,12,10,14,9,13,11,15};
    static const short ega[] = {16,19,34,37,124,127,130,250,240,63,83,87,203,207,227,231};
    if (colours) {
        if (id == 0) defaults();
        else if (id == -1) {
            bkgd(COLOR_PAIR(1) | (bright[1] ? A_BOLD : 0));
            attrset(COLOR_PAIR(1) | (bright[1] ? A_BOLD : 0));
        } else if (id > 0 && id <= 10 && id < COLOR_PAIRS && fg >= 0 && fg < 16 && bg >= 0 && bg < 16) {
            const short *map = extended_colours ? ega : pc;
            init_pair(id,map[fg]%COLORS,map[bg]%COLORS);
            bright[id] = COLORS < 16 && fg >= 8;
            styled = 1;
        }
    }
    RESETSIGNAL
}

/* crxcurses returns [SPECIAL-hex] for F keys above F12. The numeric
   constants differ between ncurses and PDCurses. */
PROCEDURE(shifted_key) {
    long code = strtol(GETSTRING(ARG0), NULL, 16);
    int number = 0;
    for (int i = 13; i <= 24; ++i)
        if (code == KEY_F(i)) number = i;
    SETINT(RETURN,number);
    RESETSIGNAL
}

PROCEDURE(setup) {
    /* Preserve LF (Ctrl-J) separately from CR through crxcurses. */
    nonl();
#ifndef _WIN32
    define_key("\n",KEY_FIND);
    static const char *shifted[] = {
        "\033[1;2P","\033[1;2Q","\033[1;2R","\033[1;2S",
        "\033[15;2~","\033[17;2~","\033[18;2~","\033[19;2~",
        "\033[20;2~","\033[21;2~","\033[23;2~","\033[24;2~"
    };
    for (int i = 0; i < 12; ++i) define_key(shifted[i],KEY_F(i+13));
    /* xterm modifiers, CSI-u and modifyOtherKeys. crxcurses exposes
       these ncurses key names even on systems without extended F keys. */
    define_key("\033[21;3~",KEY_PREVIOUS);
    define_key("\033[3;5~",KEY_CANCEL);
    define_key("\033[13;5u",KEY_REDO);
    define_key("\033[27;5;13~",KEY_REDO);
#endif
    colours = has_colors() && start_color() == OK && COLORS >= 8 && COLOR_PAIRS >= 8;
    extended_colours = colours && COLORS >= 256;
#ifdef _WIN32
    /* WinCon emits raw ANSI sequences for indices above 15 on legacy hosts. */
    extended_colours = extended_colours && getenv("WT_SESSION") != NULL;
#endif
    if (colours) {
        defaults();
        bkgd(COLOR_PAIR(1) | A_BOLD);
    }
    RESETSIGNAL
}

PROCEDURE(scan_text) {
    if (GETINT(ARG(3))) {
        keywords_close(syntax);
        syntax = NULL;
        if (GETINT(ARG(3)) > 0) syntax = keywords_open(GETSTRING(ARG0),GETSTRING(ARG1));
    }
    const char *text = GETSTRING(ARG2);
    span_count = 0;
    spans = syntax ? keywords_scan(syntax,text,strlen(text),0,&span_count) : NULL;
    SETINT(RETURN,keywords_status(syntax));
    RESETSIGNAL
}

PROCEDURE(flow_text) {
    int point = GETINT(ARG2)-1;
    const char *reply = text_flow(GETSTRING(ARG0),GETSTRING(ARG1),&point,0);
    SETINT(ARG2,point+1);
    SETSTRING(RETURN,(char *)reply);
    RESETSIGNAL
}
PROCEDURE(filter_lines) {
    const char *reply = line_filter(GETSTRING(ARG0),GETSTRING(ARG1),GETSTRING(ARG2),GETINT(ARG(3)),GETINT(ARG(4)));
    SETSTRING(RETURN,(char *)reply);
    RESETSIGNAL
}
PROCEDURE(macro_lines) {
    const char *reply = line_filter_macro(GETSTRING(ARG0),GETSTRING(ARG1),GETSTRING(ARG2),GETINT(ARG(3)),GETINT(ARG(4)));
    SETSTRING(RETURN,(char *)reply);
    RESETSIGNAL
}
PROCEDURE(overwrite_hex) {
    const char *reply = hex_edit(GETSTRING(ARG0),GETINT(ARG1),GETINT(ARG2),GETSTRING(ARG(3))[0]);
    SETSTRING(RETURN,(char *)reply);
    RESETSIGNAL
}
PROCEDURE(preview_lines) {
    const char *reply = line_preview(GETSTRING(ARG0),GETSTRING(ARG1));
    SETSTRING(RETURN,(char *)reply);
    RESETSIGNAL
}

/* RXPA arrays are zero-based, editor offsets and rows are one-based.
   Count UTF-8 leading bytes once instead of repeatedly searching by scalar. */
PROCEDURE(line_index) {
    const unsigned char *text = (const unsigned char *)GETSTRING(ARG0);
    size_t rows = 1, index = 0, pos = 1;
    for (const unsigned char *s = text; *s; ++s) rows += *s == '\n';
    SETARRAYHI(ARG1,rows+1);
    SETIARRAY(ARG1,index++,1);
    for (; *text; ++text) {
        if ((*text & 0xc0) != 0x80) ++pos;
        if (*text == '\n') SETIARRAY(ARG1,index++,pos);
    }
    SETIARRAY(ARG1,index,pos+1);
    SETINT(RETURN,rows);
    RESETSIGNAL
}

/* Cursor, tabs, clipping, syntax and marks must all use the same cell map. */
#ifdef _WIN32
PDCEX int PDC_wcwidth(int32_t);
static int glyph(const char **s, wchar_t *ch, int cell) {
    unsigned char first = **s;
    int len = first < 128 ? 1 : first < 224 ? 2 : first < 240 ? 3 : 4;
    WCHAR units[2];
    int n = strnlen(*s,len)==len ? MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,*s,len,units,2) : 0;
    if (!n) { *ch=L'?'; ++*s; return 1; }
    *s += len;
    *ch = units[0];
    int code = n==1 ? units[0] : 0x10000+((units[0]-0xd800)<<10)+(units[1]-0xdc00);
    if (code=='\t') return 8-cell%8;
    int width = PDC_wcwidth(code);
    if (width<0) { *ch=L'.'; return 1; }
    return width;
}
#else
static int glyph(const char **s, wchar_t *ch, int cell) {
    int len = mbtowc(ch,*s,MB_CUR_MAX);
    if (len <= 0) { *ch = L'?'; len = 1; }
    *s += len;
    if (*ch == L'\t') return 8-cell%8;
    int width = wcwidth(*ch);
    if (width < 0) { *ch = L'.'; return 1; }
    return width;
}
#endif

PROCEDURE(cells) {
    const char *s = GETSTRING(ARG0);
    int cell = 0;
    wchar_t ch;
    while (*s) cell += glyph(&s,&ch,cell);
    SETINT(RETURN,cell);
    RESETSIGNAL
}

PROCEDURE(draw_line) {
    int y = GETINT(ARG0), x = GETINT(ARG1), scroll = GETINT(ARG2);
    const char *s = GETSTRING(ARG(3));
    size_t start = GETINT(ARG(4));
    int first = GETINT(ARG(5)), last = GETINT(ARG(6));
    int area = COLS-x-1;
    if (y < 0 || y >= LINES || x < 0 || area <= 0) return;
    size_t low = 0, high = span_count;
    while (low < high) {
        size_t mid = low+(high-low)/2;
        if (spans[mid].start+spans[mid].length <= start) low = mid+1;
        else high = mid;
    }
    int cell = 0, col = 1;
    move(y,x);
    while (*s && cell < scroll+area) {
        wchar_t ch;
        const char *begin = s;
        int width = glyph(&s,&ch,cell);
        int left = cell-scroll;
        cell += width;
        size_t at = start+col-1;
        int marked = first == 0 || (first > 0 && col >= first && col <= last);
        ++col;
        if (cell <= scroll) continue;
        while (low < span_count && spans[low].start+spans[low].length <= at) ++low;
        int pair = 1, bold = !colours || bright[1];
        if (marked) { pair = 2; bold = !colours || bright[2]; }
        else if (low < span_count && spans[low].start <= at) {
            ColourSpan span = spans[low];
            int fg = span.fg;
            if (span.bg < 0 && fg >= 0 && fg < 7) fg += 8;
            bold = fg >= 8 || fg < 0;
#ifdef _WIN32
            /* Use the native bold yellow pair for default string highlighting.
               Keep custom palettes and explicit backgrounds independent. */
            if (fg == 14 && span.bg == -1 && !styled)
                pair = 5;
            else
#endif
                pair = pair_for(span.bg,fg);
        }
        attrset((colours ? COLOR_PAIR(pair) : (marked ? A_REVERSE : 0)) | (bold ? A_BOLD : 0));
        if (ch == L'\t' || left < 0 || left+width > area) {
            for (int j = left < 0 ? 0 : left; j < area && j < left+width; ++j) addch(' ');
        } else {
            if (ch == L'.' || ch == L'?') addch(ch); else addnstr(begin,(int)(s-begin));
        }
    }
    if (first == 0) {
        attrset((colours ? COLOR_PAIR(2) : A_REVERSE) | (bright[2] ? A_BOLD : 0));
        for (int j = cell < scroll ? 0 : cell-scroll; j < area; ++j) addch(' ');
    }
    attrset((colours ? COLOR_PAIR(1) : 0) | (bright[1] ? A_BOLD : 0));
    RESETSIGNAL
}

/* Keep the gutter lighter than the bold editor text. */
PROCEDURE(gutter) {
    int y = GETINT(ARG0), active = GETINT(ARG1), width = GETINT(ARG2);
    if (y >= 0 && y < LINES && width > 0 && COLS >= width) {
        mvaddstr(y,width-1,"│");
        mvchgat(y,0,width,(styled ? bright[active ? 6 : 7] : active) ? A_BOLD : A_NORMAL,colours ? (active ? 6 : 7) : 0,NULL);
    }
    RESETSIGNAL
}

PROCEDURE(set_style) {
    int n = GETINT(ARG0);
    if (n > 7 && n <= 10 && (!colours || n >= COLOR_PAIRS)) n = 4;
    if (n >= 1 && n <= 10) {
        attr_t attr = (!colours || bright[n] ? A_BOLD : 0);
        /* paint leaves the last cell blank to avoid wrapping at the corner. */
        if (n != 1 && getcurx(stdscr) == 0) {
            int y = getcury(stdscr);
            mvchgat(y,COLS-1,1,attr,colours ? n : 0,NULL);
            move(y,0);
        }
        attrset((colours ? COLOR_PAIR(n) : (n==2 || n==4 ? A_REVERSE : 0)) | attr);
    }
    RESETSIGNAL
}

#include "nxsession.h"
#include "filelist.h"
LOADFUNCS
ADDPROC(file_list,"nxnative.filelist","b",".string","path=.string,resume=.int");
ADDPROC(flow_text,"nxnative.textflow","b",".string","request=.string,text=.string,expose point=.int");
ADDPROC(filter_lines,"nxnative.linefilter","b",".string","request=.string,text=.string,mask=.string,first=.int,last=.int");
ADDPROC(macro_lines,"nxnative.macrofilter","b",".string","request=.string,text=.string,mask=.string,first=.int,last=.int");
ADDPROC(overwrite_hex,"nxnative.hexdigit","b",".string","text=.string,row=.int,col=.int,digit=.string");
ADDPROC(preview_lines,"nxnative.preview","b",".string","text=.string,mask=.string");
ADDPROC(set_palette,"nxnative.palette","b",".void","id=.int,fg=.int,bg=.int");
ADDPROC(convert_eol,"nxnative.crlf","b",".string","text=.string,encode=.int");
ADDPROC(gutter,"nxnative.gutter","b",".void","y=.int,active=.int,width=.int");
ADDPROC(run_filter,"nxnative.filter","b",".string","path=.string,data=.string");
ADDPROC(start_macro,"nxnative.start","b",".string","name=.string,params=.string");
ADDPROC(assign_macro,"nxnative.assign","b",".void","name=.string,value=.string");
ADDPROC(reply_macro,"nxnative.reply","b",".string","status=.int");
ADDPROC(shifted_key,"nxnative.shiftedkey","b",".int","code=.string");
ADDPROC(setup,"nxnative.setup","b",".void","");
ADDPROC(scan_text,"nxnative.scan","b",".int","root=.string,name=.string,text=.string,reload=.int");
ADDPROC(line_index,"nxnative.lines","b",".int","text=.string,expose offsets=.int[]");
ADDPROC(cells,"nxnative.cells","b",".int","text=.string");
ADDPROC(draw_line,"nxnative.draw","b",".void","y=.int,x=.int,scroll=.int,text=.string,offset=.int,first=.int,last=.int");
ADDPROC(set_style,"nxnative.style","b",".void","style=.int");
ENDLOADFUNCS

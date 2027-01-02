/* Modal directory browser. Keep stdscr intact for the editor's incremental paint. */
#include <dirent.h>
#include <sys/stat.h>
#include <time.h>
#include <stdio.h>

typedef struct {
    char *name;
    int directory;
    long long bytes;
    time_t modified;
} FileRow;

static int row_order(const void *a, const void *b) {
    const FileRow *x = a, *y = b;
    if (x->directory != y->directory) return y->directory - x->directory;
    return strcmp(x->name, y->name);
}

static char *child_path(const char *dir, const char *name) {
    size_t n = strlen(dir);
    char *path = malloc(n + strlen(name) + 2);
    if (path) sprintf(path, "%s%s%s", dir, dir[n-1] == '/' ? "" : "/", name);
    return path;
}

static void free_rows(FileRow *rows, int count) {
    for (int i = 0; i < count; ++i) free(rows[i].name);
    free(rows);
}

static int read_rows(const char *dir, FileRow **result) {
    DIR *stream = opendir(dir);
    if (!stream) return -1;
    FileRow *rows = NULL;
    int count = 0;
    struct dirent *entry;
    while ((entry = readdir(stream))) {
        const char *name = entry->d_name;
        if (!strcmp(name, ".") || !strcmp(name, "..")) continue;
        char *path = child_path(dir, name);
        if (!path) goto failed;
        struct stat info;
        int ok = stat(path, &info) == 0;
        free(path);
        if (!ok || !(S_ISREG(info.st_mode) || S_ISDIR(info.st_mode))) continue;
        if (count % 64 == 0) {
            FileRow *more = realloc(rows, (count + 64) * sizeof *rows);
            if (!more) goto failed;
            rows = more;
        }
        char *label = strdup(name);
        if (!label) goto failed;
        rows[count++] = (FileRow){label, S_ISDIR(info.st_mode), info.st_size, info.st_mtime};
    }
    closedir(stream);
    if (count) qsort(rows, count, sizeof *rows, row_order);
    *result = rows;
    return count;
failed:
    closedir(stream);
    free_rows(rows, count);
    return -1;
}

static void list_text(WINDOW *win, int y, int x, int width, const char *value) {
    if (width <= 0) return;
    char *safe = strdup(value);
    if (!safe) return;
    for (unsigned char *p = (unsigned char *)safe; *p; ++p)
        if (*p < 32 || *p == 127) *p = '?';
    mvwaddnstr(win, y, x, safe, width);
    free(safe);
}

/* Avoid loading an entire archive into the VM just to reject it as text.
   loadfile still validates the full contents when the prefix looks textual. */
PROCEDURE(binary_prefix) {
    const char *path = GETSTRING(ARG0);
    struct stat info;
    int binary = 0;
    if (!stat(path,&info) && S_ISREG(info.st_mode)) {
        FILE *in = fopen(path,"rb");
        if (in) {
            unsigned char prefix[8192];
            size_t n = fread(prefix,1,sizeof prefix,in);
            binary = memchr(prefix,0,n) != NULL;
            fclose(in);
        }
    }
    SETINT(RETURN,binary);
    RESETSIGNAL
}

static char *browse_files(char *dir, const char *selected, const char *message) {
    FileRow *rows = NULL;
    int count = read_rows(dir, &rows);
    if (count < 0) { free(dir); return NULL; }
    WINDOW *win = newwin(0, 0, 0, 0);
    char *choice = NULL;
    if (!win) goto done;
    keypad(win, TRUE);
    int pos = 0, top = 0;
    if (selected) {
        for (int i = 0; i < count; ++i)
            if (!strcmp(rows[i].name, selected)) { pos = i + 1; break; }
    }
    for (;;) {
        int h, w;
        getmaxyx(win, h, w);
        int page = h > 4 ? h - 4 : 1;
        if (pos < top) top = pos;
        if (pos >= top + page) top = pos - page + 1;
        int meta = w >= 62 ? 30 : 0;
        wbkgd(win, COLOR_PAIR(1));
        werase(win);
        wattrset(win, COLOR_PAIR(4) | A_BOLD);
        mvwprintw(win, 0, 0, " nx2  FILELIST    Line %d of %d", pos+1, count+1);
        list_text(win, 1, 1, w-2, dir);
        wattrset(win, COLOR_PAIR(6) | A_BOLD);
        mvwaddstr(win, 2, 0, " Cmd  Filename");
        if (meta) mvwaddstr(win, 2, w-meta, "       Bytes  Date       Time");
        for (int i = top; i <= count && i < top + page; ++i) {
            int y = i - top + 3;
            FileRow *row = i ? &rows[i-1] : NULL;
            int folder = !row || row->directory;
            wattrset(win, COLOR_PAIR(folder ? 4 : 1) | (i == pos ? A_REVERSE : 0));
            mvwhline(win, y, 0, ' ', w);
            mvwaddstr(win, y, 1, i == pos ? "==>" : "   ");
            list_text(win, y, 6, w-meta-7, row ? row->name : "..");
            if (folder) mvwaddch(win, y, 5, '/');
            if (meta && row) {
                if (folder) mvwaddstr(win, y, w-meta+7, "<DIR>");
                else mvwprintw(win, y, w-meta, "%12lld", row->bytes);
                char stamp[24];
                struct tm *tm = localtime(&row->modified);
                if (tm && strftime(stamp, sizeof stamp, "%Y-%m-%d %H:%M", tm))
                    mvwaddstr(win, y, w-meta+14, stamp);
            }
        }
        wattrset(win, COLOR_PAIR(6) | A_BOLD);
        list_text(win, h-1, 0, w-1, *message ? message :
            " Enter=Open  F3=Exit  F7=Backward  F8=Forward  Backspace=Up");
        wmove(win, pos-top+3, 1);
        int key = wgetch(win);
        message = "";
        if (key == ERR || key == 27 || key == KEY_F(3) || key == 'q') {
            choice = strdup("");
            break;
        }
        switch (key) {
        case KEY_RESIZE: wresize(win, LINES, COLS); break;
        case KEY_UP: --pos; break;
        case KEY_DOWN: ++pos; break;
        case KEY_HOME: pos = 0; break;
        case KEY_END: pos = count; break;
        case KEY_PPAGE: case KEY_F(7): pos -= page; break;
        case KEY_NPAGE: case KEY_F(8): pos += page; break;
        case KEY_BACKSPACE: case 8: case 127: case KEY_LEFT:
            pos = 0;
            /* fall through */
        case KEY_ENTER: case '\n': case '\r': case 'e': case 'E': case KEY_RIGHT: {
            char *next = pos ? child_path(dir, rows[pos-1].name) : strdup(dir);
            if (!next) goto done;
            if (pos && !rows[pos-1].directory) {
                choice = next;
                goto done;
            }
            if (!pos) {
                char *slash = strrchr(next, '/');
                if (!slash) { free(next); break; }
                slash[slash == next || (slash == next+2 && next[1] == ':')] = 0;
            }
            FileRow *fresh = NULL;
            int n = read_rows(next, &fresh);
            if (n < 0) {
                free(next);
                message = " Cannot read directory";
                break;
            }
            free_rows(rows, count);
            free(dir);
            dir = next;
            rows = fresh;
            count = n;
            pos = top = 0;
            break;
        }
        }
        if (pos < 0) pos = 0;
        if (pos > count) pos = count;
    }
done:
    if (win) {
        delwin(win);
        touchwin(stdscr);
        refresh();
    }
    free_rows(rows, count);
    free(dir);
    return choice;
}

PROCEDURE(file_list) {
    const char *path = GETSTRING(ARG0);
    struct stat info;
    int resume = GETINT(ARG1);
    if (!resume && (stat(path, &info) || !S_ISDIR(info.st_mode))) {
        SETSTRING(RETURN, path);
    } else {
        char *dir = strdup(path);
        if (!dir) RETURNSIGNAL(SIGNAL_FAILURE,"Cannot allocate directory path")
#ifdef _WIN32
        for (char *p = dir; *p; ++p) if (*p == '\\') *p = '/';
#endif
        const char *selected = NULL;
        if (resume) {
            char *slash = strrchr(dir, '/');
            if (!slash) {
                free(dir);
                RETURNSIGNAL(SIGNAL_FAILURE,"Missing FILELIST directory")
            }
            selected = path + (slash - dir) + 1;
            slash[1] = 0;
        }
        size_t len = strlen(dir);
        while (len > 1 && dir[len-1] == '/' && dir[len-2] != ':') dir[--len] = 0;
        char *choice = browse_files(dir, selected, GETSTRING(ARG2));
        SETSTRING(RETURN, choice ? choice : "!");
        free(choice);
    }
    RESETSIGNAL
}

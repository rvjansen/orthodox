#pragma once
#include <curses.h>

// Translate WinCon keys to the same crxcurses events used on Unix.
static inline int nx2_wgetch(WINDOW *window) {
    int key = wgetch(window);
    if (key >= ALT_A && key <= ALT_Z) {
        ungetch('a' + key - ALT_A);
        return 27;
    }
    switch (key) {
        case '\n': return KEY_FIND;
        case KEY_F(46): return KEY_PREVIOUS;
        case CTL_DEL: return KEY_CANCEL;
        case CTL_ENTER: case CTL_PADENTER: return KEY_REDO;
        case PADENTER: return KEY_ENTER;
        default: return key;
    }
}
#define wgetch(window) nx2_wgetch(window)

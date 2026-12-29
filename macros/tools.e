/* Run this file directly, or link it and issue toolsmenu. */
defc toolsmenu
   menuname = 'tools'
   buildsubmenu menuname, 10, '~Tools', '', 0, 0
   buildmenuitem menuname, 10, 1001, 'Insert ISO Date', 'date iso', 0, 0
   buildmenuitem menuname, 10, 1002, 'Longest Line', 'longest', 0, 0
   buildsubmenu menuname, 11, 'Macro', '', 0, 0
   buildmenuitem menuname, 11, 1101, 'Hide Tools', 'macro resetmenu', 0, 0
   showmenu menuname

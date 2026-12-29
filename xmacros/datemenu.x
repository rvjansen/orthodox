/* Add date commands to the Edit menu for this session. */
address X 'buildsubmenu dates, 20, Edit, "", 0, 0'
address X 'buildmenuitem dates, 20, 2001, "Insert ISO Date", date iso, 0, 0'
address X 'buildmenuitem dates, 20, 2002, "Insert European Date", date e, 0, 0'
address X 'showmenu dates'
exit

/* Portable version of Toby Thurston's DATE macro (19 Nov 1997).
   Use month/day/year in place of OS/2 national settings. */
arg fmt
stamp = date('S')
parse var stamp year +4 month +2 day +2
select
  when fmt = '' then result = date()
  when length(fmt) = 1 & pos(fmt,'BDEMNOSUW') > 0 then result = date(fmt)
  when abbrev('ISO',fmt,1) then result = year'-'month'-'day
  when abbrev('LONG',fmt,1) | abbrev('FULL',fmt,2) then do
    result = date('M') (day+0)',' year
    if abbrev('FULL',fmt,2) then result = date('W')',' result
  end
  when abbrev('SHORT',fmt,2) then result = month'/'day'/'year
  otherwise do
    'msg Use a DATE() code, ISO, SHORT, LONG or FULL'
    exit
  end
end
'keyin' result
exit

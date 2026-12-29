/* Select one space-separated item and insert it at the cursor. */
parse arg items '--t' title
if words(items) = 0 then do
  'msg Usage: chooser red green blue --t Pick a colour'
  exit
end
if title = '' then title = 'Make a selection'
'window' min(12,words(items)) 40 words(items) title
do i = 1 to words(items)
  item = word(items,i)
  label = ''
  do j = 1 to length(item)
    ch = substr(item,j,1)
    if ch = '\' then label = label || '\'
    label = label || ch
  end
  'winline' label'\nsetresult' i
end
'winwait'
if rc = 0 then 'keyin' word(items,result)
exit

/* nx2 supplies buffer-local function keys and UTF-8 drawing. */
address X
parse upper arg action
select
  when action = '' then 'boxmode 1'
  when action = '$END' then 'boxmode off'
  when action = '$ORIGIN' then 'boxmode origin'
  when action = '$DRAW' then 'boxmode draw'
  otherwise 'boxmode' action
end
exit

/* Keep matching lines. Never delete when the search fails. */
address X
parse arg needle
if needle = '' then do
  'msg Usage: xkeep text'
  exit
end
'x all'
if rc <> 0 then exit
'f "' || needle || '" all'
if rc <> 0 then do
  'reset'
  'msg No matches. Document unchanged.'
  exit
end
'del all x'
'reset'

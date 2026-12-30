/* Link this module, then use keepmatches text or showmatches text. */
defc keepmatches
   if arg(1) == '' then
      sayerror 'Supply text to keep'
      return
   endif
   x all
   if rc <> 0 then
      return
   endif
   command 'f "' || arg(1) || '" all'
   if rc <> 0 then
      reset
      sayerror 'No matches. Document unchanged.'
      return
   endif
   del all x
   reset

defc showmatches
   command 'all /' || arg(1) || '/'

defc keeponlyvisible
   del all x

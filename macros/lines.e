defc duplicate
   getline text
   insertline text, .line+1
   .line = .line+1
   sayerror 'Duplicated line'

/* EPM E command definitions */
defc prefix, pre =
   getline text, .line
   if arg(1) == '' then
      sayerror 'Supply a prefix'
      return
   endif
   replaceline arg(1) || text, .line
   .col = .col + length(arg(1))


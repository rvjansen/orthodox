/* nepm command processor. The native host implements the editing primitives. */
options levelg
import rxfnsb
parse arg request
parse var request verb rest
verb = translate(verb)
select
  when verb = 'E' | verb = 'EDIT' then say 'open' rest
  when verb = 'S' | verb = 'SAVE' then say 'save'
  when verb = 'Q' | verb = 'QUIT' then say 'close'
  when verb = 'N' | verb = 'NEXT' then say 'next'
  when verb = 'P' | verb = 'PREV' then say 'prev'
  when verb = 'NEW' then say 'new'
  when verb = 'F' | verb = 'FIND' then say 'find' rest
  when verb = 'G' | verb = 'GOTO' then say 'line' rest
  when verb = 'LINK' then say 'link' rest
  when verb = 'MACRO' then say 'macro' rest
  when verb = 'UPPER' then say 'macro upper'
  otherwise say 'error Unknown command' verb
end

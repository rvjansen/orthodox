options levelb
import rxfnsb
import llcdynamic
import rexxclassichost
import rxfs
main: procedure = .int
  arg argv = .string[]; filename = argv[1]; params = argv[2]
  source = .rxfs..source(filename,67108864)
  request = .rexxclassichost..RexxClassicHostRequest('COMMAND',filename)
  call request.setEnvironment('X')
  call request.appendText(params)
  result = llcdynamic..runprogram(source.bytes(),request,filename)
  if result.hasCondition() then do
    call rxfnsb..signalrelay(result.condition())
    return 1
  end
  return result.commandStatus()

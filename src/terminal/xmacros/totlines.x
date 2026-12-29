/* Keep EXTRACT stems in the Classic host's top-level variable pool.
   Visit exactly RING.0 files, even if several buffers are unnamed. */
address X
'extract /ring/'
files = ring.0
nonblank = 0
do files
  'extract /size/'
  lines = size.1
  'count ?? L'
  nonblank = nonblank + lines - rc
  'next_file'
end
'msg' nonblank 'non-blank lines found in' files 'file(s)'
exit

/* */

do while lines()
  parse pull f o
  c = (f-32)/1.8
  say o'09'x||c'09'x||i2t(o)
end

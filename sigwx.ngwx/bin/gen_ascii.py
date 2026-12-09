'''
A pythen program to read the data from 'sn.last' and
write the Echo Top info in ASCII to file: sn.txt
'''
f = open("./sn.last", "rb")
try:
    bytes = f.read(8192)
   #print "bytes: ", bytes
   #byte = f.read(1)
   #while byte != "":
   #    print "byte:", byte
   #    # Do stuff with byte.
   #    byte = f.read(1)
finally:
    f.close()

strs = {}
strs[0] = bytes[0:17].decode()
#print "strs[0] = ", strs[0]

for n in xrange(8192):
    if(b'1234' == bytes[n:n+4]):
        strs[1] = bytes[n:].decode()
       #print "strs[1]=", strs[1]

of = open("./sn.txt", "w")
of.write(strs[0] + "\n")
of.write(strs[1] + "\n")
of.close()


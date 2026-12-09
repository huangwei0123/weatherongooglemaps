#########################################################################

#DEFS	= 
#DEFS	= -D_XOPEN_SOURCE -D__cplusplus
DEFS	= -D_XOPEN_SOURCE
NHLCC	= nhlcc

#########################################################################

TMPROOT		= /tmp
LIBS		= -L/usr/local/lib \
		  -L/usr/local/ncarg/lib \
		  -L/usr/lib64 \
		  -lm -lc
INCS		= -I/usr/local/include \
		  -I/usr/include \
		  -I/usr/include/udunits2 \
		  -I/usr/local/ncarg/include

#TMPROOT	= /tmp
#LIBS		= -L/usr/local/lib \
#		  -L/Users/weihuang/lib/NCLDEV/lib \
#		  -Lncl -lm
#INCS		= -I/usr/local/include \
#		  -I/usr/include/udunits2 \
#		  -I/Users/weihuang/lib/NCLDEV/include

CC		= gcc
CFLAGS		= -ansi -O2 -fPIC $(DEFS)

LD		= ld
LD_OPTS		= -o
RPATHFLAG	= -Wl,-rpath,

RM		= rm -f
CP		= cp

#########################################################################

.SUFFIXES: .c .o

#########################################################################

MYLIB	= nclShmSem

C_OBJS	= sharedSS.o semNshmFuncs.o
W_OBJS	= semNshmProto.o

all: server client starter cleaner $(MYLIB).so

server:: server.c ncl_shared_memory.h sharedSS.o
	$(CC) $(CFLAGS) -c server.c
	$(CC) $(CFLAGS) -o server $(LIBS) server.o sharedSS.o

client:: client.c ncl_shared_memory.h sharedSS.o
	$(CC) $(CFLAGS) -c client.c
	$(CC) $(CFLAGS) -o client $(LIBS) client.o sharedSS.o

starter:: starter.c ncl_shared_memory.h sharedSS.o
	$(CC) $(CFLAGS) -c starter.c
	$(CC) $(CFLAGS) -o starter $(LIBS) starter.o sharedSS.o

cleaner:: cleaner.c ncl_shared_memory.h sharedSS.o
	$(CC) $(CFLAGS) -c cleaner.c
	$(CC) $(CFLAGS) -o cleaner $(LIBS) cleaner.o sharedSS.o

$(MYLIB).so:: $(C_OBJS) $(W_OBJS)
	@$(LD) $(LD_OPTS) $(MYLIB).so \
	$(LIBS) \
	$(C_OBJS) $(W_OBJS) -G

#	@$(LD) $(LD_OPTS) $(MYLIB).so $(C_OBJS) $(W_OBJS) -G

####################################################

.PHONY : clean

clean:
	@$(RM) $(MYLIB).so $(C_OBJS) $(W_OBJS) server client starter cleaner *.o *~

#########################################################################
sharedSS.o: sharedSS.c ncl_shared_memory.h
	$(CC) $(CFLAGS) -c $*.c

semNshmFuncs.o: semNshmFuncs.c ncl_shared_memory.h
	$(CC) $(CFLAGS) -c $*.c

semNshmProto.o: semNshmProto.c semNshmFuncs.o ncl_shared_memory.h
	$(NHLCC) -c $*.c


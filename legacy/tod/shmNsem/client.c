#include <stdlib.h>
#include <stdio.h>
#include <string.h>

#include <unistd.h>
#include <sys/sem.h>
#include <sys/shm.h>
#include <sys/ipc.h>
#include <sys/types.h>

#include "ncl_shared_memory.h"

key_t key_id = KEY_NUMBERS;
int sem_id = -1;
int shm_id = -1;

void  *shared_memory;
struct shared_user_ds *shared_stuff;

int main(int argc, char *argv[])
{
   int rc = 0;
   int counter = 0;
   int running = 1;
   int quit_all = 0;

   char *buffer = NULL;

   rc = start_semNshm();

   while(running)
   {
      ++counter;

      buffer = get_request();

      if(0 == counter % 3)
          sleep(1);

      if('\0' == buffer[0])
         continue;

      if(0 == strncmp(buffer, "end", 3))
         running = 0;

      if(0 == strncmp(buffer, "stop", 4))
         running = 0;

      if(0 == strncmp(buffer, "quit", 4))
      {
         running = 0;
         quit_all = 1;
      }

      free(buffer);
   }

   if(quit_all)
      rc = stop_semNshm();

   fprintf(stderr, "\n%d - finished\n", getpid());

   exit(EXIT_SUCCESS);
}


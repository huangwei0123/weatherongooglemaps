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

int main(int argc, char** argv)
{
   int id_number = 0;
   int rc = 0;
   int n = 0;

   if(argc > 1)
       id_number = atoi(argv[1]);

   if(1 > id_number)
      id_number = (int) KEY_NUMBERS;

   rc = start_semNshm_withID(id_number);

   printf("Memory Attached at %x\n", *(int*) shared_memory);
   shared_stuff = (struct shared_user_ds *)shared_memory;
   shared_stuff->head = 0;
   shared_stuff->tail = 0;
   shared_stuff->number_machines = 0;
   shared_stuff->req_pos = 0;
   shared_stuff->req_space = MAX_SHM_SIZE;

   memset(shared_stuff->requests, 0, (2*MAX_SHM_SIZE)*sizeof(int));
  
   for(n = 0; n < MAX_SHM_SIZE; ++n)
       shared_stuff->requests[n][1] = -1;

   exit(EXIT_SUCCESS);
}


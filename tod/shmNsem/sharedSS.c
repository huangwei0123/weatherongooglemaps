#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <unistd.h>
#include <sys/sem.h>
#include <sys/shm.h>
#include <sys/ipc.h>
#include <sys/types.h>

#include "ncl_shared_memory.h"

/*---------------------------------*/

int set_semvalue()
{
   union semun sem_union;
   sem_union.val = 1;

   if(semctl(sem_id, 0, SETVAL, sem_union) == -1)
      return(0);

   return(1);
}

/*-------------------------------------------*/

void del_semvalue()
{
   union semun sem_union;
   if(semctl(sem_id, 0, IPC_RMID, sem_union) == -1)
      fprintf(stderr, "Failed to delete semaphore\n");
}

/*--------------------------------------------*/
int semaphore_p()
{
   struct sembuf sem_b;
   sem_b.sem_num = 0;
   sem_b.sem_op = -1; /* P() */
   sem_b.sem_flg = SEM_UNDO;

   if(semop(sem_id, &sem_b, 1) == -1)
   {
      fprintf(stderr, "semaphore_p failed\n");
      return(0);
   }

   return(1);
}

/*------------------------------------------------*/
int semaphore_v()
{
   struct sembuf sem_b;
   sem_b.sem_num = 0;
   sem_b.sem_op = 1; /* V() */
   sem_b.sem_flg = SEM_UNDO;

   if(semop(sem_id, &sem_b, 1) == -1)
   {
      fprintf(stderr, "semaphore_v failed\n");
      return(0);
   }

   return(1);
}

int start_semNshm_withID(int id_number)
{
   key_id = (key_t)id_number;
   sem_id = semget(key_id, 1, 0666 | IPC_CREAT);

   shm_id = shmget(key_id,
                   sizeof(struct shared_user_ds),
                   0666 | IPC_CREAT);

 /*
  *printf("sem_id: %d, shm_id: %d\n", sem_id, shm_id);
  */

   if(sem_id == -1)
   {
      fprintf(stderr, "semget failed in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

   if(shm_id == -1)
   {
      fprintf(stderr, "shmget failed in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

   shared_memory = shmat(shm_id, (void *)0, 0);
   if(shared_memory == (void *)-1)
   {
      fprintf(stderr, "shmat failed in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

 /*
  *printf("Memory Attached at %x\n", *(int*)shared_memory);
  */

   shared_stuff = (struct shared_user_ds *) shared_memory;

   if(!set_semvalue())
   {
      fprintf(stderr, "Failed to initialize semaphore in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

   return 0;
}

int start_semNshm()
{
   return start_semNshm_withID((int)KEY_NUMBERS);
}

int add_machine()
{
   int pos = -1;

   if(!semaphore_p())
   {
      fprintf(stderr, "Failed to increase semaphore in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

   pos = shared_stuff->number_machines;
   if(MAX_MACHINES > pos)
      shared_stuff->machine_pid[pos] = getpid();

   ++shared_stuff->number_machines;

   if(!semaphore_v())
   {
      fprintf(stderr, "Failed to decrease semaphore in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

   if(MAX_MACHINES <= shared_stuff->number_machines)
   {
      fprintf(stderr, "Failed in file: %s, at line: %d\n", __FILE__, __LINE__);
      fprintf(stderr, "shared_stuff->number_machines = %d, ", shared_stuff->number_machines);
      fprintf(stderr, "exceeded the machine limit of %d\n", MAX_MACHINES);

      return -1;
   }

   return pos;
}

char *get_request()
{
   int pos = 0;
   int arq = 0;
   char *buffer = (char *)calloc(TEXT_SIZE, 1);

   if(!semaphore_p())
   {
      fprintf(stderr, "Failed to increase semaphore in file: %s, at line: %d\n", __FILE__, __LINE__);
      return NULL;
   }

   arq = shared_stuff->tail - shared_stuff->head;

   if(0 < arq)
   {
      pos = shared_stuff->head % MAX_SHM_SIZE;
      strncpy(buffer, shared_stuff->storage[pos], TEXT_SIZE);

    /*
     *fprintf(stderr, "pos = %d, shared_stuff->head = %d, shared_stuff->tail = %d\n",
     *                 pos, shared_stuff->head, shared_stuff->tail);
     *fprintf(stderr, "Got: <%s>\n", buffer);
     */

      ++shared_stuff->head;
   }

   if(!semaphore_v())
   {
      fprintf(stderr, "Failed to decrease semaphore in file: %s, at line: %d\n", __FILE__, __LINE__);
      return NULL;
   }

   return buffer;
}

int stop_semNshm()
{
   int rc = 0;

   rc = shmdt(shared_memory);

   if(-1 == rc)
   {
      fprintf(stderr, "shmdt failed  in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

   rc = shmctl(shm_id, IPC_RMID, 0);

   if(-1 == rc)
   {
      fprintf(stderr, "failed to remove shm ID in file: %s, at line: %d\n", __FILE__, __LINE__);
      return -1;
   }

   del_semvalue();

   return rc;
}

int set_req_busy(int reg)
{
   int n;
   int my_pos = -1;

 /*Lock the shared memory*/
   if(!semaphore_p())
      return -1;

 /*Find a position to put my request.*/

   if(MAX_SHM_SIZE/2 > shared_stuff->req_pos)
   {
      my_pos = shared_stuff->req_pos;
      shared_stuff->requests[my_pos][0] = reg;
      shared_stuff->requests[my_pos][1] = 1;
      ++shared_stuff->req_pos;
   }
   else
   {
    /*Sine queue is half full, we'd better do some clean-up work, if possible.*/
      n = shared_stuff->req_pos - 1;
      while(n)
      {
          if(-1 != shared_stuff->requests[n][1])
             break;

           --shared_stuff->req_pos;
           --n;
      }

      for(n = 0; n < shared_stuff->req_pos; ++n)
      {
          if(-1 == shared_stuff->requests[n][1])
          {
             my_pos = n;
             shared_stuff->requests[my_pos][0] = reg;
             shared_stuff->requests[my_pos][1] = 1;
             break;
          }
      }

      if((0 > my_pos) && (MAX_SHM_SIZE > shared_stuff->req_pos))
      {
         my_pos = shared_stuff->req_pos;
         shared_stuff->requests[my_pos][0] = reg;
         shared_stuff->requests[my_pos][1] = 1;
         ++shared_stuff->req_pos;
      }
   }

 /*UnLock the shared memory*/
   if(!semaphore_v())
      return -1;

   return my_pos;
}

void set_req_done(int my_pos)
{
  /*Do not need to look, as the position is only for this request.*/
    shared_stuff->requests[my_pos][1] = 0;
}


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

/*
char productName[] = "turbulence_tile";
char productName[] = "precip_tile";
char productName[] = "wind_tile";
*/
char productName[] = "surface_contours_tile";

void adjust_headNtail()
{
   if(!semaphore_p())
      exit(EXIT_FAILURE);

   if(MAX_SHM_SIZE < shared_stuff->head)
   {
      shared_stuff->head -= MAX_SHM_SIZE;
      shared_stuff->tail -= MAX_SHM_SIZE;
   }

   if(!semaphore_v())
      exit(EXIT_FAILURE);
}

int main(int argc, char** argv)
{
   char buffer[TEXT_SIZE];
   int wait_counter = 0;
   int pos = 0;
   int space = 0;

   int nx = 64;
   int ny = 64;
   int np = 4;
   int zl = 6;
   int i=0, j=0;
   int n = 0;

   int rc = 0;

   rc = start_semNshm();

   printf("Memory Attached at %x\n", *(int*) shared_memory);
   shared_stuff = (struct shared_user_ds *)shared_memory;
   shared_stuff->head = 0;
   shared_stuff->tail = 0;
   shared_stuff->number_machines = 0;

   for(n = 0; n < zl; ++n)
   {
      memset(buffer, 0, TEXT_SIZE);
      sprintf(buffer, "productName=%s|minX=%d|minY=%d|zoomLevel=%d", productName, i, j, n);
      strcat(buffer, "|flPressure=500|fcHour=12|outDir=/home/whuang/gm/images");
      pos = shared_stuff->tail;
      strncpy(shared_stuff->storage[pos], buffer, TEXT_SIZE);
      ++shared_stuff->tail;
   }

   for(j = 0; j < ny; ++j)
   {
      for(i = 0; i < nx; ++i)
      {
         memset(buffer, 0, TEXT_SIZE);
         sprintf(buffer, "productName=%s|minX=%d|minY=%d|zoomLevel=%d", productName, i, j, zl);
         strcat(buffer, "|flPressure=500|fcHour=12|outDir=/home/whuang/gm/images");

         wait_counter = 0;

         space = MAX_SHM_SIZE - (shared_stuff->tail - shared_stuff->head);

         while(2 > space)
         {
            sleep(1);
            ++wait_counter;
            fprintf(stderr, "Waiting %d\n", wait_counter);

            space = MAX_SHM_SIZE - (shared_stuff->tail - shared_stuff->head);
         }

         fprintf(stderr, "Request %d: <%s>\n", shared_stuff->tail, buffer);
         pos = shared_stuff->tail % MAX_SHM_SIZE;
         strncpy(shared_stuff->storage[pos], buffer, TEXT_SIZE);
         if(MAX_SHM_SIZE < shared_stuff->head)
            adjust_headNtail();

         ++shared_stuff->tail;
      }
      sleep(1);
   }

   for(n = 0; n < np; ++n)
   {
      memset(buffer, 0, TEXT_SIZE);
      sprintf(buffer, "%s", "stop");
      pos = shared_stuff->tail % MAX_SHM_SIZE;
      strncpy(shared_stuff->storage[pos], buffer, TEXT_SIZE);
      ++shared_stuff->tail;
   }

   if (shmdt(shared_memory) == -1)
   {
      fprintf(stderr, "shmdt failed\n");
      exit(EXIT_FAILURE);
   }

   exit(EXIT_SUCCESS);
}


#include <stdio.h>
#include <time.h>
#include <stdint.h>
#include <sys/time.h>

int write_req(char* reqstr)
{
   int req = -1;
   int space = 0;
   int cur_wait = 0;
   int max_wait = 5000000;
   char buf[TEXT_SIZE];

   struct timespec ts;
   ts.tv_sec = 0;
   ts.tv_nsec = 1000;

 /*Lock the shared memory*/
   if(!semaphore_p())
      return -1;

   if(MAX_SHM_SIZE < shared_stuff->head)
   {
      shared_stuff->head -= MAX_SHM_SIZE;
      shared_stuff->tail -= MAX_SHM_SIZE;
   }

   space = MAX_SHM_SIZE - (shared_stuff->tail - shared_stuff->head);

   while((1 > space) && (cur_wait < max_wait))
   {
      nanosleep(&ts, NULL);
      space = MAX_SHM_SIZE - (shared_stuff->tail - shared_stuff->head);
      ++cur_wait;
   }

   if(1 < space)
   {
      req = shared_stuff->tail % MAX_SHM_SIZE;
      sprintf(shared_stuff->storage[req], "req=%d|%s", req, reqstr);
      ++shared_stuff->tail;
   }

 /*UnLock the shared memory*/
   if(!semaphore_v())
      return -1;

   return req;
}

int wait(int reg)
{
   int n;
   int my_pos = -1;
   int cur_wait = 0;
   int max_wait = 5000000;

   struct timespec ts;
   ts.tv_sec = 0;
   ts.tv_nsec = 1000;

 /*should be no need to lock shared memory,
  *as we just check the status.
  */
 
 /*Find the position of my request.*/

   for(n = 0; n < shared_stuff->req_pos; ++n)
   {
       if(req == shared_stuff->requests[n][0])
       {
          my_pos = n;
          break;
       }
   }

 /*Wait till request finish, or time-out*/

   while(cur_wait < max_wait)
   {
      if(shared_stuff->requests[my_pos][1])
         nanosleep(&ts, NULL);
      else
      {
         shared_stuff->requests[my_pos][1] = -1;
         return 0;
      }
      ++cur_wait;
   }

   return -1;
}


int wait(int reg)
{
   int cur_wait = 0;
   int max_wait = 5000000;

   struct timespec ts;
   ts.tv_sec = 0;
   ts.tv_nsec = 1000;

   while(cur_wait < max_wait)
   {
      if(shared_stuff->status[req])
         nanosleep(&ts, NULL);
      else
         return 0;
      ++cur_wait;
   }

   return -1;
}


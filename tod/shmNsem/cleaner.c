#include <unistd.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

#include <sys/shm.h>

#include "ncl_shared_memory.h"

key_t key_id = KEY_NUMBERS;
int sem_id = -1;
int shm_id = -1;

void  *shared_memory;
struct shared_user_ds *shared_stuff;

int main(int argc, char** argv)
{
   int rc = stop_semNshm();

   exit(EXIT_SUCCESS);
}


#ifndef _ncl_shared_memory_H
#define _ncl_shared_memory_H

/*
**References:
**	http://www.cs.cf.ac.uk/Dave/C/node27.html
**/

#define MAX_SHM_SIZE    1024
#define TEXT_SIZE       256
#define MAX_MACHINES    16
#define KEY_NUMBERS	9441622

#ifdef _XOPEN_SOURCE
union semun
{
   int val;
   struct semid_ds *buf;
   unsigned short *array;
};
#endif

struct shared_user_ds
{
   int head;
   int tail;
   char storage[MAX_SHM_SIZE][TEXT_SIZE];

   int number_machines;
   int machine_pid[MAX_MACHINES];

   int req_pos;
   int req_space;
   int requests[MAX_SHM_SIZE][2];
};

extern key_t key_id;
extern int sem_id;
extern int shm_id;

extern void  *shared_memory;
extern struct shared_user_ds *shared_stuff;

extern int  start_semNshm();
extern int  start_semNshm_withID(int id_number);
extern char *get_request();
extern int  stop_semNshm();

extern int  set_req_busy(int reg);
extern void set_req_done(int my_pos);

extern int  set_semvalue(void);
extern void del_semvalue(void);

extern int  semaphore_p(void);
extern int  semaphore_v(void);

extern int *get_nearby_tile(int cxp, int cyp, int nx, int ny, short *work);

#endif


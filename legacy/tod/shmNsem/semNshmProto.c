/*
 * $Id$
 */
#ifdef __cplusplus
extern "C" {
#endif

#include <stdio.h>
#include <sys/types.h>
#include <unistd.h>

#include <ncarg/hlu/hlu.h>
#include <ncarg/hlu/NresDB.h>
#include <ncarg/ncl/defs.h>
#include <ncarg/ncl/NclDataDefs.h>
#include <ncarg/ncl/NclBuiltInSupport.h>
#include <ncarg/ncl/NclBuiltIns.h>

#include "ncl_shared_memory.h"

key_t key_id = KEY_NUMBERS;
int sem_id = -1;
int shm_id = -1;

void  *shared_memory;
struct shared_user_ds *shared_stuff;

extern NhlErrorTypes _NclIstart_semNshm();
extern NhlErrorTypes _NclIstart_semNshm_withID();
extern NhlErrorTypes _NclIget_a_request();
extern NhlErrorTypes _NclIstop_semNshm();

extern NhlErrorTypes _NclIset_req_busy();
extern NhlErrorTypes _NclIset_req_done();

extern NhlErrorTypes _NclIgetpid();
extern NhlErrorTypes _NclIget_nearby_tile();

NhlErrorTypes _NclIstart_semNshm(void)
{
    start_semNshm();

    return(NhlNOERROR);
}

NhlErrorTypes _NclIstart_semNshm_withID()
{
  int *ids = NULL;
  ng_size_t ids_dimsizes[1];

/*
 *Retrieve arguments from NCL function call. It doesn't matter
 *what order you call them in.
 */
  ids = (int *) NclGetArgValue(0,
                               1,
                               NULL,
                               ids_dimsizes,
                               NULL,
                               NULL,
                               NULL,
                               1);
    start_semNshm_withID(ids[0]);

    return(NhlNOERROR);
}

NhlErrorTypes _NclIstop_semNshm(void)
{
    stop_semNshm();

    return(NhlNOERROR);
}

NhlErrorTypes _NclIget_a_request(void)
{
    NclQuark *new_string;
    int ndim = 1;
    ng_size_t dimsz[1] = { 1 };
    char *buf = get_request();

    new_string = (NclQuark *) NclMalloc(sizeof(NclQuark));
    if (! new_string)
    {
        NHLPERROR((NhlFATAL,ENOMEM,NULL));
        return NhlFATAL;
    }

    new_string[0] = NrmStringToQuark(buf);

    NclFree(buf);

  /*dimsz[0] = 1;*/
    return NclReturnValue(new_string, ndim, dimsz, NULL, NCL_string, 0);
}

NhlErrorTypes _NclIgetpid(void)
{
  ng_size_t ret_dimsizes[1];
  int *pid = (int *)NclCalloc(1, sizeof(int));

  pid[0] = getpid();

  ret_dimsizes[0] = 1;

  return(NclReturnValue(pid, 1, ret_dimsizes, NULL, NCL_int, 1));
}

NhlErrorTypes _NclIget_nearby_tile(void)
{
  int *cxp = NULL;
  int *cyp = NULL;
  ng_size_t cxy_dimsizes[1];
  short *work;
  ng_size_t work_dimsizes[1];

  int *tile_idx = NULL;
  ng_size_t ret_dimsizes[1];

  int nx, ny;
/*
 *Retrieve arguments from NCL function call. It doesn't matter
 *what order you call them in.
 */
  cxp = (int *) NclGetArgValue(0,
                               3,
                               NULL,
                               cxy_dimsizes,
                               NULL,
                               NULL,
                               NULL,
                               1);
  cyp = (int *) NclGetArgValue(1,
                               3,
                               NULL,
                               cxy_dimsizes,
                               NULL,
                               NULL,
                               NULL,
                               1);
  work = (short *) NclGetArgValue(2,
                                  3,
                                  NULL,
                                  work_dimsizes,
                                  NULL,
                                  NULL,
                                  NULL,
                                  1);

  nx = (int) work_dimsizes[1];
  ny = (int) work_dimsizes[0];

/*
 *fprintf(stderr, "file: %s, line: %d\n", __FILE__, __LINE__);
 *fprintf(stderr, "cxp[0] = %d, cyp[0] = %d, nx = %d, ny = %d\n",
 *                 cxp[0], cyp[0], nx, ny);
 */

  tile_idx = get_nearby_tile(cxp[0], cyp[0], nx, ny, work);

/*
 *fprintf(stderr, "file: %s, line: %d\n", __FILE__, __LINE__);
 *fprintf(stderr, "tile_idx[0] = %d, tile_idx[1] = %d\n", tile_idx[0], tile_idx[1]);
 */

  ret_dimsizes[0] = 2;

  return(NclReturnValue(tile_idx, 1, ret_dimsizes, NULL, NCL_int, 1));
}

NhlErrorTypes _NclIset_req_busy(void)
{
   int *req = NULL;
   ng_size_t req_dimsizes[1];

   int *my_pos = NULL;
   ng_size_t ret_dimsizes[1];

 /*
  *Retrieve arguments from NCL function call. It doesn't matter
  *what order you call them in.
  */
   req = (int *) NclGetArgValue(0,
                                1,
                                NULL,
                                req_dimsizes,
                                NULL,
                                NULL,
                                NULL,
                                1);

   my_pos = (int *) NclMalloc(sizeof(int));

   my_pos[0] = set_req_busy(req[0]);

   ret_dimsizes[0] = 1;

   return(NclReturnValue(my_pos, 1, ret_dimsizes, NULL, NCL_int, 1));
}

NhlErrorTypes _NclIset_req_done(void)
{
   int *pos = NULL;
   ng_size_t pos_dimsizes[1];

 /*
  *Retrieve arguments from NCL function call. It doesn't matter
  *what order you call them in.
  */
   pos = (int *) NclGetArgValue(0,
                                1,
                                NULL,
                                pos_dimsizes,
                                NULL,
                                NULL,
                                NULL,
                                1);
   set_req_done(pos[0]);

   return(NhlNOERROR);
}

void Init()
{
   void *args;
   ng_size_t dimsizes[NCL_MAX_DIMENSIONS];
   int nargs = 0;

   nargs = 0;
   args = NewArgs(0);
   NclRegisterProc(_NclIstart_semNshm, args, "start_semNshm", nargs);

 /*
  *Register start_semNshm_withID
  */

   nargs = 1;
   args = NewArgs(nargs);

   dimsizes[0] = 1;
   SetArgTemplate(args,0,"integer",1,dimsizes);
   NclRegisterFunc(_NclIstart_semNshm_withID,args,"start_semNshm_withID",nargs);

   nargs = 0;
   args = NewArgs(0);
   NclRegisterFunc(_NclIget_a_request, args, "get_a_request", nargs);

   nargs = 0;
   args = NewArgs(0);
   NclRegisterProc(_NclIstop_semNshm, args, "stop_semNshm", nargs);

 /*
  *Register set_req_busy function.
  */

   nargs = 1;
   args = NewArgs(nargs);
   dimsizes[0] = 1;
   SetArgTemplate(args,0,"integer",1,dimsizes)
   NclRegisterFunc(_NclIset_req_busy, args, "set_req_busy", nargs);

   nargs = 1;
   args = NewArgs(nargs);
   dimsizes[0] = 1;
   SetArgTemplate(args,0,"integer",1,dimsizes)
   NclRegisterProc(_NclIset_req_done, args, "set_req_done", nargs);

 /*
  *Register getpid function.
  */

   nargs = 0;
   args = NewArgs(0);
   NclRegisterFunc(_NclIgetpid, args, "getpid", nargs);

 /*
  *Register get_nearby_tile
  */
   nargs = 3;
   args = NewArgs(nargs);

   dimsizes[0] = 1;
   SetArgTemplate(args,0,"integer",1,dimsizes)
   dimsizes[0] = 1;
   SetArgTemplate(args,1,"integer",1,dimsizes)
   dimsizes[0] = -1;      /* -1 ===> Dimension can be any size. */
   dimsizes[1] = -1;      /* -1 ===> Dimension can be any size. */
   SetArgTemplate(args,2,"short",2,dimsizes)

   NclRegisterFunc(_NclIget_nearby_tile,args,"get_nearby_tile",nargs);

   return;
}

#ifdef __cplusplus
}
#endif


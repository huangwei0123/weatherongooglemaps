/*
 * $Id$
 */

#ifdef __cplusplus
extern "C" {
#endif

#include <unistd.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

/*
#include <sys/sem.h>
#include <sys/ipc.h>
#include <sys/types.h>
#include <sys/shm.h>

#include "ncl_shared_memory.h"
*/

int *get_nearby_tile(int cxp, int cyp, int nx, int ny, short *work)
{
   int i, j, n;
   int nb = 1;
   int *tile_idx = (int *)calloc(2, sizeof(int));

   if(0 == work[cyp*nx + cxp])
   {
      tile_idx[0] = cyp;
      tile_idx[1] = cxp;
      return tile_idx;
   }
   else
   {
      for(nb = 1; nb <= nx/2; nb++)
      {
         j = (cyp - nb + ny)%ny;
         for(n = cxp - nb; n <= cxp + nb; ++n)
         {
            i = (n + nx)%nx;
            if(0 == work[j*nx + i])
            {
               tile_idx[0] = j;
               tile_idx[1] = i;
               return tile_idx;
            }
         }

         j = (cyp + nb)%ny;
         for(n = cxp - nb; n <= cxp + nb; ++n)
         {
            i = (n + nx)%nx;
            if(0 == work[j*nx + i])
            {
               tile_idx[0] = j;
               tile_idx[1] = i;
               return tile_idx;
            }
         }

         i = (cxp - nb + nx)%nx;
         for(n = cyp - nb; n <= cyp + nb; ++n)
         {
            j = (n + ny)%ny;
            if(0 == work[j*nx + i])
            {
               tile_idx[0] = j;
               tile_idx[1] = i;
               return tile_idx;
            }
         }

         i = (cxp + nb)%nx;
         for(n = cyp - nb; n <= cyp + nb; ++n)
         {
            j = (n + ny)%ny;
            if(0 == work[j*nx + i])
            {
               tile_idx[0] = j;
               tile_idx[1] = i;
               return tile_idx;
            }
         }
      }
   }

   tile_idx[0] = -1;
   tile_idx[1] = -1;
   return tile_idx;
}

#ifdef __cplusplus
}
#endif


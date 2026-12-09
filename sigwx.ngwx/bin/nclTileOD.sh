#!/bin/bash

##########################################################################
# some settings duplicate functionality in /etc/profile.d/ncarg.*sh ...
### export PATH=/usr/local/ncarg/bin:$PATH
### export NCARG_ROOT=/usr/local/ncarg
# ...disabled for now.  Remove after successful testing.
##########################################################################
#source /opt/ngwx/bin/ngwxVars.sh
#export NGWX_HOME=/opt/ngwx
#export NGWX_CACHE=/var/cache/ngwx
export GFS_DATA=/var/cache/ngwx/gfs_data
export GFS_NCDATA=/var/cache/ngwx/gfs_nc_data
export TILE_IMAGES=/var/cache/ngwx/sliced-images/scratch_tile
soutput="/tmp/output_$$"

Product="${1}";

echo "$*" >> "$soutput" 2>&1
echo "NCARG_ROOT = $NCARG_ROOT" >> "$soutput" 2>&1
echo "NGWX_HOME = $NGWX_HOME" >> "$soutput" 2>&1
echo "NGWX_CACHE = $NGWX_CACHE" >> "$soutput" 2>&1
echo "PATH = $PATH" >> "$soutput" 2>&1
which ncl >> "$soutput" 2>&1

if [[ "$1" = "test" ]]; then
    in="inFile=\"${GFS_DATA}/gfs.0p50.test.grib2\""
    ncl "${NCL_SCRIPT}"  'minX=2' 'maxX=3' 'minY=2' 'maxY=3'  'zoomLevel=7' 'flightLevel=600'  "$in"  "outFile=\"${TILE_IMAGES}/myimg2.png\"" 
    exit 0
fi


case "$Product" in

  wind_tile) 
    ncl "${NGWX_HOME}/bin/scripts/wind_map_Zn_FHn_FLPn_CDF.ncl" ${*:2}   >>  "$soutput" 2>&1   
  ;;
 
  precip_tile)
    ncl "${NGWX_HOME}/bin/scripts/precip_map_Zn_FHn_CDF.ncl"  ${*:2}  'productName="total_precip"'  >>  "$soutput" 2>&1  
 ;;

  convec_precip_tile)
   ncl "${NGWX_HOME}/bin/scripts/precip_map_Zn_FHn_CDF.ncl"  ${*:2}  'productName="convec_precip"'  >>  "$soutput" 2>&1   
 ;; 

  surface_contours_tile)
   ncl "${NGWX_HOME}/bin/scripts/surface_contours_map_Zn_FHn_CDF.ncl"  ${*:2}   >>  "$soutput" 2>&1   
  ;;

  fog_tile)
   ncl "${NGWX_HOME}/bin/scripts/fog_map_Zn_FHn_CDF.ncl"  ${*:2}   >>  "$soutput" 2>&1   
  ;;

  icing_tile)
      ncl "${NGWX_HOME}/bin/scripts/icing_map_Zn_FHn_FLPn_CDF.ncl"  ${*:2}   >>  "$soutput" 2>&1   
  ;;

  turbulence_tile)
      ncl "${NGWX_HOME}/bin/scripts/turbulence_map_Zn_FHn_FLPn_CDF.ncl"  ${*:2}   >>  "$soutput" 2>&1   
  ;;

  *)
  echo "$0: Unrecognized product: $Product"  >>  "$soutput" 2>&1   
  ;;

esac

cat "$soutput";
exit 0;

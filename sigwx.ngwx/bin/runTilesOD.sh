#/bin/bash
export PATH="/usr/local/ncarg/bin:.:$PATH:"
export NCARG_ROOT="/usr/local/ncarg"
export NGWX_SCRIPTS="/opt/ngwx/bin/scripts"

if [[ "$1" -eq "test" ]]; then 
 touch "/opt/ngwx/published-tiles/scratch_tile/hello.png";
 exit 0;
fi 


ncl "${NGWX_SCRIPTS}/wind_map_Zn_FHn_FLn_TileXY.ncl"  $*


exit 0;





#!/bin/bash                                                                                                                                                                       
######################################################################################################                                                                            
# Author:  Henry Butowsky                                                                                                                                                         
# Date:    19-06-2105                                                                                                                                                             
# Purpose: Creates a single Netcdf file from multiple Grib Files                                                                                                                  
#                                                                                                                                                                                 
# Usage:  $0 GribFile                                                                                                                                                             
#                                                                                                                                                                                 
# examples: $0 gfs.0p50.r1434672000.f042.grib2                                                                                                                                    
#           $0 /var/cache/ngwx/gfs_data/gfs.0p50.r1434607200.f048.grib2                                                                                                           
#           $0 $(ls -t /var/cache/ngwx/gfs_data | head -1)                                                                                                                        
######################################################################################################                                                                            
source /opt/ngwx/bin/ngwxvars.sh


# format of grib file                                                                                                                                                             
# gfs.0p50.r1434672000.f042.grib2                                                                                                                                                 
latestGribFile=$( basename "$1" )

set ${latestGribFile//./ }

if [[ -z "$3" ]]; then
 echo "$0: unable to extract time stamp from ${latestGribFile}";
 exit 1;
fi

timeStamp="${3#r}"

# echo "timeStamp=$timeStamp"                                                                                                                                                     

# timeStamp=$((  (  $( date +'%s' ) -5*3600   ) / 21600 *21600  ))                                                                                                                

ncFile="${NGWX_CACHE}/gfs_nc_data/gfs.0p50.r${timeStamp}.nc"

if [[  -e "$ncFile" ]]; then
 echo "$0: netcdf file \"$ncFile\" already exists"
 exit 1
fi

$NGWX_HOME/bin/Grib2Netcdf.sh $timeStamp


if [[ "$?" -ne 0 ||   ! -e "$ncFile" ]]; then
 echo "$0: cannot create $ncFile"
 exit 1
fi

$NGWX_HOME/bin/lon360TO180.sh "$ncFile"

exit 0;

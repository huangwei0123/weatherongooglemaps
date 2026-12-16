#!/bin/bash
#########################################################################
# author: Henry Butowsky
# date:   27th May 2015
# function :  convert grib2 files to netcdf files
#########################################################################
# purpose:
# This script takes a list of timestamped grib2 files  of the form
# : gfs.0p50.r${timeStamp}.f${h}.grib2
#  converts them to netcdf files while renaming the vars to standard 
#  NOAA netcdf names, deletes excessive var attribues / adds a time 
#  dimension(UNLIMITED)- and a time var with an hourly timestamp
#  
#  These netcdf files are then concatenated together in time order
#  Finally the latitude is flipped from 90/-90 to -90/90  
#########################################################################
# Usage: $0 Timestamp e.g $0: 1432620000
# output file "gfs.0p50.r1432620000.nc"
########################################################################
# VARS
# To add new variables add the grib2_name and netcdf_name to the
# renameString
# Then add the netcdf_name to varString
# 
# Hours
# to add/delete grib-files processed modify "hourList"
########################################################################

# epoch seconds of file
timeStamp=$1

#skipConvert="True"

source "/opt/ngwx/bin/ngwxvars.sh"

sourceDir="${NGWX_CACHE}/gfs_data"
targetDir="${NGWX_CACHE}/gfs_nc_data"

renameString="-v RH_P0_L103_GLL0,rh2m -v RH_P0_L100_GLL0,rhprs -v PRMSL_P0_L101_GLL0,prmslmsl -v TMP_P0_L100_GLL0,tmpprs -v UGRD_P0_L100_GLL0,ugrdprs -v VGRD_P0_L100_GLL0,vgrdprs  -v .APCP_P8_L1_GLL0_acc,apcpsfc  -v .APCP_P8_L1_GLL0_acc6h,apcpsfc -v .ACPCP_P8_L1_GLL0_acc,acpcpsfc  -v .ACPCP_P8_L1_GLL0_acc6h,acpcpsfc   -v HGT_P0_L100_GLL0,hgtprs -v CLWMR_P0_L100_GLL0,clwmrprs"

varString="-v rh2m,rhprs,prmslmsl,tmpprs,ugrdprs,vgrdprs,apcpsfc,acpcpsfc,hgtprs,clwmrprs"

hourList="006 012 018 024 030 036 042 048 054 060 066 072"

set $hourList

hourListSize=$#



cd "$targetDir"

if [[ -n "$skipConvert" ]]; then
    hourList=""
fi


echo "/*****************************$0: start $(date) ***********************************/"

for h in $hourList;
do       
    inFile="${sourceDir}/gfs.0p50.r${timeStamp}.f${h}.grib2"
    # do the deed
    ncl_convert2nc "$inFile"  -U time -ftime "${h##0}"
    outFile=`basename "$inFile"`
    outFile=${outFile/grib2/nc}
 
    echo "$0: outFile=${outFile}"
   if [[ !  -e "$outFile" ]]; then
     echo "$0: unable to convert $inFile to a netcdf file "
     exit 1;
   fi
   # rename coordinate vars - tidy-up atts after concatenation   
   ncrename -d lat_0,lat -d lon_0,lon -d forecast_time0,time -v lat_0,lat -v lon_0,lon -v forecast_time0,time "$outFile"
   # rename the requried vars
   ncrename $renameString "$outFile" 
   # need a record dimension to concatenate along yawn-yawn 
   # select the requred vars as well 
   tmpFile=${outFile/nc/tmp.nc}
        
   ncks --mk_rec_dmn time --no_tmp_fl $varString  "$outFile" "$tmpFile" 
   
   if [[ ! -e "$tmpFile" ]]; then  
    echo "$0: unable to create record dim for \"$outFile\""
    exit 1
   else
    rm "$outFile"
    mv "$tmpFile" "$outFile"
    echo "$0: \"$outFile\" ready for concatenation"
  fi

done




nbrFiles=$( ls gfs.0p50.r${timeStamp}.f0*.nc|wc -l )

# should match the number of hours in list
if [[ $nbrFiles -ne $hourListSize ]]; then 
 echo "$0: number of netcdf files to concatenate is less than $hourListSize"
 exit 1
fi


ncrcat --no_tmp_fl -O  gfs.0p50.r${timeStamp}.f0??.nc gfs.0p50.r${timeStamp}.nc

if [[ $? -ne 0 || ! -e gfs.0p50.r${timeStamp}.nc  ]]; then
 echo "$0: ncrcat failed to concatenate"
 exit 1
fi 


attString=""
attList="initial_time statistical_process_duration type_of_statistical_processing level level_type parameter_template_discipline_category_number parameter_discipline_and_category grid_type production_status center"


# delete bloated attributes
for attName in $attList
do
    # ncatted -a "$attName",'.*',d,c,"a" "gfs.0p50.r${timeStamp}.nc"
    # create (very long) att arguments
    attString="${attString}  -a $attName,.*,d,c,\"a\" " 
done

ncatted $attString  "gfs.0p50.r${timeStamp}.nc"


# flip the latitude - grib2 NOAA files go from 90/-90 we want -90/90
ncpdq -O -a -lat gfs.0p50.r${timeStamp}.nc gfs.0p50.r${timeStamp}.tmp.nc

if [[ "$?" -ne 0 || ! -e gfs.0p50.r${timeStamp}.tmp.nc   ]]; then
 echo "$0: Cannot flip latitude in file gfs.0p50.r${timeStamp}.nc" 
 exit 1
else
 rm "gfs.0p50.r${timeStamp}.nc"
 mv "gfs.0p50.r${timeStamp}.tmp.nc" "gfs.0p50.r${timeStamp}.nc"
fi 

# delete intermediary nc files
rm gfs.0p50.r${timeStamp}.f0??.nc

echo "$0: SUCESSFULL RUN"


echo "/*****************************$0: end $(date) ***********************************/"


exit 0







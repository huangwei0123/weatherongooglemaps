#!/bin/bash
#########################################################################
# author: Henry Butowsky
# date:   6th May 2015
# usage : 
#########################################################################
# purpose:
#  convert a netcdf file with lon 0.0/355.0 to lon -180.0/179.5 ########
# The first ncks operation reorders all the variables with dim lon
# The second ncap2 operation changes lon to -180/179.5
#########################################################################
# Usage: $0 inFile

PATH=/usr/local/bin/:$PATH;

export NGWX_HOME=/opt/ngwx


inFile=$1
outTmp=${inFile/%.nc/.tmp.nc}
outFile=${inFile/%.nc/.rr.nc}

if [[ -e $outFile ]]; then 
 echo "$0: Output file $outFile1 already exists !!";
 exit 1
fi

ncks  -O --msa_usr_rdr -d lon,180.0,359.999 -d lon,0.0,180.0 $inFile $outTmp
if [[ "$?" -ne 0 || ! -e "$outTmp" ]]; then
 echo "$0: unable to reorder lon coordinate variable in $inFile "
 rm "$outTmp"
 exit 1;
fi


ncap2 -O --no_tmp_fl -S "${NGWX_HOME}/bin/scripts/N360TO180.nco" $outTmp $outFile
if [[ "$?" -ne 0 || ! -e "$outFile" ]]; then
 echo "$0: unable to hyperslab along lon dimension in $outTmp"
 rm "$outFile"
 exit 1;
fi

# if we are here then alls good 
rm "$outTmp"

exit 0


  

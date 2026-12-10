#!/bin/bash
## GRAB FILES FROM GRADS NOAA SERVER
# usage GetNetcdfData.sh $serverpath $filename $type
# $filename should not  have an extension 
# $type should be one of following {nc,info,dds,das}
#
# The general usage is to check for the presence of "das" or "dds" file before 
# attempting to get a Netcdf "nc" file.
# If file exists then ncks uses the Netcdf DAP library to retrieve file data
# NB This script is specific to the Grads NOAA server -
# When file isnt present on the server a html explanation is returned
# For "das" and "dds" files the first line of output is checked 
# Return file type for "info" is a html file
#

# location of NCO commands
PATH=/usr/local/bin/:$PATH;

Debug=0;
 





# if [[ $# -lt 5 ]]; then 
  
#  echo "This command needs 4 args-$0  gfsPath= fileName= ncType= Slab= units2="
#  exit 1;
# fi

# eval "$1";eval "$2";eval "$3";eval "$4";eval "$5";eval "$6"

# gfsPath=$1;
# fileName=$2;
# ncType=$3
# Slab=$4

ifileName=$(basename $gfsPath);




if [[ $Debug -ne 0 ]] ; then
 echo "$0: gfsPath=$gfsPath ifileName=${ifileName} fileName=$fileName ncType=$ncType Slab=${Slab} units2=${units2}";
fi




# nb last arg in command line 
case $Slab in
    # grab the timestamps 06,12,18,24,30,36,42,48,54,60,66,72
    regular) hyperSlab="-d time,2,22,2"
    ;;

    # grab the timestamps 06,12,18,24,30,36,42,48,60,72
    special) hyperSlab="-d time,2,18,2 -d time,20,24,4"
    ;;

    # grab the timestamps 0,1,2,3,4,5,6..22
    continuous) hyperSlab="-d time,0,22"
    ;;

    


    # test download (quickly)
    tst) hyperSlab="-d time,1 -d lat,30 -d lon,30"   
    ;;  
	
    # default
    *) hyperSlab="-d time,2,22,2"

esac

# add on hyperslab for lev we want 1000mb .. 100mb in steps of 50mb
hyperSlab="-d lev,100.0,1000.0,2 $hyperSlab"




# choose vars =set1/set2/all

if [[ "z$ncvars" = "z" ]];then
 ncvars="all"
fi

# nb last 2 are 4D vars
set1="acpcpsfc,apcpsfc,hgt0c,preslclt,presmclt,preshclt,prmslmsl,rhprs,tmpprs"
# nb all three are 4D vars
set2="rh2m,tmp30_0mb,ugrdprs,vgrdprs,clwmrprs";

case $ncvars in
  set1)
    gfsvars="-v $set1"  
    ;;
  
  set2)
    gfsvars="-v $set2"  
    ;;
  all)
    gfsvars="-v $set1,$set2"   
   ;;

  *)
    gfsvars="-v $set1,$set2"   
   ;;


esac

# remove fullfilename if it exists
if [[ -e "$fileName" ]]; then 
  rm "$fileName";
fi

if [[ -e "$ifileName" ]]; then 
  rm "$ifileName";
fi

# define return value
ret=0



################################ big case #######################################################################################

case $ncType in

nc) 

   echo "/********** start ncdownload $(date) *******************************/"
   ncks -4 -O $hyperSlab $gfsvars $gfsPath $fileName 

   if [[ "$?" -eq 0  && -e $fileName ]]; then
     echo "GOOD";
   else
     grep -q '^Error ' $fileName && rm $fileName;
     exit 1;
   fi  

   # add to time time@epoch - the base time in seconds since epoch
   # as download files has _FillValue and missing_value - delete the latter
   ncatted -a missing_value,,d,, -a units2,time,o,c,"$units2" $fileName;
   
 
   echo "/********** end ncdownload $(date) *******************************/"
   
   # if the downloaded file has hyperslabs -"regular" we need to get  the hyperslabs -special
   # we are doing it in two steps as getting two hyperslabs over the network(DAP) is too slow
   # if [[ $Slab = "regular" ]]; then 
   #   tfileName="${fileName}.tmp"
   #   ncks -d time,0,6 -d time,8,10,2 $fileName $tfileName 
   #   if [[ "$?" -eq 0 && -e "$tfileName" ]]; then 
   #     rm "$fileName";
   #     mv "$tfileName" "$fileName"  
   #   else
   #     rm "$tfileName"       
   #     echo "$0: Unable to re-hyperslab $tfileName" 
   #   fi  
   # fi
   exit 0;  
;;



# info file about Data
info)
   wget -nv $gfsPath
   if [[ $? -eq 0 && -e "$ifileName" ]]; then
     mv "$ifileName" "$fileName"
     echo "GOOD";
   else
     ret=1;
  fi   
;;
# Data structure
dds)
   wget -nv $gfsPath; 
   if [[ "$?" -eq 0 && -e "$ifileName" ]] &&  head -1 $ifileName | grep -iq '^Dataset' ; then
     mv "$ifileName" "$fileName"
     echo "GOOD";
   else
     ret=1;
   fi    
;;

# Data Attributes Structure
das)
   wget -nv $gfsPath;
   if [[ "$?" -eq 0 && -e "$ifileName" ]] && head -1 $ifileName | grep -iq '^Attributes' ; then
     mv "$ifileName" "$fileName"
     echo 'GOOD';
   else
     ret=1;
  fi    
;;

*)
  echo "Unrecognized file type - ncType must be one of (nc,info,das,dds)"
  exit 1;  
;;


esac

exit "$ret";



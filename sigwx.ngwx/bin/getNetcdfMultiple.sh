#!/bin/bash
## GRAB FILES FROM GRADS NOAA SERVER
# usage GetNetcdfData.sh $serverpath $filename $type

Debug=1


if [[ $Debug -gt 0 ]] ; then
 echo "gfsPath=$gfsPath ifileName=${ifileName} fileName=$fileName ncType=$ncType Slab=${Slab} units2=${units2}";
fi

# ${vars:=all}

ncFileA="${fileName/.nc/.a.nc}"
ncFileB="${fileName/.nc/.b.nc}"

gfsPath=$gfsPath ifileName=${ifileName} fileName="$ncFileA"  ncType=$ncType Slab=${Slab} units2=${units2} ncvars="set1" /opt/ngwx/bin/getNetcdfCMD.sh &
gfsPath=$gfsPath ifileName=${ifileName} fileName="$ncFileB"  ncType=$ncType Slab=${Slab} units2=${units2} ncvars="set2" /opt/ngwx/bin/getNetcdfCMD.sh &

# wait for above process to finish
wait


if [[ -e "${ncFileA}"  &&  -e "${ncFileB}" ]]; then 
     mv "$ncFileA" "$fileName"
     ncks -A "$ncFileB" "$fileName"
 
     if [[ "$?" -eq 0 ]]; then 
       rm "$ncFileB"
     else
       echo "$0: unable to merge  nc files"        
       exit 1
     fi
 
    echo "$0: have merged nc files"    
else
    echo "$0: unable to merge nc files"
    exit 1
fi

exit 0






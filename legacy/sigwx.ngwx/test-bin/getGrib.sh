
#!/bin/bash 
if [[ -z "$skipDownload" || "$skipDownload" == "false" ]]
then
    echo "`date +'%Y%m%d %H:%M:%S'`:  Downloading  ${fileName} (runDate=${runDate}; runHour=${runHour}; fcHour=${fcHour}; gribRez=${gribRez}; rTimeEpoch=${rTimeEpoch};) ..." >> /var/log/ngwx/dngwx_updater.log
    #echo "wget -v --tries=12 --waitretry=12 --timeout=42 ${remotePath}/${fileName} -O ${localPath}/${fileName}.grib2"

    wget -nv --tries=12 --waitretry=12 --timeout=42 ${remotePath}/${fileName} -O ${localPath}/${fileName}.grib2
    ln -fs ${localPath}/${fileName}.grib2 ${localPath}/gfs.${gribRez}.f${fcHour:0:3}.grib2
    ln -fs ${localPath}/${fileName}.grib2 ${localPath}/gfs.${gribRez}.r${rTimeEpoch}.f${fcHour:0:3}.grib2
    echo "`date +'%Y%m%d %H:%M:%S'`:  ...downloaded ${fileName}" >> /var/log/ngwx/dngwx_updater.log
fi

if [[ -n "$postProc" && "$postProc" != "false" ]]
then
    echo "`date +'%Y%m%d %H:%M:%S'`:  Post-processing  ${fileName} ..." >> /var/log/ngwx/dngwx_updater.log
    echo "... postProc = ${postProc}" >> /var/log/ngwx/dngwx_updater.log
    eval ${postProc} >> /var/log/ngwx/postProc.log

    #####
    # Consider moving the following and making it product-agnostic.  Also consider better ways (more timely?) for creating the key values returned by enumerate keys API ....
    /opt/ngwx/bin/updateKeys.sh
        
    echo "`date +'%Y%m%d %H:%M:%S'`:  ...processed ${fileName}" >> /var/log/ngwx/dngwx_updater.log
fi

exit


#!/bin/bash
if [[ -z "$skipDownload" || "$skipDownload" == "false" ]]
then
    if hash axel 2>/dev/null; then
        # axel isn't happy if file already exists...
        rm -f ${localPath}/${fileName}.grib2
        dlCMD="axel -q -n 6 ${remotePath}/${fileName} -o ${localPath}/${fileName}.grib2"
    else
        dlCMD="wget -nv --tries=12 --waitretry=12 --timeout=42 ${remotePath}/${fileName} -O ${localPath}/${fileName}.grib2"
    fi
#    echo "`date +'%Y%m%d %H:%M:%S'`:  Downloading  ${fileName} (runDate=${runDate}; runHour=${runHour}; fcHour=${fcHour}; gribRez=${gribRez}; rTimeEpoch=${rTimeEpoch};) ..." >> /var/log/ngwx/dngwx_updater.log
    echo "$dlCMD"
    $dlCMD
#    wget -nv --tries=12 --waitretry=12 --timeout=42 ${remotePath}/${fileName} -O ${localPath}/${fileName}.grib2
    ln -fs ${localPath}/${fileName}.grib2 ${localPath}/gfs.${gribRez}.f${fcHour:0:3}.grib2
    ln -fs ${localPath}/${fileName}.grib2 ${localPath}/gfs.${gribRez}.r${rTimeEpoch}.f${fcHour:0:3}.grib2
    echo "`date +'%Y%m%d %H:%M:%S'`:  ...downloaded ${fileName}" >> /var/log/ngwx/dngwx_updater.log
fi

###########################################################################################################
# Insert the code here for converting grib2 data to netcdf . . .
# not currently working well (7/1/2015), so reverting to using a cron job +10 minutes after downloads.
### echo "`date +'%Y%m%d %H:%M:%S'`:  Converting grib2 data to NetCDF ..." >> /var/log/ngwx/dngwx_updater.log
### /opt/ngwx/bin/runGrib2Netcdf.sh >>/var/log/ngwx/runNetcdfGFS.log 2>&1 &
### echo "`date +'%Y%m%d %H:%M:%S'`:  Grib2 to NetCDF conversion done." >> /var/log/ngwx/dngwx_updater.log


###########################################################################################################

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

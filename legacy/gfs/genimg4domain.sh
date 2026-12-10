#!/bin/bash

 set -x

 export GTG_HOME=/wxtiles/whuang/plot_gfs2

 web_dir=/wxtiles/whuang/gfs2/images
 data_dir=/wxtiles/whuang/gfs_data
 resolution=0p25

 date_str=2016071412

#debug=False
 debug=True

 if (( $# == 5 ))
 then
    productName=$1
    fcHour=$2
    flPressure=$3
    startZoomLevel=$4
    endZoomLevel=$5
 else
    productName=precip
    fcHour=6
    flPressure=850
   #startZoomLevel=5
    startZoomLevel=2
   #endZoomLevel=5
    endZoomLevel=2
 fi

#productName=precip
#productName=convec_precip
#productName=surface_contours
#productName=fog
#productName=icing
#productName=turbulence
#productName=wind
 productName=DTF
#productName=EllrodIndex
#productName=RichardsonNumber
#productName=Frontogenesis
#productName=BrownIndex
#productName=CCAT
#productName=NCSU1
#productName=Ri
 productName=UBF
#productName=EDR
#productName=SIGW
#productName=GTG

 /opt/local/ncarg/bin/ncl -Q \
     "debug=$debug" \
     "productName=\"$productName\"" \
     "fcHour=$fcHour" \
     "flPressure=\"$flPressure\"" \
     "startZoomLevel=$startZoomLevel" \
     "endZoomLevel=$endZoomLevel" \
     "resolution=\"$resolution\"" \
     "web_dir=\"$web_dir\"" \
     "data_dir=\"$data_dir\"" \
     "date_str=\"$date_str\"" \
     /wxtiles/whuang/plot_gfs2/pregen4domain.ncl

 exit 0


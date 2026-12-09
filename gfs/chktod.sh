#!/bin/bash

 set -x

 export GTG_HOME=/wxtiles/whuang/plot_gfs2

 web_dir=/wxtiles/whuang/images
 data_dir=/wxtiles/whuang/gfs_data
 resolution=0p25
 outFile=$web_dir/z_2/test_tile_x_0_y_0_z_2.png

 date_str=2016071212
 ncFilename=gfs.${date_str}.nc

#debug=False
 debug=True

 if (( $# == 7 ))
 then
    anHour=$1
    fcHour=$2
    flPressure=$3
    productName=$4
    tx=$5
    ty=$6
    zl=$7
   #echo "anHour=$anHour"
   #echo "fcHour=$fcHour"
 else
    anHour=12
    fcHour=60
    flPressure=300
    productName=EDR
    tx=32
    ty=32
    zl=6
 fi

#productName=divergence
#productName=vorticity
#productName=precip
#productName=convec_precip
#productName=surface_contours
 productName=fog
#productName=icing
#productName=turbulence
#productName=wind
#productName=test
#productName=CPI
#productName=DTF
#productName=EllrodIndex
#productName=Frontogenesis
#productName=RichardsonNumberTendency
#productName=BrownIndex
#productName=CCAT
#productName=NCSU1
#productName=Ri
#productName=UBF
#productName=Tgradient
#productName=HSF4wind
#productName=HSF4rh
#productName=VSF4wind
#productName=VSF4rh
#productName=EDR
#productName=SIGW
#productName=GTG

#/home/whuang/ngwx/src/ncl-source-code/ni/src/ncl/ncl \
 /opt/local/ncarg/bin/ncl \
     "productName=\"$productName\"" \
     "ncFilename=\"$ncFilename\"" \
     "anHour=$anHour" \
     "fcHour=$fcHour" \
     "resolution=\"$resolution\"" \
     "web_dir=\"$web_dir\"" \
     "data_dir=\"$data_dir\"" \
     "date_str=\"$date_str\"" \
     "flPressure=\"$flPressure\"" \
     "debug=$debug" \
     "tx=$tx" \
     "ty=$ty" \
     "zoomLevel=$zl" \
     "outFile=\"$outFile\"" \
     /wxtiles/whuang/plot_gfs2/tod_driver.ncl

 exit 0


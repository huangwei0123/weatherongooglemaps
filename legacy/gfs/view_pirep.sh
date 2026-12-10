#!/bin/sh

 set -x

#datestr=1463767200
 datestr=1468195200
 pirepdate=$datestr
#pirepdate=$[$datestr + 21600]

 data_dir=/wxtiles/whuang/gfs_data
 pirep_dir=/wxtiles/whuang/gfs/data

#debug=False
 debug=True

 fcHour=6
 gfsNCflnm=${data_dir}/gfs.${datestr}.nc
 pirepFile=${pirep_dir}/pirep_${pirepdate}.txt
 flPressure=250

 productName=GTG
#productName=EDR
#productName=HSF4wind
#productName=SIGW
#productName=VSF4wind
#productName=CCAT
#productName=EllrodIndex
#productName=NCSU1
#productName=UBF
#productName=DTF
#productName=Frontogenesis
#productName=BrownIndex
#productName=Ri

 time /opt/local/ncarg/bin/ncl -Q \
     "productName=\"$productName\"" \
     "fcHour=$fcHour" \
     "flPressure=\"$flPressure\"" \
     "debug=$debug" \
     "gfsNCflnm=\"$gfsNCflnm\"" \
     "pirepFile=\"$pirepFile\"" \
     /wxtiles/whuang/plot_gfs2/turb_viewer.ncl


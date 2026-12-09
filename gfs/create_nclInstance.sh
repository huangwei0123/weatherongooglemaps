#!/bin/sh

 set -x

 export GTG_HOME=/wxtiles/whuang/plot_gfs2

#command to find all the files older than 12 hours and delete them.
 cd /wxtiles/whuang/tmp
#find . -mtime +0.5 -exec rm {} \;
#find . -mtime +0.5 -print0 | xargs -0 rm -f
 find . -name -mtime +0.5 -print -delete

#debug=True
 debug=False
 web_dir=/wxtiles/whuang/images
 data_dir=/wxtiles/whuang/gfs_data

#rm -f /wxtiles/whuang/images/*.png

 logfile=/wxtiles/whuang/tmp/log.$$

 /home/whuang/ngwx/src/ncl-source-code/ni/src/ncl/ncl \
     "web_dir=\"$web_dir\"" \
     "data_dir=\"$data_dir\"" \
     "debug=$debug" \
     /wxtiles/whuang/plot_gfs2/nclInstance.ncl >& $logfile

 python /wxtiles/whuang/plot_gfs2/delete_image.py

 exit 0


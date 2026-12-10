#!/bin/bash

#debugOn=True
 zoomLevel=5

 data_dir=/Users/weihuang/gm/sigwx/data
 datestring=1440590400

#suffix=high
 suffix=low
#suffix=sf
#suffix=pw

 inFile="${data_dir}/${datestring}.${suffix}"

 for zoomLevel in {0..6}
 do
    ncl "zoomLevel=$zoomLevel" \
     "inFile=\"$inFile\"" \
     $NGWX_HOME/bin/scripts/sigwx.ncl
 done


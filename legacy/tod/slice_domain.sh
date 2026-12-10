#!/bin/sh

 imgDir=$1
 img=$2
 z=$3

 echo "Slicing domain img=$img, level=$z"

 echo "Processing $img"

 level=1
 j=0
 while [ $j -lt $z ]
 do
    ((level = level * 2))
    j=$[$j+1]
 done

 cd $imgDir/z_$z

 split_format="${level}x${level}-0-0"@
#echo "split_format: $split_format"

#echo convert $img -crop $split_format +repage +adjoin tile_%d.png
 convert $img  -crop $split_format +repage +adjoin tile_%d.png

 j=0
 while [ $j -lt $level ]
 do
    ((m = level - j - 1))
    ((ty = level * yStart + j))
    i=0
    while [ $i -lt $level ]
    do
       ((n = i + level*m))
       ((tx = level * xStart + i))
       mv tile_$n.png tile_${tx}_${ty}.png
       i=$[$i+1]
    done

    j=$[$j+1]
 done

#slice_domain.sh /Users/weihuang/gm/tod/images /Users/weihuang/gm/tod/images/z_1/z_0_512x512.png 1
#slice_domain.sh /Users/weihuang/gm/tod/images /Users/weihuang/gm/tod/images/z_2/z_0_1024x1024.png 2
#slice_domain.sh /Users/weihuang/gm/tod/images /Users/weihuang/gm/tod/images/z_3/z_0_2048x2048.png 3
#slice_domain.sh /Users/weihuang/gm/tod/images /Users/weihuang/gm/tod/images/z_4/z_0_4096x4096.png 4
#slice_domain.sh /Users/weihuang/gm/tod/images /Users/weihuang/gm/tod/images/z_5/z_0_8192x8192.png 5
#slice_domain.sh /Users/weihuang/gm/tod/images /Users/weihuang/gm/tod/images/z_6/z_0_16384x16384.png 6


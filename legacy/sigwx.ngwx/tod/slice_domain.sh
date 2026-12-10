#!/bin/sh

 imgDir=$1
 img=$2
 z=$3
 productName=$4

 echo "Slicing domain img=$img, level=$z"

 echo "Processing $img"

 level=1
 j=0
 while [ $j -lt $z ]
 do
    ((level = level * 2))
    j=$[$j+1]
 done

;cd $imgDir/z_$z
 cd $imgDir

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
       mv tile_$n.png ${productName}_x_${tx}_y_${ty}_z_${z}.png
       i=$[$i+1]
    done

    j=$[$j+1]
 done


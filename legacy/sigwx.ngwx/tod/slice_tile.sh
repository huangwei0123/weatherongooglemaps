#!/bin/sh

 imgDir=$1
 img=$2
 z=$3
 xStart=$4
 yStart=$5
 productname=$6
 pid=$7

#echo "Slicing img=$img, level=$z, xStart=$xStart, yStart=$yStart"

#echo "Processing $img"

 level=1
 j=6
 while [ $j -lt $z ]
 do
    ((level = level * 2))
    j=$[$j+1]
 done

 cd $imgDir

 split_format="${level}x${level}-0-0"@
#echo "split_format: $split_format"

#echo convert $img -crop $split_format +repage +adjoin tile_%d.png
 convert $img  -crop $split_format +repage +adjoin pid_${pid}_tile_%d.png

 j=0
 while [ $j -lt $level ]
 do
    ((m = level - j - 1))
    ((ty = level * yStart + m))
    i=0
    while [ $i -lt $level ]
    do
       ((n = i + level*j))
       ((tx = level * xStart + i))
       mv pid_${pid}_tile_$n.png ${productname}_x_${tx}_y_${ty}_z_${z}.png
       i=$[$i+1]
    done

    j=$[$j+1]
 done


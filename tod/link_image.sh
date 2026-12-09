#!/bin/sh

 imgDir=$1
 img=$2
 z=$3
 xStart=$4
 yStart=$5

#echo "link imgDir=$imgDir, img=$img, level=$z, xStart=$xStart, yStart=yStart"

 j=6
 level=1
 while [ $j -lt $z ]
 do
    ((level = level * 2))
    j=$[$j+1]
 done

 cd $imgDir/z_${z}

 j=0
 while [ $j -lt $level ]
 do
    ((ty = level * yStart + j))
    i=0
    while [ $i -lt $level ]
    do
       ((tx = level * xStart + i))
       ln -sf $img tile_${tx}_${ty}.png
       i=$[$i+1]
    done

    j=$[$j+1]
 done


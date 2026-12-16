#!/bin/sh

 for (( z=0; z<=6; z++ ))
 do
    level=1
    j=0
    while [ $j -lt $z ]
    do
       ((level = level * 2))
       j=$[$j+1]
    done

    split_format="${level}x${level}-0-0"@
    echo "split_format: $split_format"

    img=sigwx_low_z${z}.png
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
          mv tile_$n.png z_${z}/sigwx_x_${tx}_y_${ty}.png
          i=$[$i+1]
       done
   
       j=$[$j+1]
    done
 done


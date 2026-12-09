#!/bin/sh

 convert ./images/sigwx_low_level_z0.png -gravity Center \
         -crop 256x26+0+0  +repage ./images/zoom_0/tile_0_0.png

 pixel=256
 level=1
 for z in {1..6}
 do
    pixel=$((pixel*2))
    level=$((level*2))

    image="./images/sigwx_low_level_z${z}.png"
    echo "Processing $image_name"

    crop_format="${pixel}x${pixel}+0+0"
   #echo "crop_format: $crop_format"

    echo convert $image -gravity Center  -crop $crop_format +repage crop_center.png
    convert $image -gravity Center  -crop $crop_format +repage crop_center.png

    split_format="${level}x${level}-0-0"@
   #echo "split_format: $split_format"

    echo convert crop_center.png  -crop $split_format +repage +adjoin tile_%d.png
    convert crop_center.png  -crop $split_format +repage +adjoin tile_%d.png

    j=0
    while [ $j -lt $level ]
    do
       ((m = level - j - 1))
       i=0
       while [ $i -lt $level ]
       do
          ((n = i + level*m))
          mv tile_$n.png ./images/zoom_${z}/tile_${i}_${j}.png
          i=$[$i+1]
       done

       j=$[$j+1]
    done

    rm crop_center.png 
 done

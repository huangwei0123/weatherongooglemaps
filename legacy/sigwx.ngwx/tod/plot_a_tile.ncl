;----------------------------------------------------------------------------------------------
;Create an image on tile.
undef("plot_a_tile")
procedure plot_a_tile(global_var:float, res:logical, \
                      zoomLevel:integer, baseZoomLevel:integer, \
                      xStart:integer, yStart:integer, \
                      wePoint:float, nsPoint:float, outDir:string, \
                      productName:string, linePlot:logical, debug:logical)
local pixel, NSRange, EWRange, var
begin
   print("Plot a tile for zoomLevel: " + zoomLevel \
       + ", at xStart: " + xStart + ", yStart: " + yStart + ", outDir: " + outDir)

   if(zoomLevel .lt. baseZoomLevel) then
      print("This NCL script is designed to plot zoomLevel greater than " + baseZoomLevel + ".")
      print("But you have set zoomLevel: " + zoomLevel)
      print("Quit without generating any images.")
      return
   end if

   totalYtiles = toint(2^baseZoomLevel)
   yTilePos = totalYtiles - 1 - yStart

   resolution = 0.5d
   NSRange=(/nsPoint(yStart)+resolution, nsPoint(yStart+1)-resolution/)
   EWRange=(/wePoint(xStart)-resolution, wePoint(xStart+1)+resolution/)

   if(debug) then
      print("xStart: " + xStart + ", yStart: " + yStart)
      print("NSRange: " + NSRange + ", EWRange: " + EWRange)
   end if

   if(EWRange(1) .gt. 180.0) then
      EWRange(1) = 180.0
   end if

   if(EWRange(0) .lt. -180.0) then
      EWRange(0) = -180.0
   end if

   var = global_var({NSRange(0):NSRange(1)}, {EWRange(0):EWRange(1)}) 

  ;print("var&lat = " + var&lat)
  ;print("var&lon = " + var&lon)

   set_plot_region(res, wePoint, nsPoint, xStart, yStart)

   delete([/NSRange, EWRange/])

  ;global_levels = res@cnLevels
  ;global_colors = res@cnFillColors

  ;pmin = tofloat(min(var))
  ;pmax = tofloat(max(var))
  ;reset_colors_and_levels(res, pmin, pmax, global_colors, global_levels, 4)

   varmin = min(var)
   cnlmin = res@cnLevels(0)

   yTilePos = totalYtiles - 1 - yStart
   do zl = 9, baseZoomLevel, 1
      pixel = toint(256*2^(zl - baseZoomLevel))

      if(zl .eq. baseZoomLevel) then
        ;wind_tile_x_113_y_22_z_7.png
         outFile = outDir + "/" + productName + "_x_" + xStart + "_y_" + yTilePos + "_z_" + zl + ".png"
      else
         outFile = outDir + "/" + productName + "_" \
                 + xStart + "_" + yTilePos + "_" + pixel + "x" + pixel + ".png"
      end if

      if(fileexists(outFile)) then
         continue
      end if

      if(linePlot) then
         set_cn_line_res4zoom(res, zoomLevel)

         varmax = max(var)

         res@cnMinLevelValF = tofloat(toint(varmin))
         res@cnMaxLevelValF = tofloat(toint(varmax)) + 1.0
      end if

      if(debug) then
         wks = get_wks(pixel, pixel, "x11", "debug")
      else
         wks = get_wks(pixel, pixel, "png", outFile)
      end if

      if(all(var .lt. cnlmin)) then
         draw(wks)
         frame(wks)
      else
         plot = gsn_csm_contour_map(wks, var, res)
      end if

      delete(wks)

      xs = xStart
      ys = yTilePos
      pid = shmNsem::getpid()
      cmd = "$NGWX_HOME/tod/slice_tile.sh " + outDir + " " + outFile + " "
      cmd = cmd + zl + " " + xs + " " + ys + " " + productName + " " + pid + " &"
      system(cmd)
   end do

  ;delete(res@cnLevels)
  ;delete(res@cnFillColors)
  ;res@cnLevels     = global_levels
  ;res@cnFillColors = global_colors

   delete([/pixel, var/])
end


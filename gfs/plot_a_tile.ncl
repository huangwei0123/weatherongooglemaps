;----------------------------------------------------------------------------------------------
;Create an image on tile.
undef("plot_a_tile")
procedure plot_a_tile(global_var:float, zoomLevel:integer, baseZoomLevel:integer, \
                      xStart:integer, yStart:integer, \
                      wePoint:float, nsPoint:float, outDir:string, \
                      productName:string, linePlot:logical, debug:logical)
local res, pixel, NSRange, EWRange, var
begin
  ;print("Plot a tile for zoomLevel: " + zoomLevel \
  ;    + ", at xStart: " + xStart + ", yStart: " + yStart + ", outDir: " + outDir)

   res = get_base_res(debug)
   res@gsnAddCyclic = False

   set_plot_res(productName, res)

   data_degree = 0.25
  ;print("typeof(data_degree): " + typeof(data_degree))

   if(zoomLevel .lt. baseZoomLevel) then
     ;print("This NCL script is designed to plot zoomLevel greater than " + baseZoomLevel + ".")
     ;print("But you have set zoomLevel: " + zoomLevel)
     ;print("Quit without generating any images.")
     ;return

      my_nsPoint = get_nsPoint(zoomLevel)
      my_wePoint = get_wePoint(zoomLevel)

      NSRange=(/my_nsPoint(yStart)+data_degree, my_nsPoint(yStart+1)-data_degree/)
      EWRange=(/my_wePoint(xStart)-data_degree, my_wePoint(xStart+1)+data_degree/)

      pixel = 256
      set_plot_region(res, my_wePoint, my_nsPoint, xStart, yStart)
      outFile = outDir + "/" + productName + "_tile_x_" + xStart + "_y_" + yStart + "_z_" + zoomLevel + ".png"

      tx = xStart
      ty = yStart
   else
      if(zoomLevel .gt. 10) then
         print("This NCL script is designed to plot zoomLevel less than 10.")
         print("But you have set zoomLevel: " + zoomLevel)
         print("Quit without generating any images.")
         return
      end if

     ;print("typeof(xStart): " + typeof(xStart))
     ;print("typeof(yStart): " + typeof(yStart))
     ;print("typeof(data_degree): " + typeof(data_degree))
     ;print("typeof(wePoint): " + typeof(wePoint))
     ;print("typeof(nsPoint): " + typeof(nsPoint))
     ;print("wePoint: " + wePoint)
     ;print("nsPoint: " + nsPoint)

      factor = toint(2^(zoomLevel-baseZoomLevel))
      pixel = 256*factor

      tx = xStart/factor
      ty = yStart/factor

      set_plot_region(res, wePoint, nsPoint, tx, ty)
      outFile = outDir + "/" + productName + "_tile_x_" + xStart \
              + "_y_" + yStart + "_z_" + zoomLevel + ".png"

      NSRange=(/nsPoint(ty)+data_degree, nsPoint(ty+1)-data_degree/)
      EWRange=(/wePoint(tx)-data_degree, wePoint(tx+1)+data_degree/)
   end if

   if(debug) then
      print("xStart: " + xStart + ", yStart: " + yStart)
      print("NSRange: " + NSRange + ", EWRange: " + EWRange)
   end if

   if(EWRange(1) .gt. 180.0) then
     ;EWRange(1) = 180.0
      global_var = lonFlip(global_var)
   end if

   if(EWRange(0) .lt. -180.0) then
      EWRange(0) = -180.0
   end if

   var = global_var({NSRange(0):NSRange(1)}, {EWRange(0):EWRange(1)}) 

  ;printVarSummary(var)

  ;print("var&lat = " + var&lat)
  ;print("var&lon = " + var&lon)

   delete([/NSRange, EWRange/])

   print("outFile=" + outFile)

   if(fileexists(outFile)) then
      fileinfo = systemfunc("ls -l " + outFile)
      filesize = toint(str_get_field(fileinfo, 5, " "))
      if(filesize .gt. 350) then
         return
      end if
   end if

   if(linePlot) then
      minvar = min(var)
      maxvar = max(var)

      sval = tofloat(4 * (toint(minvar)/4 - 1))
      eval = tofloat(4 * (toint(maxvar)/4 + 1))

      res@cnMinLevelValF = sval
      res@cnMaxLevelValF = eval

      set_cn_line_res4zoom(res, zoomLevel, sval, eval)
   end if

  ;varmin = min(var)
  ;cnlmin = res@cnLevels(1)

  ;print("varmin= " + varmin + ", cnlmin = " + cnlmin)

  ;if(all(var .lt. cnlmin)) then
  ;   wks = get_wks(pixel, pixel, "png", outFile)
  ;   draw(wks)
  ;   frame(wks)
  ;   return
  ;end if

   if(debug) then
      wks = get_wks(pixel, pixel, "x11", "debug")
     ;wks = get_wks(pixel, pixel, "svg", outFile)
   else
     ;print(outFile) 
      if(zoomLevel .le. baseZoomLevel) then
         wks = get_wks(pixel, pixel, "png", outFile)
      else
         set_split_info(baseZoomLevel, zoomLevel, tx, ty, 1)
         wks = get_wks(pixel, pixel, "qt", outFile)
      end if
   end if

  ;res@cnConstFEnableFill   = True

   plot = gsn_csm_contour_map(wks, var, res)

   delete(wks)

   delete([/pixel, var/])
end


;-----------------------------------------------------------------------------------------------
undef("fillNmark")
procedure fillNmark(wks, xf:float, yf:float, fillColor:string, \
                    xm:float, ym:float, fontHeight:float, \
                    label:string, labelColor:string)
begin
   gs_res = True
   gs_res@gsFillColor = fillColor
   gsn_polygon_ndc(wks, xf, yf, gs_res)

   txt_res               = True
   txt_res@txFontHeightF = fontHeight
   txt_res@txFontColor   = labelColor
   gsn_text_ndc(wks, label, xm, ym, txt_res)
end 

;***********************************************************************
; convert a tilexy coord to lat/lon
; in google maps - tx is left-to -right
;                  ty is top-to-bottom
;**********************************************************************
function xyz2latlon(zoom:integer, tx:integer, ty:integer)
local pi,z2,n,lat,lon,ret
begin
   pi = 4.0d*atan(1.0d)

   z2=2.0d^zoom
   if(zoom.ge.1) then
      z1=2.0d^(zoom-1)
   else
      z1=1.0d
   end if

  ;use -180/180 range
   lon=180.0d*(tx/z1-1)

   n=pi*(1.0- 2.0*ty / z2)

   lat=180.0/pi * atan( 0.5*( exp(n)-exp(-n)))

   return (/lat,lon/)
end


undef("plot_a_test_tile")
procedure plot_a_test_tile(zoomLevel:integer, \
                           xStart:integer, yStart:integer, \
                           wePoint:float, nsPoint:float, \
                           outDir:string, debug:logical)
begin
  ;print("Plot a tile for zoomLevel: " + zoomLevel \
  ;    + ", at xStart: " + xStart + ", yStart: " + yStart + ", outDir: " + outDir)

   baseZoomLevel = 6
   if(zoomLevel .lt. baseZoomLevel) then
     ;print("This NCL script is designed to plot zoomLevel greater than " + baseZoomLevel + ".")
     ;print("But you have set zoomLevel: " + zoomLevel)
     ;print("Quit without generating any images.")
     ;return

      base_nlat = 1
      base_nlon = 1

      factor = 1
      nlat = base_nlat
      nlon = base_nlon

      base_fontsize = 0.05
      fontsize = base_fontsize

      pixel = 256
   else
      if(zoomLevel .gt. 10) then
         print("This NCL script is designed to plot zoomLevel less than 10.")
         print("But you have set zoomLevel: " + zoomLevel)
         print("Quit without generating any images.")
         return
      end if

      base_nlat = 1
      base_nlon = 1

      factor = toint(2^(zoomLevel-baseZoomLevel))
      nlat = base_nlat * factor
      nlon = base_nlon * factor

      base_fontsize = 0.05
      fontsize = base_fontsize / factor

      pixel = toint(256*2^(zoomLevel - baseZoomLevel))
   end if

  ;outFile = outDir + "/test_tile_x_" + xStart + "_y_" + yTilePos + "_z_" + zoomLevel + ".png"
   outFile = outDir + "/test_tile_x_" \
           + factor * xStart + "_y_" + factor * yStart + "_z_" + zoomLevel + ".png"

   if(fileexists(outFile)) then
      fileinfo = systemfunc("ls -l " + outFile)
      filesize = toint(str_get_field(fileinfo, 5, " "))
      if(filesize .gt. 350) then
         continue
      end if
   end if

   lat = new((/nlat+1/), float)
   lon = new((/nlon+1/), float)

   do i = 0, nlat
     ;get top left corner
      NWPoint=xyz2latlon(zoomLevel,factor*xStart,factor*yStart+i)
      lat(i) = tofloat(NWPoint(0))
   end do

   do i = 0, nlon
     ;get top left corner
      NWPoint=xyz2latlon(zoomLevel,factor*xStart+i,factor*yStart)
      lon(i) = tofloat(NWPoint(1))
   end do

   if(debug) then
      wks_type="x11"
      wks = gsn_open_wks(wks_type, outFile)
   else
      if(zoomLevel .le. baseZoomLevel) then
         wks_type="png"
      else
         set_split_info(baseZoomLevel, zoomLevel, xStart, yStart, 1)
         wks_type="qt"
      end if
      wks = get_wks(pixel, pixel, wks_type, outFile)
   end if
  ;gsn_define_colormap(wks,"gui_default")
   gsn_define_colormap(wks,"BlGrYeOrReVi200")

   res = get_base_res(debug)

   if(zoomLevel .lt. baseZoomLevel) then
      my_nsPoint = get_nsPoint(zoomLevel)
      my_wePoint = get_wePoint(zoomLevel)

      set_plot_region(res, my_wePoint, my_nsPoint, xStart, yStart)
   else
      set_plot_region(res, wePoint, nsPoint, xStart, yStart)
   end if

   res@gsnDraw  = False
   res@gsnFrame = False
   map = gsn_csm_map(wks, res)
   draw(map)

  ;Write the longitude
   dx = (res@vpWidthF - 2.0*res@vpXF)/nlon
   dy = (res@vpHeightF - 2.0*(1.0-res@vpYF))/nlat

  ;print("nlat = " + nlat + ", nlon = " + nlon)
  ;print(lat)
  ;print(lon)
  ;print("dx = " + dx + ", dy = " + dy)

   txt_res               = True
   txt_res@txFontHeightF = fontsize
   txt_res@txFontColor   = "Red"

  ;write center x, y, z
   do j = 0, nlat - 1
   do i = 0, nlon - 1
      label = sprinti("(%i,", factor*xStart+i) \
            + sprinti(" %i,", factor*yStart+j) \
            + sprinti(" %i)", zoomLevel)
      xm = res@vpXF + (i+0.5)*dx
      ym = res@vpYF - (j+0.5)*dy

     ;print("xm = " + xm + ", ym = " + ym + ", label = " + label)

      gsn_text_ndc(wks, label, xm, ym, txt_res)
   end do
   end do

   xp = new((/4/), float)
   yp = new((/4/), float)

  ;Write left:
   do j = 0, nlat - 1
   do i = 0, nlon - 1
      label = sprintf("%8.3f", lon(i))
      xp(0) = res@vpXF + i * dx
      xp(1) = xp(0) + 0.125*dx
      xp(2) = xp(1)
      xp(3) = xp(0)

      yp(0) = res@vpYF - j*dy
      yp(1) = yp(0)
      yp(2) = yp(1) - dy
      yp(3) = yp(2)

      xm = xp(1) + 0.125*dx
      ym = yp(1) - 0.4*dy

     ;print("xp = " + xp + ", yp = " + yp)
     ;print("xm = " + xm + ", ym = " + ym + ", label = " + label)

      fillNmark(wks, xp, yp, "Yellow", \
                xm, ym, fontsize, label, "Orange")
   end do
   end do

  ;Write right:
   do j = 1, nlat
   do i = 1, nlon
      label = sprintf("%8.3f", lon(i))
      xp(0) = res@vpXF + i * dx
      xp(1) = xp(0) - 0.125*dx
      xp(2) = xp(1)
      xp(3) = xp(0)

      yp(0) = res@vpYF - j*dy
      yp(1) = yp(0) 
      yp(2) = yp(1) + dy
      yp(3) = yp(2) 

      xm = xp(1) - 0.125*dx
      ym = yp(0) + 0.4*dy

     ;print("xp = " + xp + ", yp = " + yp)
     ;print("xm = " + xm + ", ym = " + ym + ", label = " + label)

      fillNmark(wks, xp, yp, "Red", \
                xm, ym, fontsize, label, "Magenta")
   end do
   end do

  ;Write Top:
   do j = 0, nlat - 1
   do i = 0, nlon - 1
      label = sprintf("%7.3f", lat(j))
      xp(0) = res@vpXF + i * dx
      xp(1) = xp(0) + 0.875*dx
      xp(2) = xp(1)
      xp(3) = xp(0)
  
      yp(0) = res@vpYF - j*dy
      yp(1) = yp(0) 
      yp(2) = yp(1) - 0.125*dy
      yp(3) = yp(2) 

      xm = xp(0) + 0.5*dx
      ym = yp(0) - 0.25*dy

     ;print("xp = " + xp + ", yp = " + yp)
     ;print("xm = " + xm + ", ym = " + ym + ", label = " + label)

      fillNmark(wks, xp, yp, "Green", \
                xm, ym, fontsize, label, "ForestGreen")
   end do
   end do

  ;Write Bottom:
   do j = 1, nlat
   do i = 1, nlon
      label = sprintf("%7.3f", lat(j))
      xp(1) = res@vpXF + i*dx
      xp(0) = xp(1) - 0.875*dx
      xp(2) = xp(1)
      xp(3) = xp(0)
  
      yp(0) = res@vpYF - j*dy
      yp(1) = yp(0)
      yp(2) = yp(1) + 0.125*dy
      yp(3) = yp(2)
    
      xm = xp(1) - 0.5*dx
      ym = yp(0) + 0.25*dy

     ;print("xp = " + xp + ", yp = " + yp)
     ;print("xm = " + xm + ", ym = " + ym + ", label = " + label)

      fillNmark(wks, xp, yp, "Blue", \
                xm, ym, fontsize, label, "NavyBlue")
   end do
   end do

   frame(wks)

   delete([/wks, map, res, xp, yp, label/])
end  


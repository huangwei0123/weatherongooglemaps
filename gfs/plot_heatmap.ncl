;------------------------------------------------------------------
;Load local scripts.
 load "/wxtiles/whuang/plot_gfs2/wxtiles_resource.ncl"
 load "/wxtiles/whuang/plot_gfs2/gen_heatmap.ncl"
;------------------------------------------------------------------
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

;--------------------------------------------------------------------
undef("plot_heatmap")
procedure plot_heatmap(flnm:string)
local procd_reqs, dmszs, numb_procd_requests, nrec, time, rec
begin
   f = addfile(flnm, "r")
   hit = f->hit
   printVarSummary(hit)
   delete(f)

   zoomLevel = 6
   fcHour    = 6

   nlon = toint(2^zoomLevel)
   nlat = nlon

   print("nlon = " + nlon + ", nlat = " + nlat)

   heatmap = new((/nlat, nlon/), integer)
 
   heatmap = 0

   hitdims = dimsizes(hit)

   nhits = hitdims(0)
   nrecs = hitdims(1)

   print("nhits = " + nhits + ", nrecs = " + nrecs)

  ;print(ismissing(hit))

   do n = 0, nhits - 1
      if((.not. ismissing(hit(n,2))) .and. (hit(n, 2) .eq. zoomLevel) \
          .and. (hit(n, 4) .eq. fcHour)) then
         nx = hit(n, 0)
         ny = hit(n, 1)
         heatmap(ny, nx) = heatmap(ny, nx) + 1

        ;print("zoomLevel: " + zoomLevel + ", heatmap(" + ny + ", " + nx + ")=" + heatmap(ny, nx))
      end if
   end do

  ;print("heatmap: " + heatmap(::10, ::10))

  ;return

   debug = True
   pixel = 1024
   outFile = "test"

   res = get_base_res(debug)

   if(debug) then
      wks = get_wks(pixel, pixel, "x11", "debug")
     ;wks = get_wks(pixel, pixel, "svg", outFile)
   else
      wks = get_wks(pixel, pixel, "png", outFile)
   end if

   lat = new((/nlat+1/), float)
   lon = new((/nlon+1/), float)

   do i = 0, nlat
     ;get top left corner
      NWPoint=xyz2latlon(zoomLevel,0,i)
      lat(i) = tofloat(NWPoint(0))
   end do

   do i = 0, nlon
     ;get top left corner
      NWPoint=xyz2latlon(zoomLevel,i,0)
      lon(i) = tofloat(NWPoint(1))
   end do

  ;print("lon = " + lon + ", lat = " + lat)

   res@mpMinLatF = lat(nlat)
   res@mpMaxLatF = lat(0)
   res@mpMinLonF = lon(0)
   res@mpMaxLonF = lon(nlon)

   res@mpFillDrawOrder        = "PreDraw"

   res@mpOutlineBoundarySets  = "National"
   res@mpNationalLineColor    = "Black"
   res@mpOutlineOn            = True
   res@mpGridAndLimbOn        = True

   res@mpLandFillColor        = "Tan"
   res@mpOceanFillColor       = "RoyalBlue1"
   res@mpInlandWaterFillColor = "PaleTurquoise3"

   res@mpFillOn               = True

   res@gsnDraw  = False
   res@gsnFrame = False

   map = 0
  ;map := gsn_csm_map(wks, res)
  ;draw(map)

   dx = (res@vpWidthF - 2.0*res@vpXF)/nlon
   dy = (res@vpHeightF - 2.0*(1.0-res@vpYF))/nlat

   xp = new((/4/), float)
   yp = new((/4/), float)

  ;print("nlat = " + nlat + ", nlon = " + nlon)
  ;print(lat)
  ;print(lon)
  ;print("dx = " + dx + ", dy = " + dy)

   fact = 2.0^(zoomLevel-6)
   base_fontsize = 0.005
   fontsize = base_fontsize / fact

   heatcolors = (/"white", "cyan", "green", "darkgreen", "yellow", "orange", "red", "magenta", "pink"/)
   ncolors = dimsizes(heatcolors)

   xp(0) = res@vpXF
   xp(1) = xp(0) + res@vpWidthF
   xp(2) = xp(1)
   xp(3) = xp(0)

   yp(0) = res@vpYF - res@vpHeightF
   yp(1) = yp(0)
   yp(2) = res@vpYF
   yp(3) = yp(2)

   gs_res = True
   gs_res@gsFillColor = "white"
   gsn_polygon_ndc(wks, xp, yp, gs_res)

  ;write center x, y, z
   do j = 0, nlat - 1
   do i = 0, nlon - 1
      idx = heatmap(j,i)

      if(idx .le. 0) then
         continue
      end if

      label = sprinti("%i", idx)
      xm = res@vpXF + (i+0.5)*dx
      ym = res@vpYF - (j+0.5)*dy

     ;print("xm = " + xm + ", ym = " + ym + ", label = " + label)

      xp(0) = res@vpXF + i*dx
      xp(1) = xp(0) + dx
      xp(2) = xp(1)
      xp(3) = xp(0)

      yp(0) = res@vpYF - j*dy
      yp(1) = yp(0)
      yp(2) = yp(1) - dy
      yp(3) = yp(2)

      if(idx .lt. ncolors) then
         fillcolor = heatcolors(idx)
      else
         if(idx .lt. 100) then
            fillcolor = "gray" + idx
         else
            fillcolor = "black"
         end if
      end if

      fillNmark(wks, xp, yp, fillcolor, xm, ym, fontsize, label, "red")
   end do
   end do

   frame(wks)

   delete([/wks, map, res, xp, yp, label/])
end

 plot_heatmap("heat_map.nc")


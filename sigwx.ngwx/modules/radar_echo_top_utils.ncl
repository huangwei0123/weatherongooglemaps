undef("get_mercator_region")
function get_mercator_region()
begin
   mercator = True
   mercator@minLat =  -85.0
   mercator@maxLat =   85.0
   mercator@minLon = -180.0
   mercator@maxLon =  180.0

   return mercator
end

undef("gen_blank_mercator_map")
function gen_blank_mercator_map(wks, mercator)
local mpres
begin
   mpres                   = True
   mpres@gsnMaximize       = True
   mpres@gsnDraw           = False
   mpres@gsnFrame          = False

   mpres@mpProjection      = "Mercator"
   mpres@mpGridAndLimbOn   = False
   mpres@mpPerimOn         = False
   mpres@mpFillOn          = False
   mpres@mpOutlineOn       = False

  ;mpres@mpGreatCircleLinesOn        = True
  ;mpres@mpGridAndLimbOn             = True
  ;mpres@mpLabelsOn                  = True
  ;mpres@mpUSStateLineThicknessF     = 2.0
  ;mpres@mpOutlineOn                 = True
  ;mpres@mpOutlineBoundarySets       = "AllBoundaries"
  ;mpres@mpGeophysicalLineThicknessF = 4.0
  ;mpres@mpGeophysicalLineColor      = "green"
  ;mpres@mpNationalLineThicknessF    = 1.0
  ;mpres@mpNationalLineColor         = "Red"
  ;mpres@mpUSStateLineThicknessF     = 1.0
  ;mpres@mpUSStateLineColor          = "Blue"

   mpres@mpLimitMode  = "LatLon"
   mpres@mpMinLatF    = mercator@minLat
   mpres@mpMaxLatF    = mercator@maxLat
   mpres@mpMinLonF    = mercator@minLon
   mpres@mpMaxLonF    = mercator@maxLon

   mercator_map = gsn_csm_map(wks,mpres)
  
   return mercator_map
end

undef("draw_barbs")
procedure draw_barbs(lon, lat, spd, dir, wks, barb_size, barb_width, bci)
local rad, wbcrit, u, v, npts, factor
begin
   wbcrit = 97.            ; minimum distance in meters between wind barbs 
   rad = 4.0*atan(1.0)/180.

   npts = dimsizes(lon)
        
   wmsetp("wdf", 1)                 ; meteorological dir

  ;wmsetp("col", 60)
  ;wmsetp("col", 77)
   wmsetp("col", bci)

   wmsetp("wbs", barb_size)
   wmsetp("blw", barb_width)

  ;1 knots is 0.514444 meters persecond.
  ;factor = -0.514444
   factor = -1.0

   do n = 0, npts - 1
      if(spd(n) .lt. 1.0) then
         continue
      end if

      u = factor * spd(n) * sin(rad * dir(n))
      v = factor * spd(n) * cos(rad * dir(n))

     ;print("draw_barbs lon = " + lon(n) + ", lat = " + lat(n) \
     ;    + ", spd = " + spd + ", dir = " + dir \
     ;    + ", u = " + u + ", v = " + v)

      wmbarbmap(wks, lat(n), lon(n),  u, v)  ; Plot barbs.
   end do
end

undef("polymarks")
procedure polymarks(wks, plot, lat, lon, mark_size)
local gsres
begin
   gsres                    = True
   gsres@gsMarkerIndex      = 5
  ;gsres@gsMarkerIndex      = 16     ; Use filled dots for markers.

   gsres@gsMarkerSizeF      = mark_size
   gsres@gsMarkerThicknessF = 2.0
   gsres@gsMarkerColor      = "yellow"

   gsn_polymarker(wks,plot,lon,lat,gsres)
end

undef("poly_text")
procedure poly_text(wks, plot, x, y, lbl, font_size, yoffset)
local txres
begin
   txres               = True
  ;txres@gsnDraw       = False
  ;txres@gsnFrame      = False
   txres@txFontHeightF = font_size
   txres@txFontColor   = 180

   do i = 0, dimsizes(x)-1
      gsn_text(wks,plot,lbl(i),x(i),y(i)-yoffset,txres)
   end do
end

undef("select_mark_points")
function select_mark_points(lat, lon, topidx, distance)
local npts, selected_list, selected_lat, selected_lon, \
      selected_pnts, distance, display_this
begin
   npts = dimsizes(lat)

   selected_list = new((/npts/), integer)
   selected_lat = lat
   selected_lon = lon

   selected_pnts = 1
   if(topidx .ge. 0) then
      selected_lat(0) = lat(topidx)
      selected_lon(0) = lon(topidx)
      selected_list(0) = topidx
   else
      selected_lat(0) = lat(0)
      selected_lon(0) = lon(0)
      selected_list(0) = 0
   end if

   do n = 0, npts - 1
      display_this = True
      do i = 0, selected_pnts - 1
         if(abs(selected_lat(i) - lat(n)) .lt. distance) then
            display_this = False
         end if
         if(abs(selected_lon(i) - lon(n)) .lt. distance) then
            display_this = False
         end if
      end do

      if(display_this) then
         selected_lat(selected_pnts) = lat(n)
         selected_lon(selected_pnts) = lon(n)
         selected_list(selected_pnts) = n
         selected_pnts = selected_pnts + 1
      end if
   end do

   ret_list = [/selected_pnts, selected_lat, selected_lon, selected_list/]
   return ret_list
end

undef("select_global_points")
function select_global_points(lat, lon, topidx, distance, glat, glon, bgn_pnts)
local npts, selected_list, selected_x, selected_y, \
      selected_pnts, distance, display_this
begin
   npts = dimsizes(lat)

   end_pnts = bgn_pnts

   if(topidx .ge. 0) then
      glon(end_pnts) = lon(topidx)
      glat(end_pnts) = lat(topidx)
   else
      glon(end_pnts) = lon(0)
      glat(end_pnts) = lat(0)
   end if

   if(0 .eq. bgn_pnts) then
      end_pnts = end_pnts + 1
   else
      display_this = True
      do n = 0, end_pnts - 1
         if(abs(glon(n) - glon(end_pnts)) .lt. distance) then
            display_this = False
            break
         end if
         if(abs(glat(n) - glat(end_pnts)) .lt. distance) then
            display_this = False
            break
         end if
      end do

      if(display_this) then
         end_pnts = end_pnts + 1
      end if
   end if

   return end_pnts
end


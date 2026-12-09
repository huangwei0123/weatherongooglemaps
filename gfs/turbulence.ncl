load "$NGWX_HOME/modules/utils.ncl"

;--------------------------------------------------------------
;function to get Turbulence options for each zoom level

undef("turbulence_options")
function turbulence_options(zoom_level:integer)
begin
   opt = True

   set_gsLine_opt(opt, zoom_level)
   set_txFont_opt(opt, zoom_level)

   opt@gsLineColor = "Yellow"    ; color of lines

  ;opt@txFontColor = 6           ; font color (yellow here).
   opt@txFontColor = "Yellow"    ; font color (yellow here).

   gsLineThicknessF = 6.0
   factor = 0.65^zoom_level
  ;opt@gsLineThicknessF = factor * gsLineThicknessF
   opt@gsLineThicknessF = gsLineThicknessF

   turb_sym_width = 0.03
   turb_sym_height = 0.03

   opt@turb_sym_width  = factor * turb_sym_width
   opt@turb_sym_height = factor * turb_sym_height

   return opt
end

;--------------------------------------------------------------
undef("plot_moderate_turbulence_symbol")
procedure plot_moderate_turbulence_symbol(wks, x0:float, y0:float, width:float, height:float, p_res)
begin
   fx = (/0.0, 0.3, 0.5, 0.7, 1.0/)
   fy = (/0.2, 0.2, 0.6, 0.2, 0.2/)

   fx = width * (fx - 0.5) + x0
   fy = height * (fy - 0.5) + y0

   gsn_polyline_ndc(wks, fx, fy, p_res)
end

;--------------------------------------------------------------
undef("plot_extreme_turbulence_symbol")
procedure plot_extreme_turbulence_symbol(wks, x0:float, y0:float, width:float, height:float, p_res)
begin
   plot_moderate_turbulence_symbol(wks, x0, y0, width, height, p_res)

   gx = (/0.3, 0.5, 0.7/)
   gy = (/0.4, 0.8, 0.4/)

   gx = width * (gx - 0.5) + x0
   gy = height * (gy - 0.5) + y0

   gsn_polyline_ndc(wks, gx, gy, p_res)
end

;--------------------------------------------------------------
;Precedure to draw a closed turbulence area

undef("draw_a_closed_turbulence_area")
procedure draw_a_closed_turbulence_area(lon, lat, wks, plot, p_res)
local npts, mpts, u, x, y, ax, ay, fx, fy
begin
   npts = dimsizes(lon)
   if(npts .lt. 3) then
       return
   end if

   x = new(npts, float)
   y = new(npts, float)
   datatondc(plot, lon, lat, x, y)

   ax = new((/npts + 1/), float)
   ay = new((/npts + 1/), float)

   ax(0:npts-1) = x
   ay(0:npts-1) = y

   ax(npts) = x(0)
   ay(npts) = y(0)

   mpts = 10 * (npts-1) + 1
   u = fspan(0., 1., mpts)

   fx = new((/mpts/), float)
   fy = new((/mpts/), float)

   ftkurv(ax, ay, u, fx, fy)

   gsn_polyline_ndc(wks, fx, fy, p_res)

   delete([/npts, mpts, u, x, y, ax, ay, fx, fy/])
end

;--------------------------------------------------------------
;Precedure to draw an open turbulence line

undef("draw_an_open_turbulence_line")
procedure draw_an_open_turbulence_line(lon, lat, wks, plot, p_res)
local npts, mpts, u, x, y, fx, fy
begin
   npts = dimsizes(lon)
   if(npts .lt. 2) then
       return
   end if

   x = new(npts, float)
   y = new(npts, float)
   datatondc(plot, lon, lat, x, y)

   mpts = 10 * (npts - 1) + 1
   u = fspan(0., 1., mpts)

   fx = new((/mpts/), float)
   fy = new((/mpts/), float)

   ftkurv(x, y, u, fx, fy)

   gsn_polyline_ndc(wks, fx, fy, p_res)

   delete([/npts, mpts, u, x, y, fx, fy/])
end

;--------------------------------------------------------------
;Precedure to draw turbulence area

undef("draw_turbulence_area")
procedure draw_turbulence_area(lon, lat, wks, plot, p_res)
local npts, mpts, u, x, y, ax, ay, fx, fy
begin
   npts = dimsizes(lon)
   if(npts .lt. 3) then
       return
   end if

   if(all(lon .gt. 180.0)) then
      lon = lon - 360.0
   end if

   if(all(lon .lt. -180.0)) then
      lon = lon + 360.0
   end if

   if(True) then
      if(any(lon .gt. 180.0)) then
         latlon_list = split_east_circle(lat, lon)

         wlat = latlon_list[0]
         wlon = latlon_list[1]
        ;print("wlat = " + wlat + ", wlon = " + wlon)
         draw_turbulence_area(wlon, wlat, wks, plot, p_res)

         elat = latlon_list[2]
         elon = latlon_list[3]
        ;print("elat = " + elat + ", elon = " + elon)
         draw_turbulence_area(elon, elat, wks, plot, p_res)

         delete(latlon_list)

         return
      end if

      if(any(lon .lt. -180.0)) then
         latlon_list = split_west_circle(lat, lon)

         wlat = latlon_list[0]
         wlon = latlon_list[1]
        ;print("wlat = " + wlat + ", wlon = " + wlon)
         draw_turbulence_area(wlon, wlat, wks, plot, p_res)

         elat = latlon_list[2]
         elon = latlon_list[3]
        ;print("elat = " + elat + ", elon = " + elon)
         draw_turbulence_area(elon, elat, wks, plot, p_res)

         delete(latlon_list)

         return
      end if

      draw_a_closed_turbulence_area(lon, lat, wks, plot, p_res)
   else
   if(any(lon .gt. 180.0)) then
      nbgn = 0
      nend = 0
      left_lat = lat
      left_lon = lon
      rite_lat = lat
      rite_lon = lon

      do n = 0, npts - 2
         if((lon(n) .lt. 180.0) .and. (lon(n+1) .ge. 180.0)) then
            nbgn = n + 1
            break
         end if

         if((lon(n) .ge. 180.0) .and. (lon(n+1) .lt. 180.0)) then
            nbgn = n + 1
            break
         end if
      end do

      do n = nbgn, npts - 2
         if((lon(n) .lt. 180.0) .and. (lon(n+1) .ge. 180.0)) then
            nend = n
            break
         end if

         if((lon(n) .ge. 180.0) .and. (lon(n+1) .lt. 180.0)) then
            nend = n
            break
         end if
      end do

      nrite = nend - nbgn + 1
      rite_lat(1:nrite) = lat(nbgn:nend)
      rite_lon(1:nrite) = lon(nbgn:nend)

      il = mod(npts + nbgn - 1, npts)
      ir = mod(nend +1, npts)
      rite_lat(0) = 0.5*(lat(il) + lat(nbgn))
      rite_lat(nrite+1) = 0.5*(lat(nend) + lat(ir))
      if(rite_lon(1) .lt. 180.0) then
         rite_lon(0) = 179.999
         rite_lon(nrite+1) = 179.999
      else
         rite_lon(0) = 180.001
         rite_lon(nrite+1) = 180.001
      end if

      nleft = npts - nrite
      do n = 1, nleft
         m = mod(nend+n, npts)
         left_lat(n) = lat(m)
         left_lon(n) = lon(m)
      end do

      left_lat(nleft+1) = 0.5*(lat(il) + lat(nbgn))
      left_lat(0) = 0.5*(lat(nend) + lat(ir))
      if(left_lon(1) .lt. 180.0) then
         left_lon(0) = 179.999
         left_lon(nleft+1) = 179.999
      else
         left_lon(0) = 180.001
         left_lon(nleft+1) = 180.001
      end if

     ;print("left_lon = " + left_lon(0:nleft+1) + ", left_lat = " + left_lat(0:nleft+1))
     ;print("rite_lon = " + rite_lon(0:nleft+1) + ", rite_lat = " + rite_lat(0:nleft+1))

      draw_an_open_turbulence_line(left_lon(0:nleft+1), left_lat(0:nleft+1), wks, plot, p_res)
      draw_an_open_turbulence_line(rite_lon(0:nrite+1), rite_lat(0:nrite+1), wks, plot, p_res)
   else
      nbgn = 0
      nend = 0
      left_lat = lat
      left_lon = lon
      rite_lat = lat
      rite_lon = lon
      if(any(lon .lt. -180.0)) then
         do n = 0, npts - 2
            if((lon(n) .lt. -180.0) .and. (lon(n+1) .ge. -180.0)) then
               nbgn = n + 1
               break
            end if

            if((lon(n) .ge. -180.0) .and. (lon(n+1) .lt. -180.0)) then
               nbgn = n + 1
               break
            end if
         end do

         do n = nbgn, npts - 2
            if((lon(n) .lt. -180.0) .and. (lon(n+1) .ge. -180.0)) then
               nend = n
               break
            end if

            if((lon(n) .ge. -180.0) .and. (lon(n+1) .lt. -180.0)) then
               nend = n
               break
            end if
         end do

         nrite = nend - nbgn + 1
         rite_lat(1:nrite) = lat(nbgn:nend)
         rite_lon(1:nrite) = lon(nbgn:nend)

         il = mod(npts + nbgn - 1, npts)
         ir = mod(nend +1, npts)
         rite_lat(0) = 0.5*(lat(il) + lat(nbgn))
         rite_lat(nrite+1) = 0.5*(lat(nend) + lat(ir))
         if(rite_lon(1) .ge. -180.0) then
            rite_lon(0) = -179.999
            rite_lon(nrite+1) = -179.999
         else
            rite_lon(0) = -180.001
            rite_lon(nrite+1) = -180.001
         end if

         nleft = npts - nrite
         do n = 1, nleft
            m = mod(nend+n, npts)
            left_lat(n) = lat(m)
            left_lon(n) = lon(m)
         end do

         left_lat(nleft+1) = 0.5*(lat(il) + lat(nbgn))
         left_lat(0) = 0.5*(lat(nend) + lat(ir))
         if(left_lon(1) .ge. -180.0) then
            left_lon(0) = -179.999
            left_lon(nleft+1) = -179.999
         else
            left_lon(0) = -180.001
            left_lon(nleft+1) = -180.001
         end if

        ;print("left_lon = " + left_lon(0:nleft+1) + ", left_lat = " + left_lat(0:nleft+1))
        ;print("rite_lon = " + rite_lon(0:nleft+1) + ", rite_lat = " + rite_lat(0:nleft+1))

         draw_an_open_turbulence_line(left_lon(0:nleft+1), left_lat(0:nleft+1), wks, plot, p_res)
         draw_an_open_turbulence_line(rite_lon(0:nrite+1), rite_lat(0:nrite+1), wks, plot, p_res)
      else
         draw_a_closed_turbulence_area(lon, lat, wks, plot, p_res)
      end if
   end if
   end if

   delete(npts)
end

;--------------------------------------------------------------
;Precedure to plot turbulence

undef("plot_turbulences")
procedure plot_turbulences(num_turbulences, turbulence_strs, wks, plot, opt)
local begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
      alon, alat, range_str, top, bot
begin
   begTime = get_cpu_time()

   if(num_turbulences .le. 0) then
      return
   end if

   print("num_turbulences = " + num_turbulences)

   p_res                  = True
   p_res@gsLineColor      = opt@gsLineColor
   p_res@gsLineThicknessF = opt@gsLineThicknessF
   p_res@gsLineDashPattern= opt@gsLineDashPattern 
   p_res@turb_sym_width   = opt@turb_sym_width
   p_res@turb_sym_height  = opt@turb_sym_height

   txres                  = True
   txres@txFont           = opt@txFont
   txres@txFontColor      = opt@txFontColor
  ;txres@txFontHeightF    = opt@txFontHeightF
   txres@txFontHeightF    = 1.50 * opt@txFontHeightF
   txres@txFontThicknessF = opt@txFontThicknessF
   delt                   = 0.95 * opt@y_offset

   do n = 0, num_turbulences - 1
     ;print("turbulence_strs " + n + ": <" + turbulence_strs(n) + ">")

      info := str_split(turbulence_strs(n), "{")
     ;print("info = <" + info + ">")

      tc_str := str_split(info(0), " ")
      time = tolong(tc_str(1))
      cata = tc_str(2)

      data_str := str_split(info(1), "}")
     ;print("data_str = " + data_str)

      range_str := str_split(data_str(0), " ")
      top = range_str(0)
      bot = range_str(1)

     ;print("top = " + top + ", bot=" + bot)

      data_str := str_split(info(2), "}")
     ;print("data_str = " + data_str)

      latlon_str := str_split(data_str(0), " ")
      lon := tofloat(latlon_str(0::2))
      lat := tofloat(latlon_str(1::2))

     ;print(" lon = " + lon + ", lat = " + lat)

     ;draw the 2 polylines to circle the turbulence area
      draw_turbulence_area(lon, lat, wks, plot, p_res)

      alon = dim_avg(lon)
      alat = dim_avg(lat)

      ax = 0.0
      ay = 0.0
      datatondc(plot, alon, alat, ax, ay)

     ;Add the turbulence info
      txres@txFont           = opt@txFont
     ;txres@txFontHeightF    = 0.50 * opt@txFontHeightF
      txres@txFontHeightF    = 0.75 * opt@txFontHeightF
      txres@txFontThicknessF = opt@txFontThicknessF
      gsn_text_ndc(wks, top, ax, ay+delt, txres)
      gsn_text_ndc(wks, bot, ax, ay-delt, txres)

     ;Add the turbulence symbol
      if("MOD" .eq. cata) then
         plot_moderate_turbulence_symbol(wks, ax, ay, p_res@turb_sym_width, \
                                         p_res@turb_sym_height, p_res)
      else
         plot_extreme_turbulence_symbol(wks, ax, ay, p_res@turb_sym_width, \
                                        p_res@turb_sym_height, p_res)
      end if
   end do

   endTime = get_cpu_time()
   print("Time used for turbulences: " + (endTime - begTime))

   delete([/begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
            alon, alat, ax, ay, range_str, top, bot/])
end


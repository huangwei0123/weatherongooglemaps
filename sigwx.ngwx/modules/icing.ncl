load "$NGWX_HOME/modules/utils.ncl"

;--------------------------------------------------------------
;function to get plot options for each zoom level

undef("icing_options")
function icing_options(zoom_level:integer)
begin
   opt = True

   set_gsLine_opt(opt, zoom_level)
   set_txFont_opt(opt, zoom_level)

   opt@txFontColor  = "Cyan"
   opt@gsLineColor  = "Cyan"
  ;opt@txPerimOn    = True
  ;opt@txPerimColor = "Black"

   ice_sym_width   = 0.03
   ice_sym_height  = 0.03
   y_offset        = 0.025
  ;PerimThicknessF = 3.0

   factor = 0.65^zoom_level

   opt@ice_sym_width   = factor * ice_sym_width
   opt@ice_sym_height  = factor * ice_sym_height
  ;opt@PerimThicknessF = factor * PerimThicknessF
   opt@y_offset        = factor * y_offset

   return opt
end

;--------------------------------------------------------------
undef("plot_ice_symbol")
procedure plot_ice_symbol(wks, x0:float, y0:float, width:float, height:float, p_res)
begin
   d2r = 3.141592635/180.0
   ang = fspan(180.0, 360.0, 21)
   fx = 0.4 * width * cos(ang * d2r) + x0
   fy = 0.4 * height * sin(ang * d2r) + y0

   gsn_polyline_ndc(wks, fx, fy, p_res)

   gx = (/0.3, 0.3/)
   gy = (/0.0, 0.3/)
   gx = width * (gx - 0.5) + x0
   gy = height * (gy - 0.5) + y0

   gsn_polyline_ndc(wks, gx, gy, p_res)

   gx = (/0.7, 0.7/)
   gy = (/0.0, 0.3/)
   gx = width * (gx - 0.5) + x0
   gy = height * (gy - 0.5) + y0

   gsn_polyline_ndc(wks, gx, gy, p_res)
end

;--------------------------------------------------------------
undef("plot_heavy_ice_symbol")
procedure plot_heavy_ice_symbol(wks, x0:float, y0:float, width:float, height:float, p_res)
begin
   plot_ice_symbol(wks, x0, y0, width, height, p_res)

   gx = (/0.5, 0.5/)
   gy = (/0.0, 0.3/)
   gx = width * (gx - 0.5) + x0
   gy = height * (gy - 0.5) + y0

   gsn_polyline_ndc(wks, gx, gy, p_res)
end

;--------------------------------------------------------------
;Precedure to draw icing line

undef("draw_icing_circle")
procedure draw_icing_circle(lon, lat, wks, plot, p_res)
begin
   if(all(lon .gt. 180.0)) then
      lon = lon - 360.0
   end if

   if(all(lon .lt. -180.0)) then
      lon = lon + 360.0
   end if

   if(any(lon .gt. 180.0)) then
      latlon_list = split_east_circle(lat, lon)

      wlat = latlon_list[0]
      wlon = latlon_list[1]
     ;print("wlat = " + wlat + ", wlon = " + wlon)
      draw_icing_circle(wlon, wlat, wks, plot, p_res)

      elat = latlon_list[2]
      elon = latlon_list[3]
     ;print("elat = " + elat + ", elon = " + elon)
      draw_icing_circle(elon, elat, wks, plot, p_res)

      delete(latlon_list)

      return
   end if

   if(any(lon .lt. -180.0)) then
      latlon_list = split_west_circle(lat, lon)

      wlat = latlon_list[0]
      wlon = latlon_list[1]
     ;print("wlat = " + wlat + ", wlon = " + wlon)
      draw_icing_circle(wlon, wlat, wks, plot, p_res)

      elat = latlon_list[2]
      elon = latlon_list[3]
     ;print("elat = " + elat + ", elon = " + elon)
      draw_icing_circle(elon, elat, wks, plot, p_res)

      delete(latlon_list)

      return
   end if

   npts = dimsizes(lon)
   if(npts .lt. 2) then
       return
   end if

   x = new(npts, float)
   y = new(npts, float)
   datatondc(plot, lon, lat, x, y)

   gsn_polyline_ndc(wks, x, y, p_res)

   delete([/npts, x, y/])
end

;--------------------------------------------------------------
;Precedure to plot icing

undef("plot_icings")
procedure plot_icings(num_icings, icing_strs, wks, plot, opt)
local begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
      alon, alat, range_str, top, bot
begin
   begTime = get_cpu_time()

   if(num_icings .le. 0) then
      return
   end if

   print("num_icings = " + num_icings)

   p_res                  = True
   p_res@gsLineColor      = opt@gsLineColor
   p_res@gsLineThicknessF = opt@gsLineThicknessF
  ;p_res@gsLineDashPattern= opt@gsLineDashPattern 
   p_res@ice_sym_width   = opt@ice_sym_width
   p_res@ice_sym_height  = opt@ice_sym_height

   b_res                  = True
   b_res@gsLineColor      = "Black"
   b_res@gsLineThicknessF = 4.0 * opt@gsLineThicknessF
  ;b_res@gsLineDashPattern= opt@gsLineDashPattern
   b_res@ice_sym_width   = opt@ice_sym_width
   b_res@ice_sym_height  = opt@ice_sym_height

   txres                  = True
   txres@txFont           = opt@txFont
   txres@txFontColor      = opt@txFontColor
   txres@txFontHeightF    = 0.5 * opt@txFontHeightF
   txres@txFontThicknessF = 0.5 * opt@txFontThicknessF

   bxres                  = True
   bxres@txFont           = opt@txFont
   bxres@txFontColor      = "Black"
   bxres@txFontHeightF    = 0.5 * opt@txFontHeightF
   bxres@txFontThicknessF = 0.5 * opt@txFontThicknessF

   amp                    = opt@wave_amplitude
   length                 = opt@wave_length
   delt                   = opt@y_offset
   sdst                   = 0.025 * opt@y_offset

   do n = 0, num_icings - 1
     ;print("icing_strs " + n + ": <" + icing_strs(n) + ">")

      info := str_split(icing_strs(n), "{")
     ;print("info = <" + info + ">")

      tc_str := str_split(info(0), " ")
      time = tolong(tc_str(1))
      cata = tc_str(2)

     ;print("time = " + time + ", cata = " + cata)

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

      nptns = dimsizes(lon)
      newlon = new((/nptns + 1/), typeof(lon))
      newlat = new((/nptns + 1/), typeof(lat))

      newlon(:nptns-1) = lon(:nptns-1)
      newlat(:nptns-1) = lat(:nptns-1)

      newlon(nptns) = lon(0)
      newlat(nptns) = lat(0)

     ;print(" lon = " + lon + ", lat = " + lat)

      newlatlon = get_wavy_array(newlon, newlat, amp, length)
      delete([/newlon, newlat/])

      newlon = newlatlon[0]
      newlat = newlatlon[1]

      draw_icing_circle(newlon, newlat, wks, plot, p_res)

      delete([/newlon, newlat, newlatlon/])

      alon = dim_avg(lon)
      alat = dim_avg(lat)

      ax = 0.0
      ay = 0.0
      datatondc(plot, alon, alat, ax, ay)

      if("MOD" .eq. cata) then
         plot_ice_symbol(wks, ax, ay, p_res@ice_sym_width, \
                                      p_res@ice_sym_height, b_res)
         p_res@gsLineThicknessF = 2.0 * opt@gsLineThicknessF
         plot_ice_symbol(wks, ax, ay, p_res@ice_sym_width, \
                                      p_res@ice_sym_height, p_res)
         p_res@gsLineThicknessF = opt@gsLineThicknessF
      else
         plot_heavy_ice_symbol(wks, ax, ay, p_res@ice_sym_width, \
                                            p_res@ice_sym_height, b_res)
         p_res@gsLineThicknessF = 2.0 * opt@gsLineThicknessF
         plot_heavy_ice_symbol(wks, ax, ay, p_res@ice_sym_width, \
                                            p_res@ice_sym_height, p_res)
         p_res@gsLineThicknessF = opt@gsLineThicknessF
      end if

     ;Add the icing info
     ;gsn_text_ndc(wks, top, ax, ay+delt, bxres)
     ;gsn_text_ndc(wks, top, ax, ay+delt, txres)
     ;gsn_text_ndc(wks, bot, ax, ay-delt-0.75*p_res@ice_sym_height, bxres)
     ;gsn_text_ndc(wks, bot, ax, ay-delt-0.75*p_res@ice_sym_height, txres)

      gsn_text_ndc(wks, top, ax+sdst, ay+delt-sdst, bxres)
      gsn_text_ndc(wks, top, ax,      ay+delt, txres)
      gsn_text_ndc(wks, bot, ax+sdst, ay-delt-0.75*p_res@ice_sym_height-sdst, bxres)
      gsn_text_ndc(wks, bot, ax,      ay-delt-0.75*p_res@ice_sym_height, txres)
   end do

   endTime = get_cpu_time()
   print("Time used for icings: " + (endTime - begTime))

   delete([/begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
            alon, alat, range_str, top, bot/])
end


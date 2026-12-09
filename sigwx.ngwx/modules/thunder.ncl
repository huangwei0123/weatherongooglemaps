load "$NGWX_HOME/modules/utils.ncl"

;==============================================================
;Symbols for thunder storms:

;The abbreviations for fill areas: 
;	SCT:  Scattered
;	NMRS: Numerous
;	FEW:  Few
;	ISOL: Isolated
;Are used for the frequency/coverage of the event.   

;We generally place that textual abbreviation in the polygon next to;
;or above the symbol for:
;	Thunderstorms "R",
;	Rain Showers "'''".
;No symbols for those four abbreviations are used.

;The value next to the  abbreviation in the data;
;is the tops of the Thunderstorms,  Rain Showers area.

;Thanks,
;--Steve
;==============================================================

;--------------------------------------------------------------
;function to get plot options for each zoom level

undef("thunder_options")
function thunder_options(zoom_level:integer)
begin
   opt = True

   set_gsLine_opt(opt, zoom_level)
   set_txFont_opt(opt, zoom_level)

   opt@gsLineColor = "Green"
   opt@gsFillColor = "green"

   return opt
end

;--------------------------------------------------------------
;reference page: https://www.ncl.ucar.edu/Document/Functions/Built-in/wmlabs.shtml
;Precedure to plot thunders

undef("plot_thunders_region")
procedure plot_thunders_region(lon[*]:float, lat[*]:float, \
                               amp:float, length:float, \
                               wks, plot:graphic, p_res:logical)
local npts, x, y, nx, ny, newxy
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
      plot_thunders_region(wlon, wlat, amp, length, wks, plot, p_res)

      elat = latlon_list[2]
      elon = latlon_list[3]
     ;print("elat = " + elat + ", elon = " + elon)
      plot_thunders_region(elon, elat, amp, length, wks, plot, p_res)

      delete(latlon_list)

      return
   end if

   if(any(lon .lt. -180.0)) then
      latlon_list = split_west_circle(lat, lon)

      wlat = latlon_list[0]
      wlon = latlon_list[1]
     ;print("wlat = " + wlat + ", wlon = " + wlon)
      plot_thunders_region(wlon, wlat, amp, length, wks, plot, p_res)

      elat = latlon_list[2]
      elon = latlon_list[3]
     ;print("elat = " + elat + ", elon = " + elon)
      plot_thunders_region(elon, elat, amp, length, wks, plot, p_res)

      delete(latlon_list)

      return
   end if

   npts = dimsizes(lon)
   x = new((/npts/), float)
   y = new((/npts/), float)
   datatondc(plot, lon, lat, x, y)

   nx = new((/npts + 1/), typeof(x))
   ny = new((/npts + 1/), typeof(y))

   nx(:npts-1) = x(:npts-1)
   ny(:npts-1) = y(:npts-1)

   nx(npts) = x(0)
   ny(npts) = y(0)

  ;print(" lon = " + lon + ", lat = " + lat + ", x = " + x + ", y = " + y)

   newxy = get_wavy_array(nx, ny, amp, length)
   delete([/nx, ny/])

   nx = newxy[0]
   ny = newxy[1]

  ;now fill the polygon
   gsn_polygon_ndc(wks, nx, ny, p_res)      
   gsn_polyline_ndc(wks, nx, ny, p_res)

   delete([/npts, x, y, nx, ny, newxy/])
end

;--------------------------------------------------------------
;reference page: https://www.ncl.ucar.edu/Document/Functions/Built-in/wmlabs.shtml
;Precedure to plot thunders

undef("plot_thunders")
procedure plot_thunders(num_thunders:integer, thunder_strs:string, \
                        num_thunder_lbs:integer, thunder_lb_strs:string, \
                        wks, plot:graphic, opt:logical)
local begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
      newlon, newlat, type_str, type, val, alon, alat,
      ax, ay
begin
   begTime = get_cpu_time()

   if(num_thunders .le. 0) then
      return
   end if

   print("num_thunders = " + num_thunders)

   p_res                      = True
   p_res@gsLineColor          = opt@gsLineColor
   p_res@gsLineThicknessF     = opt@gsLineThicknessF

   p_res@gsFillIndex          = opt@gsFillIndex
   p_res@gsFillScaleF         = opt@gsFillScaleF
   p_res@gsFillColor          = opt@gsFillColor
   p_res@gsFillLineThicknessF = opt@gsFillLineThicknessF
   p_res@gsFillDotSizeF       = opt@gsFillDotSizeF

   txres                    = True                      ; text mods desired
   txres@txFont             = opt@txFont
   txres@txFontColor        = opt@txFontColor
   txres@txFontHeightF      = opt@txFontHeightF
   txres@txFontThicknessF   = opt@txFontThicknessF

   amp                      = opt@wave_amplitude
   length                   = opt@wave_length
   delt                     = opt@y_offset

   dq = str_get_dq()
      
   type_str = "Missing"
   type = "Missing"
   val  = "Missing"
   data_str = "Missing"

   alat = 0.0
   alon = 0.0

   do n = 0, num_thunders - 1
     ;print("thunder_strs " + n + ": <" + thunder_strs(n) + ">")

      if(num_thunder_lbs .eq. num_thunders) then
         llpos_str = str_split(thunder_lb_strs(n), " ")
         alat = tofloat(llpos_str(2))
         alon = tofloat(llpos_str(3))

         info := str_split(thunder_strs(n), dq)
        ;print("info = <" + info + ">")

         latlon_str := str_split(info(1), " ")
         lon = tofloat(latlon_str(0::2))
         lat = tofloat(latlon_str(1::2))
      else
         info := str_split(thunder_strs(n), "{")
        ;print("info = <" + info + ">")

         data_str := str_split(info(1), "}")
        ;print("data_str = " + data_str)
 
         latlon_str := str_split(data_str(0), " ")
         lon = tofloat(latlon_str(0::2))
         lat = tofloat(latlon_str(1::2))

         alat = dim_avg(lat)
         alon = dim_avg(lon)
      end if

     ;print(" lon = " + lon + ", lat = " + lat + ", x = " + x + ", y = " + y)

      ax = 0.0
      ay = 0.0
      datatondc(plot, alon, alat, ax, ay)

     ;tv_str := str_split(data_str(1), " ")
     ;tim = tolong(tv_str(0))
     ;val = toint(tv_str(1))

      plot_thunders_region(lon, lat, amp, length, wks, plot, p_res)

      if(num_thunder_lbs .eq. 0) then
         type_str := str_split(info(0), " ")
        ;print("type_str = " + type_str)
      
         type = type_str(2)
         val  = type_str(3)
 
        ;print("type = " + type + ", val = " + val + ", alat = " + alat + ", alon = " + alon)

         txres@txFont           = opt@txFont
        ;txres@txFontColor      = 1                         ; font color (white here).
         txres@txFontColor      = "White"                   ; font color (white here).
        ;txres@txFontHeightF    = opt@txFontHeightF
         txres@txFontHeightF    = 0.50 * opt@txFontHeightF
         gsn_text_ndc(wks, type, ax, ay+delt, txres) 
         gsn_text_ndc(wks, val,  ax, ay-delt, txres) 

        ;Refer to: https://www.ncl.ucar.edu/Document/Graphics/Images/font136.png
         txres@txFont           = 136                       ; font  weather 1
        ;txres@txFontColor      = 2                         ; font color (red here).
         txres@txFontColor      = "Red"                     ; font color (red here).
         txres@txFontHeightF    = 1.25 * opt@txFontHeightF
         txres@txFontThicknessF = 2.00 * opt@txFontThicknessF

        ;if(type .eq. "SCT") then
        ;   txres@txFont        = 137
        ;   if(ay .gt. 0.5) then
        ;      gsn_text_ndc(wks, "p", ax, ay, txres)
        ;   else
        ;      gsn_text_ndc(wks, "s", ax, ay, txres)
        ;   end if
        ;else
            gsn_text_ndc(wks, "2", ax, ay, txres)
        ;end if
      else
        ;Refer to: https://www.ncl.ucar.edu/Document/Graphics/Images/font136.png
         txres@txFont           = 136                       ; font  weather 1
        ;txres@txFontColor      = 2                         ; font color (red here).
         txres@txFontColor      = "Red"                     ; font color (red here).
         txres@txFontHeightF    = 1.25 * opt@txFontHeightF
         txres@txFontThicknessF = 2.00 * opt@txFontThicknessF
         gsn_text_ndc(wks, "2", ax, ay, txres) 
      end if

      delete([/ax, ay, lon, lat/])
   end do

   endTime = get_cpu_time()
   print("Time used for thunder: " + (endTime - begTime))

   delete([/begTime, endTime, n, info, data_str, latlon_str, \
            type, val, alon, alat/])
end


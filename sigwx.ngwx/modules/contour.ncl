load "$NGWX_HOME/modules/utils.ncl"

;--------------------------------------------------------------
;function to get plot options for each zoom level

undef("contour_options")
function contour_options(zoom_level:integer)
begin
   opt = True

   set_gsLine_opt(opt, zoom_level)
   set_txFont_opt(opt, zoom_level)

   opt@gsLineColor = "White"

   return opt
end

;--------------------------------------------------------------
;Precedure to plot contour lines (as plongons).

undef("plot_contours")
procedure plot_contours(num_contours, contour_strs, wks, plot, opt)
local begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
      civf_str, color, plines
begin
   begTime = get_cpu_time()
   print("num_contours = " + num_contours)

   p_res                        = True
   p_res@gsLineColor            = opt@gsLineColor
   p_res@gsLineThicknessF       = 0.50 * opt@gsLineThicknessF
   p_res@gsLineLabelFontColor   = opt@gsLineLabelFontColor
   p_res@gsLineLabelFontHeightF = opt@gsLineLabelFontHeightF

   plines = new((/num_contours/), graphic)

   do n = 0, num_contours - 1
     ;print("contour_strs " + n + ": <" + contour_strs(n) + ">")

      info := str_split(contour_strs(n), "{")
     ;print("info = <" + info + ">")

      data_str := str_split(info(1), "}")
     ;print("data_str = " + data_str)

      latlon_str := str_split(data_str(0), " ")
      lon := tofloat(latlon_str(0::2))
      lat := tofloat(latlon_str(1::2))

     ;print(" lon = " + lon + ", lat = " + lat)

      tv_str := str_split(data_str(1), " ")
      tim = tolong(tv_str(0))
      val = toint(tv_str(1))
     ;print("Countour " + n + ": time = " + tim + ", val = " + val)

      p_res@gsLineLabelString = tv_str(1)

      plines(n) = gsn_add_polyline(wks, plot, lon, lat, p_res)
   end do

   plot@contour_lines = plines

   endTime = get_cpu_time()
   print("Time used for contours: " + (endTime - begTime))

   delete([/begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
            plines/])
end


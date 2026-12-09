 load "$NGWX_HOME/modules/utils.ncl"

;--------------------------------------------------------------
;function to get plot options for each zoom level

undef("jet_options")
function jet_options(zoom_level:integer)
begin
   opt = True

   set_gsLine_opt(opt, zoom_level)
   set_txFont_opt(opt, zoom_level)

   opt@gsLineColor      = "Cyan"      ; color of lines

  ;opt@txFontColor      = 1           ; font color (white here).
   opt@txFontColor      = "White"     ; font color (white here).

  ;WBA (Wmap internal parameter for angle of wind barb ticks)
  ;WBC (Wmap internal parameter for size of sky cover circle)
  ;WBD (Wmap internal parameter for space between wind barb ticks)
  ;WBF (Wmap internal parameter for wind barb sky cover symbol)
  ;WBL (Wmap internal parameter for size of station model labels)
  ;WBR (Wmap internal parameter for size of calm circle)
  ;WBS (Wmap internal parameter for wind barb size)
  ;WBT (Wmap internal parameter for length of wind barb ticks)

   opt@barb_color_index = 4           ; Cyan
   opt@barb_tilt_degree = 60.0        ; degrees the shaft tilted.

   opt@arrow_core_color = 4           ; color index for interior of arrow (Cyan for now)
   opt@arrow_bndy_color = 4           ; color index for arrow outline (Cyan for now)

   opt@gsLineDashPattern= 0

   gsLineThicknessF = 6.0

   barb_size         = 0.500
   barb_width        = 5.000
   barb_length       = 0.500
   barb_shaft_leng   = 0.050

   arrow_size        = 0.025
   arrow_tail_length = 1.000        ; scale factor for length of arrow tail

  ;factor = 0.80^zoom_level
   factor = 0.75^zoom_level

  ;opt@gsLineThicknessF  = factor * gsLineThicknessF
   opt@gsLineThicknessF  = gsLineThicknessF

   opt@barb_size         = factor * barb_size
   opt@barb_width        = factor * barb_width
   opt@barb_length       = factor * barb_length
   opt@barb_shaft_leng   = factor * barb_shaft_leng

   opt@arrow_size        = factor * arrow_size
   opt@arrow_tail_length = factor * arrow_tail_length

   return opt
end

;--------------------------------------------------------------
;Precedure to draw windbarb

undef("draw_windbarb")
;procedure draw_windbarb(lon, lat, spd, dir, wks, barb_size, barb_width, bci)
procedure draw_windbarb(lon, lat, spd, dir, wks)
local rad, u, v, factor
begin
   rad = 4.0*atan(1.0)/180.

  ;wmsetp("wdf", 1)                 ; meteorological dir
  ;wmsetp("col", bci)
  ;wmsetp("wbs", barb_size)
  ;wmsetp("blw", barb_width)

  ;1 knots is 0.514444 meters persecond.
  ;factor = -0.514444
   factor = -1.0

   if(spd .lt. 1.0) then
      continue
   end if

   u = factor * spd * sin(rad * dir)
   v = factor * spd * cos(rad * dir)

  ;print("draw_barbs lon = " + lon(n) + ", lat = " + lat(n) \
  ;    + ", spd = " + spd + ", dir = " + dir \
  ;    + ", u = " + u + ", v = " + v)

   wmbarbmap(wks, lat, lon,  u, v)  ; Plot barbs.

   delete([/rad, u, v, factor/])
end

;--------------------------------------------------------------
;Precedure to draw jet line

undef("draw_jet_line")
procedure draw_jet_line(num_lls, lon, lat, wks, plot, p_res, opt)
local npts, mpts, u, ylat, ylon
begin
   npts = num_lls - 1

   mpts = 11 * npts + 1
   u = fspan(0., 1., mpts)

   ylat = new((/mpts/), float)
   ylon = new((/mpts/), float)

   ftkurv(lon, lat, u, ylon, ylat)

   pline = gsn_add_polyline(wks, plot, ylon, ylat, p_res)

   delete([/npts, mpts, u, ylat, ylon/])

   jet_line = unique_string("jet_line")
   plot@$jet_line$ = pline
end

;--------------------------------------------------------------
;Precedure to draw jet arrow

undef("draw_jet_arrow")
procedure draw_jet_arrow(num_lls, lon, lat, wind_dir, wks, opt)
local npts, deg, dir
begin
   npts = num_lls - 1
   deg = 180.0 / (4.0*atan(1.0))

   if(wind_dir .gt. 180.0) then
      dir  = deg * atan2(lat(npts) - lat(npts-1), lon(npts) - lon(npts-1))
      wmsetp("ARD - arrow direction", dir)
      wmlabs(wks, lat(npts), lon(npts), "Arrow")
   else
      dir  = deg * atan2(lat(0) - lat(1), lon(0) - lon(1))
      wmsetp("ARD - arrow direction", dir)
      wmlabs(wks, lat(0), lon(0), "Arrow")
   end if

   delete([/npts, deg, dir/])
end

;--------------------------------------------------------------
;Precedure to plot jets map part

undef("plot_jets_map_part")
procedure plot_jets_map_part(num_jets:integer, jet_strs:string, \
                             num_winds:integer, wind_strs:string, \
                             wks, plot, opt)
local begTime, endTime, n, info, latlon_str, lon, lat, plines, txt
begin
   begTime = get_cpu_time()

   if(num_jets .le. 0) then
      return
   end if

  ;print(opt)
   print("num_jets = " + num_jets)
   print("num_winds = " + num_winds)

   jtexts = new((/num_jets/), graphic)

   p_res                  = True
   p_res@gsLineColor      = opt@gsLineColor
   p_res@gsLineThicknessF = opt@gsLineThicknessF

   txres                  = True
   txres@txFont           = opt@txFont
   txres@txFontColor      = opt@txFontColor
   txres@txFontHeightF    = 0.50 * opt@txFontHeightF
   txres@txFontThicknessF = opt@txFontThicknessF
   delt                   = opt@y_offset

   p_res@gsLineDashPattern  = opt@gsLineDashPattern

   dq = str_get_dq()

   do n = 0, num_jets - 1
     ;print("wind_strs " + n + ": <" + wind_strs(n) + ">")
      info := str_split(wind_strs(n), " ")
     ;tim = tolong(info(1))
     ;val = tofloat(info(2:4))
      txt = "FL"+info(5)

     ;print("jet_strs " + n + ": <" + jet_strs(n) + ">")

      info := str_split(jet_strs(n), dq)
     ;print("info = <" + info + ">")

      latlon_str := str_split(info(1), " ")
      lon := tofloat(latlon_str(0::2))
      lat := tofloat(latlon_str(1::2))

      npts = dimsizes(lon)

     ;Add the jet flight info
      jtexts(n) = gsn_add_text(wks, plot, txt, lon(npts/2), lat(npts/2), txres)

     ;Draw a vector to represent the jet stream
      draw_jet_line(npts, lon, lat, wks, plot, p_res, opt)
   end do

   plot@jet_texts = jtexts
  ;draw(plot)

   endTime = get_cpu_time()
   print("Time used for jet map part: " + (endTime - begTime))

   delete([/begTime, endTime, n, npts, info, latlon_str, lon, lat, \
            jtexts, npts/])
end

;--------------------------------------------------------------
;Precedure to plot jets wks part

undef("plot_jets_wks_part")
procedure plot_jets_wks_part(num_jets:integer, jet_strs:string, \
                             num_winds:integer, wind_strs:string, \
                             wks, opt)
local begTime, endTime, n, info, latlon_str, lon, lat, val
begin
   begTime = get_cpu_time()

   if(num_jets .le. 0) then
      return
   end if

  ;print(opt)
   print("num_jets = " + num_jets)
   print("num_winds = " + num_winds)

   wmsetp("wdf", 1)                     ; meteorological dir
   wmsetp("col", opt@barb_color_index)
   wmsetp("wbs", opt@barb_size)
   wmsetp("blw", opt@barb_width)
   wmsetp("wbt", opt@barb_length)
   wmsetp("wbs", opt@barb_shaft_leng)

   wmsetp("ARS - arrow size",                            opt@arrow_size)
   wmsetp("AWC - color index for interior of arrow",     opt@arrow_core_color)
  ;wmsetp("ARD - arrow direction",225.)
   wmsetp("AOC - color index for arrow outline",         opt@arrow_bndy_color)
   wmsetp("ARL - scale factor for length of arrow tail", opt@arrow_tail_length)

   dq = str_get_dq()

   do n = 0, num_jets - 1
     ;print("wind_strs " + n + ": <" + wind_strs(n) + ">")
      info := str_split(wind_strs(n), " ")
     ;tim = tolong(info(1))
      val = tofloat(info(2:4))
     ;txt = "FL"+info(5)

     ;print("jet_strs " + n + ": <" + jet_strs(n) + ">")

      info := str_split(jet_strs(n), dq)
     ;print("info = <" + info + ">")

      latlon_str := str_split(info(1), " ")
      lon := tofloat(latlon_str(0::2))
      lat := tofloat(latlon_str(1::2))

      npts = dimsizes(lon)

      if(lat(npts/2) .ge. 0.0) then
         wmsetp("wba", opt@barb_tilt_degree)  ; wind-barb tilt degrees.
      else
         wmsetp("wba", -opt@barb_tilt_degree)  ; wind-barb tilt degrees.
      end if

      draw_jet_arrow(npts, lon, lat, val(1), wks, opt)

      draw_windbarb(lon(npts/2), lat(npts/2), val(0), val(1), wks)
   end do

   endTime = get_cpu_time()
   print("Time used for jet wks part: " + (endTime - begTime))

   delete([/begTime, endTime, n, npts, info, latlon_str, lon, lat, npts/])
end


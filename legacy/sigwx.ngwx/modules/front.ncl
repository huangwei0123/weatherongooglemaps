load "$NGWX_HOME/modules/utils.ncl"

;--------------------------------------------------------------
;function to get plot options for each zoom level

undef("front_options")
function front_options(zoom_level:integer)
begin
   opt = True

   opt@zoom_level = zoom_level

  ;wmsetp("nms", 5)           ; number of triangles
  ;wmsetp("sty", -1)          ; draw cold front side ahead
  ;wmsetp("rev", 0)           ; reverse front triangle or bums side

  ;Fortran calls foe the parameters
  ;CALL WMSETR('LIN - line widths of warm/cold front lines',3.)
  ;CALL WMSETR('BEG - space before first front symbol',0.02)
  ;CALL WMSETR('END - space after last front symbol',0.02)
  ;CALL WMSETR('BET - space between front symbols',.03)
  ;CALL WMSETR('SWI - size of symbols on front line',.04)

   frontal_line_width = 4.0     ; Line width of front curve.
   dist2beg           = 0.0002  ; distance to start triangles/bumps
   dist2end           = 0.0002  ; distance to end triangles/bumps
   dist_between       = 0.0010  ; distance between bumps/triangles
   bumpNtriangle_size = 0.0150  ; the size of the bumps and triangles.
   gsLineThicknessF   = 6.0     ; Line thickness for trof/frzline
   gsEdgeDashSegLenF  = 0.15    ; the length of each segment of the dash pattern

   factor0  = 0.85^zoom_level
   factor1 = 0.65^zoom_level

   opt@lin              = factor1 * frontal_line_width
   opt@beg              = factor1 * dist2beg
   opt@end              = factor1 * dist2end
   opt@bet              = factor1 * dist_between
   opt@swi              = factor1 * bumpNtriangle_size

  ;opt@gsLineThicknessF = factor0 * gsLineThicknessF
   opt@gsLineThicknessF = gsLineThicknessF
   opt@gsEdgeDashSegLenF= factor1 * gsEdgeDashSegLenF

   return opt
end

;Draw a stationary front.
undef("draw_stationary_front")
procedure draw_stationary_front(xlat:float, xlon:float, wks)
begin
   wmsetp("fro", "stationary"); Specify stationary front.
   wmsetp("cfc", 3)           ; Use blue for the triangles.
   wmsetp("wfc", 2)           ; Use red for the bumps.
  ;wmsetp("rev", 1)           ; reverse triangle/bumps side
  
  ;print("xlat = " + xlat + ", xlon = " + xlon)

   wmdrft(wks, xlat, xlon)   ; Draw front.
end

;Draw a cold front.
undef("draw_cold_front")
procedure draw_cold_front(xlat:float, xlon:float, wks)
local np
begin
   wmsetp("fro", "cold")      ; Specify cold front.
   wmsetp("cfc", 3)           ; Use blue for the triangles.
   wmsetp("rev",  1)          ; reverse cold triangle side

  ;print("xlat = " + xlat + ", xlon = " + xlon)

   wmdrft(wks, xlat, xlon)   ; Draw front.
end

;Draw a warm front.
undef("draw_warm_front")
procedure draw_warm_front(xlat:float, xlon:float, wks)
begin
   wmsetp("fro", "warm")      ; Specify warm front.
   wmsetp("wfc", 2)           ; Use red for the bumps.
  ;wmsetp("sty", -2)          ; draw warm front side arear
   wmsetp("rev",  1)          ; reverse bumps side

  ;print("xlat = " + xlat + ", xlon = " + xlon)

   wmdrft(wks, xlat, xlon)   ; Draw front.
end

;Draw a occluded front
procedure draw_occluded_front(xlat:float, xlon:float, wks)
begin
   wmsetp("fro", "occluded")  ; Specify occluded front.
   wmsetp("cfc", 5)           ; Use magenta for the triangles.
   wmsetp("wfc", 5)           ; Use magenta for the bumps as well
   wmsetp("rev", 1)           ; reverse triangle/bumps side

  ;print("xlat = " + xlat + ", xlon = " + xlon)

   wmdrft(wks, xlat, xlon)   ; Draw front.
end

;Draw a trof.
undef("draw_trof")
function draw_trof(xlat:float, xlon:float, wks, plot, p_res)
local mpts, npts, u, ulat, ulon, ylat, ylon
begin
   p_res@gsLineColor       = "White"                   ; color of lines
  ;p_res@gsLineThicknessF  = 6.0                       ; thickness of lines
   p_res@gsLineDashPattern = 1
  ;p_res@gsLineLabelString = "trof"                    ; adds a line label string

  ;pline = gsn_add_polyline(wks, plot, xlon, xlat, p_res)

   uniqlist = get_unique_points(xlon, xlat)

   npts = uniqlist[0]
   ulon = uniqlist[1]
   ulat = uniqlist[2]

   mpts = 11 * npts + 1
   u = fspan(0., 1., mpts)

   ylat = new((/mpts/), float)
   ylon = new((/mpts/), float)

   ftkurv(ulon, ulat, u, ylon, ylat)

   pline = gsn_add_polyline(wks, plot, ylon, ylat, p_res)

   delete([/npts, mpts, u, ulat, ulon, ylat, ylon/])

   return pline
end

;Draw a polyline
undef("draw_a_polyline")
function draw_a_polyline(xlat:float, xlon:float, wks, plot, p_res)
local mpts, npts, u, ylat, ylon
begin
   npts = dimsizes(xlat)

   mpts = 10 * (npts-1) + 1
   u = fspan(0., 1., mpts)

   ylat = new((/mpts/), float)
   ylon = new((/mpts/), float)

   ftkurv(xlon, xlat, u, ylon, ylat)

   pline = gsn_add_polyline(wks, plot, ylon, ylat, p_res)

   delete([/npts, mpts, u, ylat, ylon/])

   return pline
end


;Draw a freeze line
undef("draw_frzline")
function draw_frzline(xlat:float, xlon:float, wks, plot, p_res)
local npts, ulat, ulon
begin
   p_res@gsLineColor       = "Blue"                     ; color of lines
  ;p_res@gsLineThicknessF  = 6.0                        ; thickness of lines
   p_res@gsLineDashPattern = 1
  ;p_res@gsLineLabelString = "frzline"                  ; adds a line label string

   uniqlist = get_unique_points(xlon, xlat)

   plines = new((/2/), graphic)

   npts = uniqlist[0]
   ulon = uniqlist[1]
   ulat = uniqlist[2]

  ;print("ulon = " + ulon + ", ulat = " + ulat)

   nseg = 0
   nbgn = 0

   do n = 1, npts - 2
      if((ulon(n) .lt. -150.0) .and. (ulon(n+1) .gt. 150.0)) then
         plines(nseg) = draw_a_polyline(ulat(nbgn:n), ulon(nbgn:n), wks, plot, p_res)
         nbgn = n + 1
         nseg = nseg + 1

        ;print("nseg = " + nseg + ", nbgn = " + nbgn)
        ;print("ulat(nbgn:n) = " + ulat(nbgn:n) + ", ulon(nbgn:n) = " + ulon(nbgn:n))
      end if
   end do

   if(nseg .lt. 1) then
      plines(0) = draw_a_polyline(ulat, ulon, wks, plot, p_res)
   end if

   delete([/npts, uniqlist, nseg, nbgn/])

   return plines
end

;--------------------------------------------------------------
;Precedure to plot fronts on wks

undef("draw_a_front")
procedure draw_a_front(fr_lat[*]:float, fr_lon[*]:float, fr_type:string, wks, \
                       zoom_level:integer, \
                       num_cold:integer, num_warm:integer, \
                       num_occluded:integer, num_stationary:integer)
begin
   if(all(fr_lon .lt. -180.0)) then
      fr_lon = fr_lon + 360.0
   end if

   if(all(fr_lon .gt. 180.0)) then
      fr_lon = fr_lon - 360.0
   end if

   if(any(fr_lon .lt. -180.0)) then
      latlon_list = split_west_line(fr_lat, fr_lon)

      wlat = latlon_list[0]
      wlon = latlon_list[1]

      draw_a_front(wlat, wlon, fr_type, wks, \
                   zoom_level, num_cold, num_warm, \
                   num_occluded, num_stationary)

      elat = latlon_list[2]
      elon = latlon_list[3]

      draw_a_front(elat, elon, fr_type, wks, \
                   zoom_level, num_cold, num_warm, \
                   num_occluded, num_stationary)

      delete(latlon_list)

      return
   end if

   if(any(fr_lon .gt. 180.0)) then
      latlon_list = split_east_line(fr_lat, fr_lon)

      wlat = latlon_list[0]
      wlon = latlon_list[1]
      draw_a_front(wlat, wlon, fr_type, wks, \
                   zoom_level, num_cold, num_warm, \
                   num_occluded, num_stationary)

      elat = latlon_list[2]
      elon = latlon_list[3]
      draw_a_front(elat, elon, fr_type, wks, \
                   zoom_level, num_cold, num_warm, \
                   num_occluded, num_stationary)

      delete(latlon_list)

      return
   end if

   npts = dimsizes(fr_lat)
   dlat = fr_lat(npts-1) - fr_lat(0)
   dlon = fr_lon(npts-1) - fr_lon(0)
   dist = sqrt(dlat*dlat + dlon*dlon)

  ;print("npts = " + npts)
  ;print("dist = " + dist)
  ;print("zoom_level = " + zoom_level)
  ;print("fr_lat = " + fr_lat + ", fr_lon = " + fr_lon)

   need_plot = True
   if(zoom_level .le. 3) then
      if(fr_lat(0) .gt. 45.0) then
        ;if(dist .lt. 8.0) then
         if(dist .lt. 6.0) then
            need_plot = False
         end if
      else
        ;if(dist .lt. 12.0) then
         if(dist .lt. 9.0) then
            need_plot = False
         end if
      end if
   else
      if(fr_lat(0) .gt. 45.0) then
        ;if(dist .lt. 6.00) then
         if(dist .lt. 4.00) then
            need_plot = False
         end if
      else
        ;if(dist .lt. 8.00) then
         if(dist .lt. 6.00) then
            need_plot = False
         end if
      end if
   end if

   if(need_plot) then
      if(fr_type .eq. "cold") then
         draw_cold_front(fr_lat, fr_lon, wks)
         num_cold = num_cold + 1
      end if

      if(fr_type .eq. "warm") then
         draw_warm_front(fr_lat, fr_lon, wks)
         num_warm = num_warm + 1
      end if 

      if(fr_type .eq. "occluded") then
         draw_occluded_front(fr_lat, fr_lon, wks)
         num_occluded = num_occluded + 1
      end if

      if(fr_type .eq. "stationary") then
         draw_stationary_front(fr_lat, fr_lon, wks)
         num_stationary = num_stationary + 1
      end if
   end if
end

;--------------------------------------------------------------
;Precedure to plot fronts on wks

undef("plot_fronts_on_wks")
function plot_fronts_on_wks(num_fronts:integer, front_strs:string, wks, opt)
local begTime, endTime, n, fr_info, fr_type_info, fr_type, \
      fr_data_str, fr_ll_str, fr_lon, fr_lat, plines
begin
   begTime = get_cpu_time()
   print("num_fronts = " + num_fronts)

  ;General set for fronts:
  ;wmsetp("ezf", 1)           ; Tell wmap we are using an existing map projection.
  ;wmsetp("nms", 5)           ; number of triangles
  ;wmsetp("sty", -1)          ; draw cold front side ahead
  ;wmsetp("rev", 0)           ; reverse front triangle or bums side

  ;Fortran calls foe the parameters
  ;CALL WMSETR('LIN - line widths of warm/cold front lines',3.)
  ;CALL WMSETR('BEG - space before first front symbol',0.02)
  ;CALL WMSETR('END - space after last front symbol',0.02)
  ;CALL WMSETR('BET - space between front symbols',.03)
  ;CALL WMSETR('SWI - size of symbols on front line',.04)

   wmsetp("lin", opt@lin)      ; Line width of front curve.
   wmsetp("beg", opt@beg)      ; starting 
   wmsetp("end", opt@end)      ; starting triangles/bumps
   wmsetp("bet", opt@bet)      ; distance
   wmsetp("swi", opt@swi)      ; Increase the size of the bumps and triangles.

   num_warm = 0
   num_cold = 0
   num_occluded = 0
   num_stationary = 0

   do n = 0, num_fronts - 1
     ;print("front_strs: " + n + " <" + front_strs(n) + ">")

      fr_info := str_split(front_strs(n), "{")
     ;print("fr_info = <" + fr_info + ">")

      fr_type_info = str_split(fr_info(0), " ")
      fr_type = fr_type_info(1)
     ;print("fr_type = <" + fr_type + ">")

      fr_data_str := str_split(fr_info(1), "}")
     ;print("fr_data_str = " + fr_data_str)

     ;fr_time = tolong(fr_data_str(1))

      fr_ll_str := str_split(fr_data_str(0), " ")
      fr_lon := tofloat(fr_ll_str(0::2))
      fr_lat := tofloat(fr_ll_str(1::2))

     ;print("fr_ll_str = " + fr_ll_str)
     ;print("fr_lat = " + fr_lat + ", fr_lon = " + fr_lon) 
  
      draw_a_front(fr_lat, fr_lon, fr_type, \
                   wks, opt@zoom_level, \
                   num_cold, num_warm, \
                   num_occluded, num_stationary)
   end do

   num_front_drawed = num_warm + num_cold + num_occluded \
                    + num_stationary

   print("num_front_drawed = " + num_front_drawed)

   endTime = get_cpu_time()
   print("Time used for fronts on wks: " + (endTime - begTime))

   delete([/begTime, endTime, n, fr_info, fr_type_info, fr_type, \
            fr_data_str, fr_ll_str, fr_lon, fr_lat/])
 
   return num_front_drawed
end

;-------------------------------------------------------------- 
;Precedure to plot front on map

undef("plot_fronts_on_map")
function plot_fronts_on_map(num_fronts:integer, front_strs:string, wks, plot, opt)
local begTime, endTime, n, fr_info, fr_type_info, fr_type, \
      fr_data_str, fr_ll_str, fr_lon, fr_lat, plines
begin
   begTime = get_cpu_time()
   print("num_fronts = " + num_fronts)

   p_res                   = True
   p_res@gsLineThicknessF  = opt@gsLineThicknessF
   p_res@gsEdgeDashSegLenF = opt@gsEdgeDashSegLenF

   plines = new((/num_fronts/), graphic)

   num_front_drawed = 0
   num_frzline = 0
   num_trof = 0

   do n = 0, num_fronts - 1
     ;print("front_strs: " + n + " <" + front_strs(n) + ">")

      fr_info := str_split(front_strs(n), "{")
     ;print("fr_info = <" + fr_info + ">")

      fr_type_info = str_split(fr_info(0), " ")
      fr_type = fr_type_info(1)
     ;print("fr_type = <" + fr_type + ">")

      fr_data_str := str_split(fr_info(1), "}")
     ;print("fr_data_str = " + fr_data_str)

     ;fr_time = tolong(fr_data_str(1))

      fr_ll_str := str_split(fr_data_str(0), " ")
      fr_lon := tofloat(fr_ll_str(0::2))
      fr_lat := tofloat(fr_ll_str(1::2))

      if(opt@zoom_level .lt. 3) then
         dlat = max(fr_lat) - min(fr_lat)
         dlon = max(fr_lon) - min(fr_lon)
         if((dlat .lt. 5.0) .or. (dlon .lt. 10.0)) then
            continue
         end if
      end if

     ;fr_lon = where(fr_lon .ge. 180.0, fr_lon - 180.0, fr_lon)
     ;fr_lon = where(fr_lon .lt. 0.0, fr_lon + 360.0, fr_lon)

      if(any(fr_lon .lt. -180.0)) then
         fr_lon = fr_lon + 360.0
      end if

     ;print("fr_ll_str = " + fr_ll_str)
     ;print("fr_lat = " + fr_lat + ", fr_lon = " + fr_lon) 
  
      if(fr_type .eq. "trof") then
         plines(num_front_drawed) = draw_trof(fr_lat, fr_lon, wks, plot, p_res)
         num_trof = num_trof + 1
         num_front_drawed = num_front_drawed + 1
         continue
      end if

      if(fr_type .eq. "frzline") then
         plines(num_front_drawed:num_front_drawed + 1) = draw_frzline(fr_lat, fr_lon, wks, plot, p_res)
         num_frzline = num_frzline + 1
         num_front_drawed = num_front_drawed + 2
         continue
      end if
   end do

   if((num_trof + num_frzline) .gt. 0) then
      plot@front_lines = plines(0:num_front_drawed-1)
   end if

   print("num_front_drawed = " + num_front_drawed)

   endTime = get_cpu_time()
   print("Time used for fronts on map: " + (endTime - begTime))

   delete([/begTime, endTime, n, fr_info, fr_type_info, fr_type, \
            fr_data_str, fr_ll_str, fr_lon, fr_lat, plines/])

   return num_front_drawed
end


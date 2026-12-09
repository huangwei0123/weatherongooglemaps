;---------------------------------------------------------------------------------------------------
undef("plot_empty_image")
procedure plot_empty_image(dltX:integer, dltY:integer, outFile:string)
local pixelX, pixelY, wks
begin
   pixelX = 256 * dltX
   pixelY = 256 * dltY
   wks = get_wks(pixelX, pixelY, "png", outFile)
   draw(wks)
   frame(wks)
   delete([/pixelX, pixelY, wks/])
end

;---------------------------------------------------------------------------------------------------
;Select flight level (pressure)
undef("get_flight_level")
function get_flight_level(flPressure:string)
local idx
begin
  ;flightLevelList_str=(/"0", "40", "100", "140", "180", "240", "300", "340", "390", "450", "530"/)

   flList_str=(/"1000", "850", "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
  ;flList_n  =(/ 100000, 85000, 70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)

   idx = get1Dindex(flList_str, flPressure)

   fLevel = 100 * toint(flList_str(idx))

   return fLevel
end

;---------------------------------------------------------------------------------------------------
;Select min/max based on input data
;And define other parameters, based on zoom-level.

undef("set_slp_minmax")
procedure set_slp_minmax(res:logical, vmin:float, vmax:float, zoomLevel:integer)
begin
   base_tmXBLabelFontHeightF   = 4.0
   base_cnLineDashSegLenF      = 20.0
   base_cnLineThicknessF       = 4.0
   base_cnLevelSpacingF        = 16.0
   base_cnLineLabelDensityF    = 4.0
   base_cnLineLabelFontHeightF = 0.05

   factor = 0.5^zoomLevel

   res@tmXBLabelFontHeightF    = factor * base_tmXBLabelFontHeightF
   res@cnLineDashSegLenF       = factor * base_cnLineDashSegLenF
   res@cnLineThicknessF        = factor * base_cnLineThicknessF
   res@cnLineLabelDensityF     = factor * base_cnLineLabelDensityF
   res@cnLineLabelFontHeightF  = factor * base_cnLineLabelFontHeightF

   base_cnLineLabelInterval    = 16
   mag = toint(2^zoomLevel)
   lli = base_cnLineLabelInterval / mag
   if(lli .lt. 1) then
      lli = 1
   end if
   res@cnLineLabelInterval     = lli

   if(zoomLevel .lt. 5) then
      cint = factor * base_cnLevelSpacingF
   else
      if(zoomLevel .lt. 6) then
         cint = 1.0
      else
         cint = 0.8 * 0.5^(zoomLevel - 6)
      end if
   end if

   cmin = cint * toint(vmin/cint)
   cmax = cint * (toint(vmax/cint) + 1)

   res@cnMinLevelValF  = cmin
   res@cnMaxLevelValF  = cmax
   res@cnLevelSpacingF = cint
end

;---------------------------------------------------------------------------------------------------
;Information about what to plot:
undef("set_all_task")
function set_all_task()
begin
   task = True
   task@f_name = (/"0", "40", "100", "140", "180", "240", "300", "340", "390", "450", "530"/)
   task@p_level = (/"1000", "850", "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
   task@t_level = (/06, 12, 18, 24, 30, 36, 42, 48, 54, 60, 66, 72/)

   task@p_name_2d = (/"precip_tile", \
                      "convec_precip_tile", \
                      "surface_contour", \
                      "fog"/)
   task@p_name_3d = (/"temp", \
                      "turbulence", \
                      "icing"/)
   task@n2d = dimsizes(task@p_name_2d)
   task@n3d = dimsizes(task@p_name_3d)
   task@npl = dimsizes(task@p_level)
   task@ntl = dimsizes(task@t_level)

   p2d = new((/task@n2d * task@ntl/), logical)
   p2d = False
   task@p2d = p2d

   p3d = new((/task@n3d * task@npl * task@ntl/), logical)
   p3d = False
   task@p3d = p3d

   return task
end

undef("record_finished_task")
procedure record_finished_task(task:logical, task_name:string, flp:string, tl:integer)
begin
   if(("Unknown" .eq. flp) .or. ("Surface" .eq. flp) .or. ("None" .eq. flp)) then
      n2 = get1Dindex(task@p_name_2d, task_name)
      t2 = get1Dindex(task@t_level, tl)
      task@p2d(t2 * task@n2d + n2) = True
   else
      fl = get1Dindex(task@p_level, flp)
      n3 = get1Dindex(task@p_name_3d, task_name)
      t3 = get1Dindex(task@t_level, tl)
      task@p3d((t3*task@n3d + n3)*task@npl + fl) = True
   end if
end

;---------------------------------------------------------------------------------------------------
undef("selet_a_task")
function selet_a_task(task:logical)
begin
   opt = True
  ;Search 2d plots first:
   do t2 = 0, task@ntl
   do n2 = 0, task@n2d
      if(.not. task@p2d(t2 * task@n3d + n2)) then
         opt@productName = task@p_name_2d(n2)
         opt@fcHour = task@t_level(t2)
         opt@idxTime = t2
         return opt
      end if
   end do
   end do

   do t3 = 0, task@ntl
   do n3 = 0, task@n3d
   do fl = 0, task@npl
      if(.not. task@p3d((t3*task@n3d + n3)*task@npl + fl)) then
         opt@productName = task@p_name_3d(n3)
         opt@flPressure = task@p_level(fl)
         opt@fcHour = task@t_level(t3)
         opt@idxTime = t3
         return opt
      end if
   end do
   end do
   end do

   return opt
end

;task = set_all_task()

;record_finished_task(task, "precip_tile", "Unknown")
;record_finished_task(task, "turbulence", "500")
;record_finished_task(task, "icing", "700")
;record_finished_task(task, "temp", "850")

;print(task)
;print("task@p3d = " + task@p3d)


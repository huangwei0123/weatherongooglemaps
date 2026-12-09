;*****************************************************************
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

;-----------------------------------------------------------------------------------------
;Compute FOG, by reading data first.

undef("get_fog")
function get_fog(ncFile:file, idxTime:integer)
begin
   lat = ncFile->lat
   lon = ncFile->lon

   t850 = ncFile->tmpprs(idxTime, {85000}, :, :)
   t850=t850-273.0 ; convert to celsius

   t2m = ncFile->tmpprs(idxTime, {100000}, :, :)
   t2m=t2m-273.0   ; convert to Celsius

   rh2m = ncFile->rhprs(idxTime, {100000}, :, :)

   uu850 = ncFile->ugrdprs(idxTime, {85000}, :, :)
   vv850 = ncFile->vgrdprs(idxTime, {85000}, :, :)

   w850 = sqrt(uu850^2+vv850^2)

   B = (log(rh2m/100.0) + ((17.27 * t2m) / (237.3 + t2m))) / 17.27

   td2m= (237.3 * B) / (1.0 - B)

   fsi=  4 * t2m - 2.0 * (td2m+t850) + (w850*1.94)
   nfsi = (55.0 - fsi)/24.0

   nfsi!1="lon"
   nfsi!0="lat"
   nfsi&lat = lat
   nfsi&lon = lon

   return nfsi
end

;-----------------------------------------------------------------------------------------
;Reference:
;	http://aoaws.caa.gov.tw/htdocs/projects/aoaws/model/icing/algorithm.html
;
;	Icing Algorithm
;
;	The in-flight icing algorithm implemented in the system is relatively simple,
;	and works from the following principles: 
;
;	- in-flight icing only occurs when the air temperature is below 0°C
;	- icing severity increases with increasing cloud liquid water content;
;	- clear (glaze) icing occurs between 0°C and -10°C
;	- rime (leading edge) icing occurs below -10°C
;	- clear icing has a more severe impact on aerodynamic performance than rime icing;
;	- clear icing is more difficult for the pilot to see than rime icing;
;	- therefore, clear icing is regarded as one category more severe than rime icing,
;	  because both aircraft performance and human factors issues are involved.
;
;
;	For display purposes, the severity number is interpreted as follows:
;
;	<= 0.25 none
;	> 0.25 and <= 0.5 light
;	> 0.5 and <= 0.75	moderate
;	> 0.75	severe
;
;-----------------------------------------------------------------------------------------
;Compute FOG, by reading data first.

undef("get_icing")
function get_icing(ncFile:file, idxTime:integer, flPressure:string)
begin
   wksType="png"

   fLevel=get_flight_level(flPressure)

   lat = ncFile->lat
   lon = ncFile->lon

   tmp_fl_lev = ncFile->tmpprs(idxTime, {fLevel}, :, :)

   tmp_fl_lev = tmp_fl_lev - 273.0

   cld_fl_lev = ncFile->clwmrprs(idxTime, {fLevel}, :, :)
   cld_fl_lev = 1290.0*cld_fl_lev

  ;printMinMax(cld_fl_lev,True)

   T1D  = ndtooned (tmp_fl_lev)                  ; convert to 1D array
   CL1D = ndtooned (cld_fl_lev)
       
   i1  = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.01 .and. CL1D.le.0.1); light   
   i11 = ind(T1D.le.-10. .and. CL1D.ge.0.01 .and. CL1D.le.0.6); light           ; all indices x1D > 504
   i2  = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.1 .and. CL1D.le.0.8) ; mod
   i3  = ind(T1D.le.-10. .and. CL1D.ge.0.6 .and. CL1D.le.1.2) ; mod
   i4  = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.6 ) ; sev
   i5  = ind(T1D.le.-10. .and. CL1D.ge.1.2 ) ; sev

   ice = where(T1D .lt. 0.0, 25.0*CL1D, 0.0)
 
   if(.not. any(ismissing(i1))) then
      ice(i1) = 0.25*(1.0 + (CL1D(i1) - 0.01)/0.1)
   end if
  
   if(.not. any(ismissing(i11))) then
      ice(i11) = 0.25*(1.0 + (CL1D(i11) - 0.01)/0.6)
   end if
  
   if(.not. any(ismissing(i2))) then
      ice(i2) = 0.50*(1.0 + (CL1D(i2) - 0.1)/0.7)
   end if

   if(.not. any(ismissing(i3))) then
      ice(i3) = 0.50*(1.0 + (CL1D(i3) - 0.6)/0.6)
   end if

   if(.not. any(ismissing(i4))) then
      ice(i4) = 0.75*(1.0 + (CL1D(i4) - 0.6)/0.6)
   end if

   if(.not. any(ismissing(i5))) then
      ice(i5) = 0.7*(1.0 + (CL1D(i5) - 1.2)/1.2)
   end if

   delete(T1D)
   delete(CL1D)

   icing  = onedtond(ice, dimsizes(tmp_fl_lev)); return to the original array

  ;printMinMax(icing, True)
   icing!0="lat"
   icing!1="lon"
   icing&lat = lat
   icing&lon = lon

   print("icing min = " + min(icing) + ", max = " + max(icing))

   return icing
end

;********************************************************
;http://glossary.ametsoc.org/wiki/Gradient_richardson_number
;Bulk Richardson Number: Ri = (g/theta) (partial theta/partial z)
;                           / sqrt((partial u / partial z)**2 + (partial v / partial z)**2)
;********************************************************
undef("get_turbulence")
function get_turbulence(ncFile:file, idxTime:integer, flPressure:string)
begin
   flPressureList_str = (/"1000", "850",  "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
   flTopPressureList_n=(/ 92500, 75000,  65000, 55000, 45000, 35000, 25000, 20000, 15000, 10000,  7000/)
   flPressureList_n=   (/ 97500, 85000,  70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)
   flBotPressureList_n=(/100000, 92500,  75000, 65000, 55000, 45000, 35000, 30000, 25000, 20000, 15000/)

   flidx = get1Dindex(flPressureList_str, flPressure)
   fTopPressure=flTopPressureList_n(flidx)
   fIntPressure=flPressureList_n(flidx)
   fBotPressure=flBotPressureList_n(flidx)

   lon =  ncFile->lon
   lat =  ncFile->lat
   plev = ncFile->lv_ISBL0

   alpha= 2.0/7.0

   hgt_top = ncFile->hgtprs(idxTime, {fTopPressure}, :, :)
   hgt_int = ncFile->hgtprs(idxTime, {fIntPressure}, :, :)
   hgt_bot = ncFile->hgtprs(idxTime, {fBotPressure}, :, :)

   dif_z_top = hgt_top - hgt_int
   dif_z_bot = hgt_int - hgt_bot

   t_top = ncFile->tmpprs(idxTime, {fTopPressure}, :, :)
   t_int = ncFile->tmpprs(idxTime, {fIntPressure}, :, :)
   t_bot = ncFile->tmpprs(idxTime, {fBotPressure}, :, :)

   theta_top = t_top * ((100000./fTopPressure)^alpha)
   theta_int = t_int * ((100000./fIntPressure)^alpha)
   theta_bot = t_bot * ((100000./fBotPressure)^alpha)

  ;print("min max for: t_top")
  ;printMinMax(t_top, True)
  ;print("min max for: theta_top")
  ;printMinMax(theta_top, True)

   uu_top = ncFile->ugrdprs(idxTime, {fTopPressure}, :, :)
   vv_top = ncFile->vgrdprs(idxTime, {fTopPressure}, :, :)
   uu_int = ncFile->ugrdprs(idxTime, {fIntPressure}, :, :)
   vv_int = ncFile->vgrdprs(idxTime, {fIntPressure}, :, :)
   uu_bot = ncFile->ugrdprs(idxTime, {fBotPressure}, :, :)
   vv_bot = ncFile->vgrdprs(idxTime, {fBotPressure}, :, :)
  
   avg_theta_top = 0.5 * (theta_top + theta_int)
   avg_theta_bot = 0.5 * (theta_int + theta_bot)
   dif_theta_top = theta_top - theta_int
   dif_theta_bot = theta_int - theta_bot
 
   dif_ww_top = (uu_top - uu_int)^2 + (vv_top - vv_int)^2
   dif_ww_bot = (uu_int - uu_bot)^2 + (vv_int - vv_bot)^2

   minval = 1.0e-6

   dif_theta_top = where(dif_theta_top .lt. minval, minval, dif_theta_top)
   dif_theta_bot = where(dif_theta_bot .lt. minval, minval, dif_theta_bot)

   dif_ww_top = where(dif_ww_top .lt. minval, minval, dif_ww_top)
   dif_ww_bot = where(dif_ww_bot .lt. minval, minval, dif_ww_bot)

  ;print("min max for: theta_bot")
  ;printMinMax(dif_theta_bot,True)
  ;print("min max for: dif_z_top")
  ;printMinMax(dif_z_top,True)

   RI_top = (9.89616 * dif_z_top * dif_theta_top) / (avg_theta_top * dif_ww_top)
   RI_bot = (9.89616 * dif_z_bot * dif_theta_bot) / (avg_theta_bot * dif_ww_bot)

   RI= (1./RI_top) + (1./RI_bot)

   RI!0="lat"
   RI!1="lon"
   RI&lat = lat
   RI&lon = lon
   RI@_FillValue = -1.0e20
   RI = where(RI .gt. 0.1, RI, RI@_FillValue)

   return RI
end

;********************************************************
undef("get_wind_temp")
function get_wind_temp(ncFile:file, idxTime:integer, flPressure:string)
begin
   flPressureList_str = (/"1000", "850",  "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
   flPressureList_n=   (/ 97500, 85000,  70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)

   flidx = get1Dindex(flPressureList_str, flPressure)
   fLevel=flPressureList_n(flidx)

   uu = ncFile->ugrdprs(idxTime, {fLevel}, :, :)
   vv = ncFile->vgrdprs(idxTime, {fLevel}, :, :)
   tt = ncFile->tmpprs( idxTime, {fLevel}, :, :)
   tt = tt - 273.0

   return ([/uu, vv, tt/])
end

;********************************************************
undef("get_sea_level_pressure")
function get_sea_level_pressure(ncFile:file, idxTime:integer)
begin
   if(ismissing(idxTime)) then
      print("surface_contours: forecastHours not in time Coordinates")
      exit
   end if

   slp = ncFile->prmslmsl(idxTime, :, :)

  ;input units Pa (pascals)
  ;we want millibars
   slp= 0.01 * slp

   return slp
end

;------------------------------------------------------------
;Function to get a plot variable based:
;	productName

undef("get_plot_var")
function get_plot_var(res:logical, ncFile:file, productName:string, \
                      idxTime:integer, flPressure:string)
begin
   if(productName.eq."icing_tile") then
      var_180 = get_icing(ncFile, idxTime, flPressure)
     ;var_180@units = "None"

      colors = get_icing_colors()
      levels = get_icing_levels()

      set_cn_fill_res(res, levels, colors)

      return var_180
   end if

   if(productName.eq."turbulence_tile") then
      var_180 = get_turbulence(ncFile, idxTime, flPressure)
     ;var_180@units = "None"

      colors = get_turbulence_colors()
      levels = get_turbulence_levels()

      set_cn_fill_res(res, levels, colors)

      return var_180
   end if

   if(productName .eq. "wind_tile") then
      uvt = get_wind_temp(ncFile, idxTime, flPressure)

      return uvt
   end if

   if(productName.eq."convec_precip_tile") then
      var_180 = ncFile->acpcpsfc(idxTime, :, :)

     ;Original precipitation has units kg/m-2.
     ;We need to convert it inches:
      factor = 0.0393701
      var_180 = factor * var_180
      var_180@units = "inch"

      colors = get_precip_colors()
      levels = get_precip_levels()

      set_cn_fill_res(res, levels, colors)

      return var_180
   end if

   if(productName.eq."precip_tile") then
      var_180 = ncFile->apcpsfc(idxTime, :, :)

     ;Original precipitation has units kg/m-2.
     ;We need to convert it inches:
      factor = 0.0393701
      var_180 = factor * var_180
      var_180@units = "inch"

      colors = get_precip_colors()
      levels = get_precip_levels()

      set_cn_fill_res(res, levels, colors)

      return var_180
   end if

   if(productName.eq."fog_tile") then
      var_180 = get_fog(ncFile, idxTime)
     ;var_180@units = "None"

      colors = get_fog_colors()
      levels = get_fog_levels()

      set_cn_fill_res(res, levels, colors)

      return var_180
   end if

   if(productName.eq."surface_contours_tile") then
      var_180 = get_sea_level_pressure(ncFile, idxTime)
     ;var_180@units = "None"

      set_cn_line_res(res, 900.0, 1080.0)

      return var_180
   end if

   return 0
end


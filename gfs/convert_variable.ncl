;-----------------------------------------------------------------------------------------
undef("get_fp_list")
function get_fp_list()
begin
   pressure_list  = (/1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100/)
  ;height_list    = (/   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530/)
   return pressure_list
end

;--------------------------------------------------------------------
undef("transform_coords")
procedure transform_coords(var:float)
begin
   if(all(iscoord(var, (/"lat","lon"/)))) then
      lon = var&lon
      lat = var&lat
      ndims = dimsizes(dimsizes(var))

      if(lat(0) .gt. 0.0) then
        ;print("a) ndims = " + ndims)
         if(ndims .eq. 2) then
            var = var(::-1, :)
         else
            var = var(:, ::-1, :)
         end if
      end if

      if(lon(1) .gt. 0.0) then
        ;print("a) Variable flipped")
         var = lonFlip(var)
      end if
   end if

   if(all(iscoord(var, (/"lat_0","lon_0"/)))) then
      lon = var&lon_0
      lat = var&lat_0
      ndims = dimsizes(dimsizes(var))

      if(lat(0) .gt. 0.0) then
        ;print("b) ndims = " + ndims)
         if(ndims .eq. 2) then
            var = var(::-1, :)
         else
            var = var(:, ::-1, :)
         end if
      end if

      if(lon(1) .gt. 0.0) then
        ;print("b) Variable flipped")
         var = lonFlip(var)
      end if
   end if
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
undef("get_icing_at")
function get_icing_at(gfsFile:file, flPressure:string)
local fLevel, tmp_fl_lev, cld_fl_lev, T1D, CL1D, i1, i11, i2, i3, i4, i5, ice
begin
   fLevel = 100 * toint(flPressure)

   tmp_fl_lev = gfsFile->TMP_P0_L100_GLL0({fLevel}, :, :)

   tmp_fl_lev = tmp_fl_lev - 273.0

   cld_fl_lev = gfsFile->CLWMR_P0_L100_GLL0({fLevel}, :, :)
   cld_fl_lev = 1290.0*cld_fl_lev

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

   icing = onedtond(ice, dimsizes(tmp_fl_lev)); return to the original array

  ;print("icing min = " + min(icing) + ", max = " + max(icing))

   copy_VarCoords(tmp_fl_lev, icing)
   transform_coords(icing)

   delete([/fLevel, tmp_fl_lev, cld_fl_lev, T1D, CL1D, i1, i11, i2, i3, i4, i5, ice/])

   return icing
end

;-----------------------------------------------------------------------------------------
;Compute FOG
undef("get_fog")
function get_fog(gfsFile:file)
local t850, t2m, rh2m, uu850, vv850, w850, B, td2m, fsi
begin
   t850 = gfsFile->TMP_P0_L100_GLL0({85000}, :, :)
   t850=t850-273.0 ; convert to celsius

   t2m = gfsFile->TMP_P0_L100_GLL0({100000}, :, :)
   t2m=t2m-273.0   ; convert to Celsius

   rh2m = gfsFile->RH_P0_L100_GLL0({100000}, :, :)

   uu850 = gfsFile->UGRD_P0_L100_GLL0({85000}, :, :)
   vv850 = gfsFile->VGRD_P0_L100_GLL0({85000}, :, :)

   w850 = sqrt(uu850^2+vv850^2)

   B = (log(rh2m/100.0) + ((17.27 * t2m) / (237.3 + t2m))) / 17.27

   td2m= (237.3 * B) / (1.0 - B)

   fsi=  4 * t2m - 2.0 * (td2m+t850) + (w850*1.94)
   nfsi = (55.0 - fsi)/24.0
   nfsi@_FillValue = -1.0e20

   nfsi = where(nfsi .lt. 0.0, 0.0, nfsi)
   nfsi = where(nfsi .gt. 10.0, 10.0, nfsi)
  ;Sometimes, fog generates NaNs, which cause NCL failed produce image.
  ;Found and fixed by Rick Brownrigg, 06/17/2016
   nfsi = where(isnan_ieee(nfsi), nfsi@_FillValue, nfsi)

   copy_VarCoords(t850, nfsi)

   transform_coords(nfsi)

   delete([/t850, t2m, rh2m, uu850, vv850, w850, B, td2m, fsi/])

   return nfsi
end

;-----------------------------------------------------------------------------------------
undef("get_icing")
function get_icing(gfsFile:file)
local icing_pressure, nlev, nlat, nlon, sl_icing, nds
begin
   icing_pressure = (/"1000", "850", "700", "500", "400", "300"/)
   nlev = dimsizes(icing_pressure)

   sl_icing = get_icing_at(gfsFile, icing_pressure(0))
   nds = dimsizes(sl_icing)
   nlat = nds(0)
   nlon = nds(1)

   icing = new((/nlev, nlat, nlon/), float)
   icing(0, :, :) = sl_icing

   do n = 1, nlev - 1
      icing(n, :, :) = get_icing_at(gfsFile, icing_pressure(0))
   end do

   delete([/icing_pressure, nlev, nlat, nlon, sl_icing, nds/])

   return icing
end

;-----------------------------------------------------------------------------------------
;http://glossary.ametsoc.org/wiki/Gradient_richardson_number
;Bulk Richardson Number: Ri = (g/theta) (partial theta/partial z)
;                           / sqrt((partial u / partial z)**2 + (partial v / partial z)**2)
;-----------------------------------------------------------------------------------------
undef("get_turbulence")
function get_turbulence(gfsFile:file)
local lat, lon, alpha, flPressureList_str, flPressureList_n, \
      flTopPressureList_n, flPressureList_n, flBotPressureList_n, \
      RI, RI_top, RI_bot, dif_uu_top, dif_uu_bot, dif_vv_top, dif_vv_bot, \
      uu_top, uu_int, uu_bot, vv_top, vv_int, vv_bot, \
      dif_theta_top, dif_theta_bot, theta_top, theta_int, theta_bot, \
      fTopPressure, fIntPressure, fBotPressure, \
      hgt_top, hgt_int, hgt_bot, dif_z_top, dif_z_bot, \
      t_top, t_int, t_bot
begin
   lat = gfsFile->lat_0
   lon = gfsFile->lon_0

   alpha= 2.0/7.0

  ;corresponding FL:         FL0   FL40  FL100  FL140  FL180  FL240  FL300  FL340  FL390  FL450  FL530
   flPressureList_str = (/"1000", "850", "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
   flPressureList_n =   (/ 97500, 85000, 70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)

  ;top alt in ft:        2000   7000   12000  16000  21000  27000  32000  36500  42000  49000  57000
  ;int (FL) alt in ft:     +0   4000   10000  14000  18000  24000  30000  34000  39000  45000  53000
  ;bot alt in ft:           0   2000    7000  12000  16000  21000  27000  32000  36500  42000  49000

   flTopPressureList_n=(/ 92500, 75000,  65000, 55000, 45000, 35000, 25000, 20000, 15000, 10000,  7000/)
   flPressureList_n=   (/ 97500, 85000,  70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)
   flBotPressureList_n=(/100000, 92500,  75000, 65000, 55000, 45000, 35000, 30000, 25000, 20000, 15000/)

   nlev = dimsizes(flPressureList_str)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)
   
   rn = new((/nlev, nlat, nlon/), float)

   do idx = 0, nlev - 1
   fTopPressure=flTopPressureList_n(idx)
   fIntPressure=flPressureList_n(idx)
   fBotPressure=flBotPressureList_n(idx)

   hgt_top = gfsFile->HGT_P0_L100_GLL0({fTopPressure},:,:)
   hgt_int = gfsFile->HGT_P0_L100_GLL0({fIntPressure},:,:)
   hgt_bot = gfsFile->HGT_P0_L100_GLL0({fBotPressure},:,:)

   dif_z_top = hgt_top - hgt_int
   dif_z_bot = hgt_int - hgt_bot

   t_top = gfsFile->TMP_P0_L100_GLL0({fTopPressure},:,:)
   t_int = gfsFile->TMP_P0_L100_GLL0({fIntPressure},:,:)
   t_bot = gfsFile->TMP_P0_L100_GLL0({fBotPressure},:,:)

   theta_top = t_top * ((100000./fTopPressure)^alpha)
   theta_int = t_int * ((100000./fIntPressure)^alpha)
   theta_bot = t_bot * ((100000./fBotPressure)^alpha)

   uu_top = gfsFile->UGRD_P0_L100_GLL0({fTopPressure},:,:)
   vv_top = gfsFile->VGRD_P0_L100_GLL0({fTopPressure},:,:)
   uu_int = gfsFile->UGRD_P0_L100_GLL0({fIntPressure},:,:)
   vv_int = gfsFile->VGRD_P0_L100_GLL0({fIntPressure},:,:)
   uu_bot = gfsFile->UGRD_P0_L100_GLL0({fBotPressure},:,:)
   vv_bot = gfsFile->VGRD_P0_L100_GLL0({fBotPressure},:,:)

   avg_theta_top= (theta_top + theta_int)/ 2.
   avg_theta_bot= (theta_int + theta_bot)/ 2.
   dif_theta_top=   theta_top  - theta_int
   dif_theta_bot=   theta_int -  theta_bot

   dif_uu_top =  uu_top  - uu_int
   dif_uu_bot =  uu_int  - uu_bot
   dif_vv_top =  vv_top  - vv_int
   dif_vv_bot =  vv_int  - vv_bot

  ;wh;dif_theta_top = where(dif_theta_top.eq.0, 10^-6,dif_theta_top)
  ;wh;dif_theta_bot = where(dif_theta_bot.eq.0, 10^-6,dif_theta_bot)
   dif_uu_top = where(dif_uu_top.eq.0, 10^-6,dif_uu_top)
   dif_uu_bot = where(dif_uu_bot.eq.0, 10^-6,dif_uu_bot)
   dif_vv_top = where(dif_vv_top.eq.0, 10^-6,dif_vv_top)
   dif_vv_bot = where(dif_vv_bot.eq.0, 10^-6,dif_vv_bot)

   RI_top = (9.89616 * dif_z_top * dif_theta_top )/ (avg_theta_top * (dif_uu_top^2 + dif_vv_top^2))
   RI_bot = (9.89616 * dif_z_bot * dif_theta_bot )/ (avg_theta_bot * (dif_uu_bot^2 + dif_vv_bot^2))
  ;RI_top@_FillValue = -9999.
  ;RI_bot@_FillValue = -9999.

   RI_top = where(RI_top .lt. 0.1, 0.1, RI_top) ;wh
   RI_bot = where(RI_bot .lt. 0.1, 0.1, RI_bot) ;wh

   RI = (1/RI_top) + (1/RI_bot)
  ;RI = RI_top + RI_bot
  ;RI = where(RI.gt.0.01, RI, RI@_FillValue) ;wh
   RI = where(RI.gt.0.01, RI, 0.0095)

   rn(idx, :, :) = RI
   end do

   rn!0="lev"
   rn!1="lat"
   rn!2="lon"
   rn&lev = flBotPressureList_n
   rn&lat = lat
   rn&lon = lon
   rn@_FillValue = -1.0e20

   transform_coords(rn)

   delete([/lat, lon, alpha, nlev, nlat, nlon, flPressureList_str, flPressureList_n, \
            flTopPressureList_n, flPressureList_n, flBotPressureList_n/])

   delete([/RI, RI_top, RI_bot, dif_uu_top, dif_uu_bot, dif_vv_top, dif_vv_bot, \
            uu_top, uu_int, uu_bot, vv_top, vv_int, vv_bot, \
            dif_theta_top, dif_theta_bot, theta_top, theta_int, theta_bot, \
            fTopPressure, fIntPressure, fBotPressure, \
            hgt_top, hgt_int, hgt_bot, dif_z_top, dif_z_bot, \
            t_top, t_int, t_bot/])

   return rn
end

;--------------------------------------------------------------------
undef("get_u")
function get_u(gfsFile:file)
local lat, lon, plev, pstr, flp, cstr, idx, u
begin
   lon =  gfsFile->lon_0
   lat =  gfsFile->lat_0

   plev = gfsFile->lv_ISBL0
   pstr = tostring(toint(plev))

  ;print("pstr = " + pstr)

   flp = 100 * get_fp_list()

   nlev = dimsizes(flp)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)
   
   var = new((/nlev, nlat, nlon/), float)
   u = gfsFile->UGRD_P0_L100_GLL0

   do n = 0, nlev - 1
      cstr = tostring(flp(n))
      idx = get1Dindex(pstr, cstr)
     ;print("flp = " + flp + ", cstr = " + cstr + ", idx = " + idx)
      var(n, :, :) = u(idx, :, :)
   end do

   var!0="lev"
   var!1="lat"
   var!2="lon"
   var&lev = flp
   var&lat = lat
   var&lon = lon

   delete([/lat, lon, plev, pstr, flp, cstr, idx, u/])

   transform_coords(var)

   return var
end

;--------------------------------------------------------------------
undef("get_v")
function get_v(gfsFile:file)
local lat, lon, plev, pstr, flp, cstr, idx, v
begin
   lon =  gfsFile->lon_0
   lat =  gfsFile->lat_0

   plev = gfsFile->lv_ISBL0
   pstr = tostring(toint(plev))

   flp = 100 * get_fp_list()

   nlev = dimsizes(flp)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)
   
   var = new((/nlev, nlat, nlon/), float)
   v = gfsFile->VGRD_P0_L100_GLL0

   do n = 0, nlev - 1
      cstr = tostring(flp(n))
      idx = get1Dindex(pstr, cstr)
      var(n, :, :) = v(idx, :, :)
   end do

   var!0="lev"
   var!1="lat"
   var!2="lon"
   var&lev = flp
   var&lat = lat
   var&lon = lon

   delete([/lat, lon, plev, pstr, flp, cstr, idx, v/])

   transform_coords(var)

   return var
end

;--------------------------------------------------------------------
undef("get_t")
function get_t(gfsFile:file)
local lat, lon, plev, pstr, flp, cstr, idx, t
begin
   lon =  gfsFile->lon_0
   lat =  gfsFile->lat_0

   plev = gfsFile->lv_ISBL0
   pstr = tostring(toint(plev))

   flp = 100 * get_fp_list()

   nlev = dimsizes(flp)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)
   
   var = new((/nlev, nlat, nlon/), float)
   t = gfsFile->TMP_P0_L100_GLL0

   do n = 0, nlev - 1
      cstr = tostring(flp(n))
      idx = get1Dindex(pstr, cstr)
      var(n, :, :) = t(idx, :, :)
   end do

   var!0="lev"
   var!1="lat"
   var!2="lon"
   var&lev = flp
   var&lat = lat
   var&lon = lon

   delete([/lat, lon, plev, pstr, flp, cstr, idx, t/])

   transform_coords(var)

   return var
end

;--------------------------------------------------------------------
undef("get_h")
function get_h(gfsFile:file)
local lat, lon, plev, pstr, flp, cstr, idx, h
begin
   lon =  gfsFile->lon_0
   lat =  gfsFile->lat_0

   plev = gfsFile->lv_ISBL0
   pstr = tostring(toint(plev))

   flp = 100 * get_fp_list()

   nlev = dimsizes(flp)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)
   
   var = new((/nlev, nlat, nlon/), float)
   h = gfsFile->HGT_P0_L100_GLL0

   do n = 0, nlev - 1
      cstr = tostring(flp(n))
      idx = get1Dindex(pstr, cstr)
      var(n, :, :) = h(idx, :, :)
   end do

   var!0="lev"
   var!1="lat"
   var!2="lon"
   var&lev = flp
   var&lat = lat
   var&lon = lon

   delete([/lat, lon, plev, pstr, flp, cstr, idx, h/])

   transform_coords(var)

   return var
end

;--------------------------------------------------------------------
undef("get_HSF4wind_from_UV")
function get_HSF4wind_from_UV(u, v, lon, lat)
local flp, mlat, mlon, nlev, nlat, nlon, w, pi, deg2arc, s, Dref
begin
   flp = 100 * get_fp_list()
   nlev = dimsizes(flp)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)

   mlon = 10
   mlat = 10

   w = sqrt(u^2 + v^2)

   s_f = new((/nlev,nlat,nlon/), float)
  ;EXT_LIB::calculate_structure_function(nlon, nlat, nlev, mlon, mlat, u, s_f)
  ;EXT_LIB::calculate_structure_function(nlon, nlat, nlev, mlon, mlat, v, s_f)
   EXT_LIB::calculate_structure_function(nlon, nlat, nlev, mlon, mlat, w, s_f)

   pi = 3.1416
   deg2arc = pi/180.0
   s = mlat * 6378.0 * 1000.0 * sin(deg2arc*(lat(2) - lat(1)))
   Dref = get_Dll(s)
  ;print("Dref = " + Dref + ", s = " + s)

  ;fac = 0.45e6
   fac = 0.5e6
   Dref = fac * abs(Dref)

  ;powidx = 2.0/3.0
  ;Let us say: D(s) = 2 * edr^powidx * Dref^powidx
  ;then edr = (D/2)^1.5 / Dref

   s_f = (0.5*s_f)^1.5 / Dref

   delete([/flp, mlat, mlon, nlev, nlat, nlon, w, pi, deg2arc, s, Dref/])

   return s_f
end

;-------------------------------------------------------------------------------------------
undef("get_flipped_RH")
function get_flipped_RH(f:file)
local rh_0
begin
   rh_0 = f->RH_P0_L100_GLL0
   rh = lonFlip(rh_0(:,::-1,:))

   delete(rh_0)
   return rh
end

;-------------------------------------------------------------------------------------------
; Horizontal Structure Function 4 rh:
;
;       S(x,y) = SIGMA SIGMA (u(x, y) - u(x+i, y+j))^2
;
;-------------------------------------------------------------------------------------------
undef("get_HSF4rh_with_RH")
function get_HSF4rh_with_RH(rh, lon, lat)
local nlev, nlat, nlon, pi, deg2arc, s, Dref, powidx, s_f, s_f_vals
begin
   flp = 100 * get_fp_list()

   nlev = dimsizes(flp)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)

   mlon = 15
   mlat = 15

   s_f = new((/nlev,nlat,nlon/), float)

   EXT_LIB::calculate_structure_function(nlon, nlat, nlev, mlon, mlat, rh, s_f)

   pi = 3.1416
   deg2arc = pi/180.0
   s = mlat * 6378.0 * 1000.0 * sin(deg2arc*(lat(2) - lat(1)))
   Dref = get_Dll(s)

  ;fac = 2.0e7
   fac = 2.25e7
   Dref = fac * abs(Dref)
   powidx = 2.0/3.0
  ;Let us say: D(s) = 2 * edr^powidx * Dref^powidx
  ;then edr = (D/2)^1.5 / Dref

   s_f = (0.5*s_f)^1.5 / Dref

   delete([/nlev, nlat, nlon, pi, deg2arc, s, Dref, powidx/])

   return s_f
end

;-------------------------------------------------------------------------------------------
; Vertical Structure Function for Wind:
;
;	S(z) = SUM (u(z) - u(z+k))^2
;
;-------------------------------------------------------------------------------------------
undef("get_VSF4wind_from_uv")
function get_VSF4wind_from_uv(u, v, lon, lat, lev)
local nlev, nlat, nlon, mlev, s, fac, w, s_f, s_f_vals
begin
   nlev = dimsizes(lev)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)

   mlev = 6

   w = sqrt(u^2 + v^2)

   s_f = new((/nlev,nlat,nlon/), float)

  ;EXT_LIB::calculate_vsf(nlon, nlat, nlev, mlev, u, s_f)
  ;EXT_LIB::calculate_vsf(nlon, nlat, nlev, mlev, v, s_f)
   EXT_LIB::calculate_vsf(nlon, nlat, nlev, mlev, w, s_f)

   s = 22500.0

  ;powidx = 2.0/3.0
  ;Let us say: D(s) = (10./3.) * edr^powidx * s^powidx
  ;then edr = (0.3*D)^1.5 / s

   s_f = (0.3*s_f)^1.5 / s

   s_f_vals = (/0.001, 0.02, 0.1, 0.2, 0.4, 0.8/)
  ;fac = 10.0
  ;fac = 8.75
   fac = 7.5
   s_f_vals = fac * s_f_vals

   scl = get_scaled_variable(s_f_vals, lon, lat, lev, s_f)

   pstr = tostring(toint(lev))
   var = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/nlev, nlat, nlon, mlev, s, fac, w, pstr, scl, s_f, s_f_vals/])

   return var
end

;-------------------------------------------------------------------------------------------
; Vertical Structure Function for rh:
;
;	S(z) = SUM (u(z) - u(z+k))^2
;
;-------------------------------------------------------------------------------------------
undef("get_VSF4rh_from_RH")
function get_VSF4rh_from_RH(rh, lon, lat, lev)
local nlev, nlat, nlon, mlev, s, fac, s_f, s_f_vals
begin
   nlev = dimsizes(lev)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)

   mlev = 6

   s_f = new((/nlev,nlat,nlon/), float)

   EXT_LIB::calculate_vsf(nlon, nlat, nlev, mlev, rh, s_f)

   s = 5.0e6

  ;powidx = 2.0/3.0
  ;Let us say: D(s) = (10./3.) * edr^powidx * s^powidx
  ;then edr = (0.3*D)^1.5 / s

   s_f = (0.3*s_f)^1.5 / s

   s_f_vals = (/0.001, 0.3, 0.4, 0.5, 0.65, 0.8/)
   fac = 1.0
   s_f_vals = fac * s_f_vals

   scl = get_scaled_variable(s_f_vals, lon, lat, lev, s_f)

   pstr = tostring(toint(lev))
   var = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/nlev, nlat, nlon, mlev, s, fac, scl, pstr, s_f, s_f_vals/])

   return var
end

;--------------------------------------------------------------------
undef("create_gtg_indices")
procedure create_gtg_indices(nc_file:file, gfsFile:file, \
                             itime:integer, opt:logical)
begin
   flp = 100 * get_fp_list()

   lat_0 = gfsFile->lat_0
   lon_0 = gfsFile->lon_0
   plev   = gfsFile->lv_ISBL0

   pstr = tostring(toint(plev))

   lat = lat_0(::-1)
   lon = lonFlip(lon_0)
   lon = where(lon .ge.180.0, lon - 360.0, lon)

  ;print(lat)
  ;print(lon)
  ;print(lev)

   prs = tofloat(plev)
   nlon = dimsizes(lon)
   nlat = dimsizes(lat)
   nlev = dimsizes(plev)

   hgt = gfsFile->HGT_P0_L100_GLL0
   tmp = gfsFile->TMP_P0_L100_GLL0
   uu = gfsFile->UGRD_P0_L100_GLL0
   vv = gfsFile->VGRD_P0_L100_GLL0

  ;initial_time = uu@initial_time
  ;mmddyyyyhh = str_split(initial_time, "/ (:)")

  ;print("mmddyyyyhh = " + mmddyyyyhh)

   h = lonFlip(hgt(:,::-1,:))
   t = lonFlip(tmp(:,::-1,:))
   u = lonFlip(uu(:,::-1,:))
   v = lonFlip(vv(:,::-1,:))

   rh = get_flipped_RH(gfsFile)
   rh_fl = get_var_at_flight_level(rh, pstr, lat, lon)

   print("Write u")

  ;u
   u_fl = get_var_at_flight_level(u, pstr, lat, lon)
   nc_file->u(itime,:,:,:) = (/u_fl/)

   print("Write v")

  ;v
   v_fl = get_var_at_flight_level(v, pstr, lat, lon)
   nc_file->v(itime,:,:,:) = (/v_fl/)

   print("Write t")

  ;t
   var = get_var_at_flight_level(t, pstr, lat, lon)
   nc_file->t(itime,:,:,:) = (/var/)

   print("Write h")

  ;h
   var := get_var_at_flight_level(h, pstr, lat, lon)
   nc_file->h(itime,:,:,:) = (/var/)

;--------------------------------------------------------------------
   print("Write DTF")
  ;DTF
   dtf = new((/nlev, nlat, nlon/), float)
   EXT_LIB::calculate_dtf(nlon, nlat, nlev, h, t, u, v, prs, dtf)
   nc_file->DTF(itime,:,:,:) = (/dtf/)
   scld_dtf =get_scaled_dtf(dtf, lon, lat, plev)
   delete(dtf)

;--------------------------------------------------------------------
  ;print("Write Frontogenesis")
  ;Frontogenesis
  ;fgf = get_FrontogenesisFunction(gfsFile)
  ;nc_file->Frontogenesis(itime,:,:,:) = (/fgf/)
  ;scld_fgf =get_scaled_fgf(fgf, lon, lat, plev)
  ;delete(fgf)

;--------------------------------------------------------------------
   print("Write Brown Index")
  ;Brown Index
   sv2 = new((/nlev,nlat,nlon/), float)
   dsh = new((/nlev,nlat,nlon/), float)
   dst = new((/nlev,nlat,nlon/), float)
   abv = new((/nlev,nlat,nlon/), float)
   EXT_LIB::calculate_vertical_wind_shear(nlon, nlat, nlev, h, u, v, sv2)
   EXT_LIB::calculate_shearing_deformation(nlon, nlat, nlev, u, v, lon, lat, dsh)
   EXT_LIB::calculate_stretching_deformation(nlon, nlat, nlev, u, v, lon, lat, dst)
  ;EXT_LIB::calculate_absolute_vorticity(nlon, nlat, nlev, u, v, lon, lat, abv)
   EXT_LIB::calculate_vorticity(nlon, nlat, nlev, u, v, lon, lat, abv)
   phi = sqrt(abv^2 + dsh^2 + dst^2)
   fac = 8.75e6/24.0
   bi = fac * phi * sqrt(sv2)
   var = get_var_at_flight_level(bi, pstr, lat, lon)
   nc_file->BrownIndex(itime,:,:,:) = (/var/)
   scld_bi = get_scaled_bi(bi, lon, lat, plev)
   delete([/abv, fac, phi, bi, var/])

;--------------------------------------------------------------------
   print("Write Ellrod Index")

  ;Ellrod Index
  ;sv2 = new((/nlev,nlat,nlon/), float)
  ;dsh = new((/nlev,nlat,nlon/), float)
  ;dst = new((/nlev,nlat,nlon/), float)
   div = new((/nlev,nlat,nlon/), float)

  ;EXT_LIB::calculate_vertical_wind_shear(nlon, nlat, nlev, h, u, v, sv2)
  ;EXT_LIB::calculate_shearing_deformation(nlon, nlat, nlev, u, v, lon, lat, dsh)
  ;EXT_LIB::calculate_stretching_deformation(nlon, nlat, nlev, u, v, lon, lat, dst)
   def = sqrt(dsh^2 + dst^2)
   ei1 = sqrt(sv2) * def
  ;EXT_LIB::calculate_divergence(nlon, nlat, nlev, u, v, lon, lat, div)
  ;ei2 = sqrt(sv2) * (def - div)
   var = get_var_at_flight_level(ei1, pstr, lat, lon)
   nc_file->EllrodIndex(itime,:,:,:) = (/var/)
   scld_ei = get_scaled_ei(ei1, lon, lat, plev)
   delete([/div, def, ei1/])

;--------------------------------------------------------------------
   print("Write Richardson Number")

  ;Richardson Number
   RiOri = new((/nlev,nlat,nlon/), float)
   EXT_LIB::calculate_richardsonnumber(nlon, nlat, nlev, h, t, u, v, prs, RiOri)
   ri = -RiOri
   var = get_var_at_flight_level(ri, pstr, lat, lon)
   nc_file->RichardsonNumber(itime,:,:,:) = (/var/)
   scld_ri = get_scaled_RichardsonNumber(ri, lon, lat, plev)
   delete([/ri, var/])

;--------------------------------------------------------------------
   print("Write NCSU1")

  ;North Coralina State University scheme 1
   RiCritic = 1.0e-5
   RiOri = where(RiOri .lt. RiCritic, RiCritic, RiOri)

   RiCritic = 0.1e3
   RiOri = where(RiOri .gt. RiCritic, RiCritic, RiOri)

   gFlow = new((/nlev,nlat,nlon/), float)
  ;--------------------------------------------------------------------------------------------
  ; Units: 1/s^3
  ;
  ; This is for calculate NCSU1 (North Coralina State University index).
  ; The gradient flow is:
  ;     gradientFlow = u * (p u / p x) + v * ( p v/ p y)
  ;--------------------------------------------------------------------------------------------
   EXT_LIB::calculate_gradient_flow(nlon, nlat, nlev, u, v, lon, lat, gFlow)
   gFlow = where(gFlow .lt. 0.0, 0.0, gFlow)

  ;print("RiOri min = " + min(RiOri) + ", RiOri max = " + max(RiOri))
  ;print("gFlow min = " + min(gFlow) + ", gFlow max = " + max(gFlow))

   vor = new((/nlev,nlat,nlon/), float)
   EXT_LIB::calculate_vorticity(nlon, nlat, nlev, u, v, lon, lat, vor)
   ncsu1 = gFlow * abs(vor) / RiOri
   var = get_var_at_flight_level(ncsu1, pstr, lat, lon)
   nc_file->NCSU1(itime,:,:,:) = (/var/)
   scld_ncsu1 = get_scaled_ncsu1(ncsu1, lon, lat, plev)

   delete([/RiOri, gFlow, vor, ncsu1, var/])

;--------------------------------------------------------------------
   print("Write UBF")

  ;Un-Balanced Flow
   del_h = new((/nlev,nlat,nlon/), float)
   EXT_LIB::calculate_del_phi(nlon, nlat, nlev, h, lon, lat, del_h)

   jacobian = new((/nlev,nlat,nlon/), float)
   EXT_LIB::calculate_jacobian(nlon, nlat, nlev, u, v, lon, lat, jacobian)

   c_t = new((/nlev,nlat,nlon/), float)
   EXT_LIB::calculate_coriolis_term(nlon, nlat, nlev, u, v, lon, lat, c_t)

  ;del_hCritic = 0.1e3
  ;del_h = where(del_h .gt. del_hCritic, del_hCritic, del_h)

   ubf = jacobian + c_t - del_h

  ;print("del_h min = " + min(del_h) + ", del_h max = " + max(del_h))
  ;print("jacobian min = " + min(jacobian) + ", jacobian max = " + max(jacobian))
  ;print("c_t min = " + min(c_t) + ", c_t max = " + max(c_t))
  ;print("ubf min = " + min(ubf) + ", ubf max = " + max(ubf))

   var = get_var_at_flight_level(ubf, pstr, lat, lon)
   nc_file->UBF(itime,:,:,:) = (/var/)
   scld_ubf = get_scaled_ubf(ubf, lon, lat, plev)
   delete([/del_h, c_t, jacobian, var/])

;--------------------------------------------------------------------
   print("Write CCAT")

  ;Clarks' Clear Air Turbulence
   vgt  = new((/nlev,nlat,nlon/), float)
   ccat = new((/nlev,nlat,nlon/), float)

   EXT_LIB::calculate_vertical_gradient(nlon, nlat, nlev, t, h, vgt)
  ;print("min(vgt) = " + min(vgt) + ", max(vgt) = " + max(vgt))
   vgt = abs(vgt)
   EXT_LIB::calculate_ccat(nlon, nlat, nlev, u, v, t, vgt, lon, lat, ccat)

   var = get_var_at_flight_level(ccat, pstr, lat, lon)
   nc_file->CCAT(itime,:,:,:) = (/var/)
   scld_ccat = get_scaled_ccat(ccat, lon, lat, plev)

   delete([/vgt, ccat, var/])

;--------------------------------------------------------------------
   print("Write EDR")

  ;Eddy Dissiation Rate
   hsf4wd = get_HSF4wind_from_UV(u_fl, v_fl, lon, lat)
   hsf4rh = get_HSF4rh_with_RH(rh_fl, lon, lat)
   edr = 0.5*(hsf4rh + hsf4wd)
   nc_file->EDR(itime,:,:,:) = (/edr/)
   scld_hsf4wd = get_scaled_HSF4wd(hsf4wd, lon, lat, tofloat(flp))
   scld_hsf4rh = get_scaled_HSF4rh(hsf4rh, lon, lat, tofloat(flp))
   scld_edr = 0.5*(scld_hsf4rh + scld_hsf4wd)

   copy_VarCoords(scld_ccat, scld_edr)

   delete([/hsf4wd, hsf4rh, edr, scld_hsf4rh, scld_hsf4wd/])

;--------------------------------------------------------------------
   print("Write SIGW")

  ;Eddy Dissiation Rate of vertical direction
   vsf4wd = get_VSF4wind_from_uv(u, v, lon, lat, plev)
   vsf4rh = get_VSF4rh_from_RH(rh, lon, lat, plev)
   sigw = 0.5*(vsf4rh + vsf4wd)
   nc_file->SIGW(itime,:,:,:) = (/sigw/)
   scld_vsf4wd = get_scaled_VSF4wd(vsf4wd, lon, lat, tofloat(flp))
   scld_vsf4rh = get_scaled_VSF4rh(vsf4rh, lon, lat, tofloat(flp))
   scld_sigw = 0.5*(scld_vsf4rh + scld_vsf4wd)

   delete([/vsf4wd, vsf4rh, sigw, scld_vsf4rh, scld_vsf4wd/])

   copy_VarCoords(scld_ccat, scld_sigw)

;--------------------------------------------------------------------
   print("Write GTG")

  ;GTG
   dtf_wgt   = 1.75	;Weight of Diagnostic TKE Function 
  ;fgf_wgt   = 1.75     ;Weight of Frontogenesis Function
   ei_wgt    = 0.75     ;Weight of Ellrod Index
   bi_wgt    = 1.00     ;Weight of Brown Index
   ubf_wgt   = 1.25     ;Weight of Un-Balanced Flow
   ncsu1_wgt = 1.00     ;Weight of North Carolina State University scheme 1
   ccat_wgt  = 1.00     ;Weight of Clark's CAT (Clear-Air Turbulence)
   edr_wgt   = 1.00     ;Weight of EDR (Eddy Dissipition Rate)
   sigw_wgt  = 1.00     ;Weight of SIGW (Eddy Dissipition Rate in vertical direction)

   gtg_weight = dtf_wgt + ei_wgt + bi_wgt + ubf_wgt + ncsu1_wgt \
              + ccat_wgt + edr_wgt + sigw_wgt

  ;printVarSummary(scld_dtf)
  ;printVarSummary(scld_fgf)
  ;printVarSummary(scld_ei)
  ;printVarSummary(scld_bi)
  ;printVarSummary(scld_ubf)
  ;printVarSummary(scld_ncsu1)
  ;printVarSummary(scld_ccat)
  ;printVarSummary(scld_edr)
  ;printVarSummary(scld_sigw)

   gtg_total  = dtf_wgt*scld_dtf + ei_wgt*scld_ei \
              + bi_wgt*scld_bi + ubf_wgt*scld_ubf \
              + ncsu1_wgt*scld_ncsu1 + ccat_wgt*scld_ccat \
              + edr_wgt*scld_edr + sigw_wgt*scld_sigw
   gtg = gtg_total / gtg_weight

   nc_file->GTG(itime,:,:,:) = (/gtg/)

   print("Finished Write GTG")

   delete([/scld_dtf, scld_ei, scld_bi, scld_ubf, scld_ncsu1, \
            scld_ccat, scld_edr, scld_sigw, gtg, \
            gtg_total, gtg/])
   delete([/hgt, tmp, uu, vv, prs, lon, lat, plev/])
   delete([/h, t, u, v, rh, u_fl, v_fl, rh_fl/])
end

;--------------------------------------------------------------------
undef("put_gfs2netcdf")
procedure put_gfs2netcdf(opt:logical)
local nof, var, nc_file, gfsFile
begin
   print("Processing file: " + opt@curr_flnm)

   if(opt@fcHour .gt. 0) then
      preFile = addfile(opt@prev_flnm, "r")
   end if

   gfsFile = addfile(opt@curr_flnm, "r")

  ;read slp
   var = gfsFile->PRMSL_P0_L101_GLL0

   forecast_time = toint(var@forecast_time)
  ;Get initial time:
   initial_time = var@initial_time
   mdyHM = toint(str_split(initial_time, "/ (:)"))

  ;print("mdyHM = " + mdyHM)

  ;(0)     mdyHM = 06
  ;(1)     mdyHM = 14
  ;(2)     mdyHM = 2016
  ;(3)     mdyHM = 12
  ;(4)     mdyHM = 00

  ;Define netcdf filename
   nc_flnm = opt@data_dir + "/gfs." \
           + sprinti("%4.4d", mdyHM(2)) \
           + sprinti("%2.2d", mdyHM(0)) \
           + sprinti("%2.2d", mdyHM(1)) \
           + sprinti("%2.2d", mdyHM(3)) + ".nc"
   print("nc_flnm: " + nc_flnm)

  ;Use advanced file structure
   setfileoption("nc", "FileStructure", "Advanced")
  ;Create NetCDF4 format:
   setfileoption("nc", "Format", "NetCDF4")
  ;setfileoption("nc", "Format", "NetCDF4Classic")
   setfileoption("nc", "CompressionLevel", 2)

   opt@nc_flnm = nc_flnm
   nc_file = addfile(opt@nc_flnm, "w")
  ;printVarSummary(nc_file)

   if(forecast_time .ne. opt@fcHour) then
      print("opt@fcHour = " + opt@fcHour + " is not the same as: ")
      print("forecast_time = " + forecast_time)
   end if

   setfileoption(nc_file,"DefineMode",False)

  ;get number of forecast
  ;nof = nc_file->nof
   nof = forecast_time / opt@fcst_interval

   print("nof = " + nof)

   print("Write time:" + opt@fcHour)

  ;Write time:
   nc_file->time(nof) = (/opt@fcHour/)

   print("Write slp")

  ;convert slp
  ;input units Pa (pascals), convert to millibars
   var = 0.01 * var

   transform_coords(var)

   nc_file->slp(nof,:,:) = (/var/)

   print("Write precip")

  ;convert precip
   if(opt@fcHour .gt. 0) then
      if(opt@fcHour .gt. 6) then
         var = gfsFile->APCP_P8_L1_GLL0_acc6h
      else
         var = gfsFile->APCP_P8_L1_GLL0_acc
      end if

     ;printVarSummary(var)
      transform_coords(var)

     ;Original precipitation has units kg/m-2. convert it inches:
      factor = 0.0393701
      var = factor * var
   else
      var = 0.0
   end if
   nc_file->precip(nof,:,:) = (/var/)

   print("Write convec_precip")

  ;convert convec_precip
   if(opt@fcHour .gt. 0) then
      if(opt@fcHour .gt. 6) then
         var = gfsFile->ACPCP_P8_L1_GLL0_acc6h
      else
         var = gfsFile->ACPCP_P8_L1_GLL0_acc
      end if

     ;printVarSummary(var)
      transform_coords(var)

     ;Original precipitation has units kg/m-2. convert it inches:
      factor = 0.0393701
      var = factor * var
   else
      var = 0.0
   end if
   nc_file->convec_precip(nof,:,:) = (/var/)

   print("Write fog")

  ;fog
   var := get_fog(gfsFile)
   nc_file->fog(nof,:,:) = (/var/)

   print("Write icing")

  ;icing
   var := get_icing(gfsFile)
   nc_file->icing(nof,:,:,:) = (/var/)

   print("Write turbulence")

  ;turbulence
   var := get_turbulence(gfsFile)
   nc_file->turbulence(nof,:,:,:) = (/var/)

   create_gtg_indices(nc_file, gfsFile, nof, opt)

   print("update nof")

  ;update number of forecast
   nof = nof + 1
   nc_file->nof = (/nof/)

   print("Done writing to: " + opt@nc_flnm)

   delete([/nof, var, nc_file, gfsFile/])
end


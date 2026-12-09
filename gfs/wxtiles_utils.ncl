;-----------------------------------------------------------------------------------------
undef("get_fp_list")
function get_fp_list()
begin
   pressure_list  = (/1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100/)
  ;height_list    = (/   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530/)
   return pressure_list
end

;-----------------------------------------------------------------------------------------
undef("get_fh_list")
function get_fh_list()
begin
  ;pressure_list  = (/1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100/)
   height_list    = (/   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530/)
   return height_list
end

;-----------------------------------------------------------------------------------------
undef("get_icing_pressure")
function get_icing_pressure()
begin
   icing_pressure = (/1000, 850, 700, 600, 500, 400/)
  ;icing_height   = (/   0,  40, 100, 140, 180, 240/)

   return icing_pressure
end

;-----------------------------------------------------------------------------------------
undef("get_icing_height")
function get_icing_height()
begin
  ;icing_pressure = (/1000, 850, 700, 600, 500, 400/)
   icing_height   = (/   0,  40, 100, 140, 180, 240/)

   return icing_height
end

;-----------------------------------------------------------------------------------------
undef("get_flight_level")
function get_flight_level(flPressure:string)
local idx
begin
  ;flightLevel =     (/"0",  "40", "100", "140", "180", "240", "300", "340", "390", "450", "530"/)
   flList_str  =  (/"1000", "850", "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
  ;flList_n    = (/ 100000, 85000, 70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)

   idx = get1Dindex(flList_str, flPressure)

   fLevel = 100 * toint(flList_str(idx))

   return fLevel
end

;-----------------------------------------------------------------------------------------
undef("get_flight_height")
function get_flight_height(flPressure:string)
local idx
begin
   flight_hgt =     (/"0",  "40", "100", "140", "180", "240", "300", "340", "390", "450", "530"/)
   flList_str =  (/"1000", "850", "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
  ;flList_n   = (/ 100000, 85000, 70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)

   idx = get1Dindex(flList_str, flPressure)

   fHeight = toint(flight_hgt(idx))

   return fHeight
end

;-----------------------------------------------------------------------------------------
undef("get_fcst_index")
function get_fcst_index(fcHour:integer, time:integer)
begin
   idx = -1
   nt = dimsizes(time)
   do n = 0, nt - 1
      if(fcHour .eq. time(n)) then
         idx = n
         break
      end if
   end do

   return idx
end

;-----------------------------------------------------------------------------------------
undef("get_fl_name")
function get_fl_name(productName:string)
begin
    if(("precip" .eq. productName) .or. ("convec_precip" .eq. productName) .or. \
       ("fog" .eq. productName) .or. ("surface_contours" .eq. productName)) then
       flh = 0
    else
       if("icing" .eq. productName) then
          flh = get_fh_list()
       else
          flh = get_fh_list()
       end if
    end if

    fl_name = "FL" + flh

    return fl_name
end

;-----------------------------------------------------------------------------------------
undef("get_fl_pressure")
function get_fl_pressure(productName:string)
begin
    if(("precip" .eq. productName) .or. ("convec_precip" .eq. productName) .or. \
       ("fog" .eq. productName) .or. ("surface_contours" .eq. productName)) then
       flp = 1000
    else
       if("icing" .eq. productName) then
          flp = get_icing_pressure()
       else
          flp = get_fp_list()
       end if
    end if

    fl_pres = tostring(flp)

    return fl_pres
end

;-----------------------------------------------------------------------------------------
undef("set_new_val")
function set_new_val(rv:float, dv:integer)
local av, sd, rn, nt
begin
   nv = True

   if(rv .ge. 0.5) then
      dv = dv + 1
      nv = True
   else
      if(rv .le. -0.5) then
         dv = dv + 1
         nv = True
      end if
   end if

   return nv
end

;-----------------------------------------------------------------------------------------
undef("set_new_tile")
procedure set_new_tile(req:integer)
local av, sd, rn, nt, nx, ny
begin
   av = 0.0
   sd = 1.0
   
   nt = 10

   do while(nt .gt. 0)
      rn = random_normal(av, sd, (/2/))
     ;print(rn)

      nx = set_new_val(rn(0), req(0))
      ny = set_new_val(rn(1), req(1))

      if(nx .or. ny) then
         nt = 0
      else
         nt = nt - 1
      end if
   end do
end


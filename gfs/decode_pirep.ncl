;---------------------------------------------------------------------------
; Sample file:	pirep_1463767200.txt
;
; Obs types:
;(0)     receipt_time
;(1)     observation_time
;(2)     mid_point_assumed
;(3)     no_time_stamp
;(4)     flt_lvl_range
;(5)     above_ground_level_indicated
;(6)     no_flt_lvl
;(7)     bad_location
;(8)     aircraft_ref
;(9)     latitude
;(10)    longitude
;(11)    altitude_ft_msl
;(12)    sky_cover
;(13)    cloud_base_ft_msl
;(14)    cloud_top_ft_msl
;(15)    sky_cover
;(16)    cloud_base_ft_msl
;(17)    cloud_top_ft_msl
;(18)    turbulence_type
;(19)    turbulence_intensity
;(20)    turbulence_base_ft_msl
;(21)    turbulence_top_ft_msl
;(22)    turbulence_freq
;(23)    turbulence_type
;(24)    turbulence_intensity
;(25)    turbulence_base_ft_msl
;(26)    turbulence_top_ft_msl
;(27)    turbulence_freq
;(28)    icing_type
;(29)    icing_intensity
;(30)    icing_base_ft_msl
;(31)    icing_top_ft_msl
;(32)    icing_type
;(33)    icing_intensity
;(34)    icing_base_ft_msl
;(35)    icing_top_ft_msl
;(36)    visibility_statute_mi
;(37)    wx_string
;(38)    temp_c
;(39)    wind_dir_degrees
;(40)    wind_speed_kt
;(41)    vert_gust_kt
;(42)    report_type
;(43)    raw_text
;---------------------------------------------------------------------------
undef("get_pirep")
function get_pirep(pirep_flnm:string)
begin

 if(.not. isdefined("pirep_flnm")) then
    pirep_flnm = "pirep_1463767200.txt"
 end if

 print("PIREP filename: " + pirep_flnm)

 datastrs = asciiread(pirep_flnm, -1, "string")

;print(datastrs(::50))

 lnoheader = 5

 obstypes = str_split(datastrs(lnoheader), ",")

;print(obstypes)

 nobstype = dimsizes(obstypes)

 opt = 0
 obs_strs = str_split_csv(datastrs(lnoheader+1::), ",", opt)

;print(obs_strs)

 numdims = dimsizes(obs_strs)

 do n = 0, nobstype-1
    if(obstypes(n) .eq. "observation_time") then
       timstr = obs_strs(:, n)
       continue
    end if

    if(obstypes(n) .eq. "latitude") then
       lat = tofloat(obs_strs(:, n))
       continue
    end if

    if(obstypes(n) .eq. "longitude") then
       lon = tofloat(obs_strs(:, n))
       continue
    end if

    if(obstypes(n) .eq. "altitude_ft_msl") then
       alt = toint(obs_strs(:, n))
       continue
    end if

    if(obstypes(n) .eq. "turbulence_type") then
       if(isdefined("typ")) then
          typ2 = obs_strs(:, n)
       else
          typ = obs_strs(:, n)
       end if
      ;print("Turbulence type: " + typ)
      ;continue
    end if

    if(obstypes(n) .eq. "turbulence_intensity") then
       if(isdefined("int")) then
          int2 = obs_strs(:, n)
       else
          int = obs_strs(:, n)
       end if
      ;print("Turbulence Intensity: " + int)
      ;continue
    end if

    if(obstypes(n) .eq. "turbulence_freq") then
       frq = obs_strs(:, n)
       continue
    end if

    if(obstypes(n) .eq. "temp_c") then
       tem = tofloat(obs_strs(:, n))
       continue
    end if

    if(obstypes(n) .eq. "wind_dir_degrees") then
       dir = tofloat(obs_strs(:, n))
       continue
    end if

    if(obstypes(n) .eq. "wind_speed_kt") then
       spd = tofloat(obs_strs(:, n))
       continue
    end if

    if(obstypes(n) .eq. "raw_text") then
       raw  = obs_strs(:, n)
      ;print("Raw: " + raw)
    end if
 end do

 numobs = dimsizes(lat)

 if(isdefined("typ2") .and. isdefined("int2")) then
    do n = 0, numobs - 1
       if(ismissing(typ(n))) then
          typ(n) = typ2(n)
       end if

       if(ismissing(int(n))) then
          int(n) = int2(n)
       end if
    end do
 end if

 nvalid = numobs

;nvalid = 0
;do n = 0, numobs - 1
;   if(ismissing(typ(n)) .or. ismissing(int(n))) then
;      continue
;   end if

;   nvalid = nvalid + 1
;   print("No. " + nvalid + ": (" + lat(n) + ", " + lon(n) + "): ALT " + alt(n) + ", temp: " + tem(n) \
;       + ", dir: " + dir(n) + ", spd: " + spd(n) + ", type: " + typ(n) + ", intensity: " + int(n))
;end do


 nvalid@lat = lat
 nvalid@lon = lon
 nvalid@alt = alt
 nvalid@frq = frq
 nvalid@int = int
 nvalid@typ = typ
;nvalid@tem = tem
;nvalid@dir = dir
;nvalid@spd = spd

 return nvalid
end

